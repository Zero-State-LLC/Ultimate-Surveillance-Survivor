extends SceneTree
## Lane city-render, U-15 A04/A15. Headless structure of the encounter city's
## render scalability (counts need a renderer: tests/city/render_budget.gd).
## - occlusion culling is on for the encounter project;
## - ramps draw as per-cell batches whose instances reproduce the frozen boxes
##   (transform and colour, in order) and decks are anchors with frozen sizes;
## - every cell keeps per-pad stand-ins of its far rows that hand over to
##   streamed detail by visibility range; detail holds every baked row around
##   the same origin and keeps the frozen level rule;
## - occluders exist for frontage masses and drawn solids, and leave the sightline;
##   one known occluder is driven off and back on along the eye and ray paths;
## - the lots the encounter frontage shader folds away are mirrored, by text;
## - the install side reads any bake through docs/frontage-payload.md alone,
##   including recipes with fewer than four pads.
const Kit := preload("res://frontage.gd")
const Q := 256.0
# docs/frontage-payload.md: visible ground lies at most SCREEN metres from the
# encounter camera (32:9, pads 4 m below the courier; INFERRED from its lens and
# pose) and baked rows within REACH metres of their piece origin.
const SCREEN := 102.0
const REACH := 45.0
var failures := 0

func _initialize():
	_run.call_deferred()

func check(ok: bool, what: String):
	if not ok:
		failures += 1
		print("FAIL ",what)

func _run():
	check(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling",false),"occlusion culling enabled")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	game.contracts = true
	if not game.reset():
		print("FAIL reset")
		quit(1)
		return
	var city = game.city
	var scene: Dictionary = {}
	for i in 600:
		scene = game._show_state()
		await process_frame
		if i > 3 and scene.get("idle",false):
			break
	check(scene.get("idle",false),"stream settles")
	if not ("_links" in city and "_far" in city._stream and "_occluders" in city._stream):
		print("FAIL encounter city has no batched links, stand-ins or occluders")
		await game.silence()
		quit(1)
		return
	_ramps(city)
	_frontage(city,scene,game.quality == "high")
	_occluders(city)
	_sightline(city)
	_contract(city)
	_few_pads(city)
	var shader: String = preload("res://atmosphere.gd").FRONTAGE
	check(shader.contains("(cell.y < -24.0 && cell.y > -32.0 && abs(abs(cell.x)-14.0)<3.5) ||"),"residential fold mirrored")
	check(shader.contains("(loading.y < -24.0 && loading.y > -32.0 && abs(abs(loading.x)-7.0)<3.5)"),"service fold mirrored")
	await game.silence()
	if failures == 0:
		print("PASS city scalability")
	quit(0 if failures == 0 else 1)

# Frozen lab/districts/city.gd _add_ramp, box by box, as the oracle.
func _frozen(link: Dictionary) -> Array:
	var a := Vector3(link.a[0], link.a[1], link.a[2]) / Q
	var b := Vector3(link.b[0], link.b[1], link.b[2]) / Q
	var along := (b-a).normalized()
	var right := Vector3.UP.cross(along).normalized()
	var normal := along.cross(right)
	var deck := Transform3D(Basis(right,normal,along),(a+b)*0.5-normal*0.25)
	var length := a.distance_to(b)
	var boxes := [[deck,Vector3(link.width/Q,0.5,length),Color("646a70")]]
	for sign_x: int in [-1,1]:
		var lip: float = sign_x * (link.width/Q*0.5 + 0.07)
		boxes.append([deck*Transform3D(Basis(),Vector3(lip,0.27,0)),Vector3(0.14,0.16,length),Color("1d303e")])
		boxes.append([deck*Transform3D(Basis(),Vector3(lip,1.13,0)),Vector3(0.10,0.098,length),Color("fec156")])
		boxes.append([deck*Transform3D(Basis(),Vector3(lip*0.82,0.255,0)),Vector3(0.10,0.01,length),Color("fff4dc")])
		for n in range(-3,4):
			boxes.append([deck*Transform3D(Basis(),Vector3(lip,0.67,n*length/7)),Vector3(0.07,0.9,0.08),Color("374353")])
	return boxes

func _ramps(city):
	var batches := {}
	for node in city._ground.get_children():
		if node is MultiMeshInstance3D and node.name.begins_with("Links_"):
			batches[node.name] = node
	var drawn := 0
	for node in city._ground.get_children():
		drawn += int(node is GeometryInstance3D and node.visible and node not in city._solids and node not in city._locks \
			and node not in city._pads.values() and not node is MultiMeshInstance3D)
	check(drawn == 0,"no single-box ramp meshes remain (%d)" % drawn)
	var expected := {}
	for link in city._world.recipe.links:
		var deck = city._ramps[link.id]
		var boxes := _frozen(link)
		check(not deck is GeometryInstance3D and deck.transform.is_equal_approx(boxes[0][0]),"deck anchor %s" % link.id)
		check(deck.get_meta("size") == boxes[0][1],"deck size %s" % link.id)
		var key: Vector2i = preload("res://stream.gd").cell(int((link.a[0]+link.b[0])/2),int((link.a[2]+link.b[2])/2))
		if not expected.has(key):
			expected[key] = []
		expected[key].append_array(boxes)
	check(batches.size() == expected.size() and expected.keys().all(func(k): return batches.has("Links_%d_%d" % [k.x,k.y])),"one ramp batch per cell")
	# The server keeps no buffer headless, so compare the rows handed to each batch.
	for key: Vector2i in expected:
		var name := "Links_%d_%d" % [key.x,key.y]
		if not batches.has(name) or not city._links.has(key):
			continue
		var batch: MultiMesh = batches[name].multimesh
		var rows: PackedFloat32Array = city._links[key]
		var boxes: Array = expected[key]
		check(batch.instance_count == boxes.size() and rows.size() == boxes.size()*16 and batch.use_colors,"%s instance count" % name)
		check(batches[name].material_override is StandardMaterial3D and batches[name].material_override.vertex_color_use_as_albedo,"%s paint" % name)
		for i in mini(rows.size()>>4,boxes.size()):
			var r := rows.slice(i*16,i*16+16)
			var got := Transform3D(Basis(Vector3(r[0],r[4],r[8]),Vector3(r[1],r[5],r[9]),Vector3(r[2],r[6],r[10])),Vector3(r[3],r[7],r[11]))
			var want: Transform3D = boxes[i][0] * Transform3D(Basis.from_scale(boxes[i][1]),Vector3.ZERO)
			if not got.is_equal_approx(want) or not Color(r[12],r[13],r[14],r[15]).is_equal_approx(boxes[i][2].srgb_to_linear()):
				check(false,"%s box %d differs from the frozen ramp" % [name,i])
				break

func _frontage(city,scene: Dictionary,high: bool):
	var residency = city._stream
	check(residency.FADE_END - residency.FADE_MARGIN >= SCREEN + REACH,"detail fade starts beyond anything on screen")
	var cells: Array = city._world.recipe.chunks.map(func(c): return Vector2i(c.x,c.z))
	check(residency._far.size() == cells.size() and cells.all(func(k): return residency._far.has(k)),"every cell keeps stand-ins")
	check(scene.get("standins",-1) == cells.size(),"report counts stand-in cells")
	var streamed: Array = residency._batches.keys()
	streamed.sort()
	check(not scene.chunks.is_empty() and scene.chunks == streamed and streamed.size() < cells.size(),"detail cells reported")
	var player := Vector2(scene.feet.x,scene.feet.z)
	for key: Vector2i in cells:
		var token := {"key":key, "run":0, "digest":"", "serial":0}
		var pads: Array = city._world.recipe.surfaces.duplicate(true)
		var baked: Dictionary = Kit.bake(token,pads).rows
		var prepared: Dictionary = residency.prepare(token,pads,false)
		# docs/frontage-payload.md: rows stay within REACH of their piece origin.
		for pad in prepared.pieces:
			var rows: PackedFloat32Array = prepared.pieces[pad].rows
			for i in range(0,rows.size(),16):
				var b := Basis(Vector3(rows[i],rows[i+4],rows[i+8]),Vector3(rows[i+1],rows[i+5],rows[i+9]),Vector3(rows[i+2],rows[i+6],rows[i+10]))
				var reach: float = Vector3(rows[i+3],rows[i+7],rows[i+11]).length() + (b.x.abs()+b.y.abs()+b.z.abs()).length()*0.5
				if reach > REACH:
					check(false,"row %d of %s/%d reaches %.1f m from its origin" % [i>>4,key,pad,reach])
					break
		var standins: Dictionary = residency._far.get(key,{})
		var far_pads: Array = prepared.pieces.keys().filter(func(p): return not prepared.pieces[p].far.is_empty())
		check(standins.keys() == far_pads,"one stand-in per pad with far rows in %s" % key)
		for pad in standins:
			var node: MultiMeshInstance3D = standins[pad]
			var piece: Dictionary = prepared.pieces[pad]
			check(node.multimesh.instance_count == piece.far.size() >> 4 and node.position == piece.centre,"stand-in rows and origin %s/%d" % [key,pad])
			check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.visibility_range_end == 0.0 \
				and node.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF,"stand-in draws far %s/%d" % [key,pad])
			var begin: float = residency.FADE_END if key in streamed else 0.0
			check(node.visibility_range_begin == begin and node.visibility_range_begin_margin == (residency.FADE_MARGIN if begin else 0.0),
				"stand-in hands over to streamed detail %s/%d" % [key,pad])
			var lo: PackedFloat32Array = baked.get(Vector2i(pad,0),PackedFloat32Array())
			var bigger := 0
			for i in range(0,lo.size(),16):
				var size := Basis(Vector3(lo[i],lo[i+4],lo[i+8]),Vector3(lo[i+1],lo[i+5],lo[i+9]),Vector3(lo[i+2],lo[i+6],lo[i+10])).get_scale().abs()
				bigger += int(maxf(size.x,maxf(size.y,size.z)) >= residency.FAR)
			check(bigger == node.multimesh.instance_count,"stand-in keeps exactly the far level-0 rows %s/%d" % [key,pad])
		if key not in streamed:
			continue
		check(residency._batches[key].keys() == prepared.pieces.keys(),"one detail node per pad in %s" % key)
		for pad in residency._batches[key]:
			var node: MultiMeshInstance3D = residency._batches[key][pad]
			var piece: Dictionary = prepared.pieces[pad]
			var total := 0
			for level in 3:
				total += baked.get(Vector2i(pad,level),PackedFloat32Array()).size() >> 4
			check(node.multimesh.instance_count == total and node.get_meta("levels") == piece.levels,"detail holds every baked row %s/%d" % [key,pad])
			check(node.position == piece.centre,"detail origin %s/%d" % [key,pad])
			check(node.visibility_range_end == residency.FADE_END and node.visibility_range_end_margin == residency.FADE_MARGIN \
				and node.visibility_range_begin == 0.0 and node.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF,"detail fades %s/%d" % [key,pad])
			var levels: Array = node.get_meta("levels")
			var s: Dictionary = city._world.recipe.surfaces[pad]
			var dist := player.distance_to(Vector2(s.x,s.z)/Q)
			var want: int = levels[0] + ((levels[1] + (levels[2] if high else 0)) if dist < 60.0 else 0)
			check(node.multimesh.visible_instance_count == want,"level rule %s/%d" % [key,pad])

func _occluders(city):
	var residency = city._stream
	var frontage := 0
	for blocks in residency._occluders.values():
		frontage += blocks.size()
	check(frontage > 0,"frontage occluders")
	city.occlude()
	var shelters := 0
	for box in city._solids:
		for child in box.get_children():
			if child is OccluderInstance3D:
				shelters += 1
				check(child.visible == (box.layers != 0),"solid occluder follows dressing")
	check(shelters == city._solids.size(),"each solid carries an occluder")
	var feet: Vector3 = city._actor.position
	var eye: Vector3 = city._camera.global_position
	var live := 0
	for blocks in residency._occluders.values():
		for occluder: OccluderInstance3D in blocks:
			live += int(occluder.visible)
			if occluder.visible and occluder.get_meta("bounds").grow(residency.SIGHTLINE).intersects_segment(feet,eye) != null:
				check(false,"occluder on the sightline stays live at %s" % occluder.position)
				return
	check(live > 0,"frontage occluders live off the sightline")

# Drives the per-frame sightline check across one known frontage occluder on
# both of its paths: the feet-to-eye segment and the shader's hole axis (ray).
func _sightline(city):
	var residency = city._stream
	var target: OccluderInstance3D = null
	for blocks in residency._occluders.values():
		if not blocks.is_empty():
			target = blocks[0]
			break
	if target == null:
		check(false,"a frontage occluder to drive the sightline across")
		return
	var material: ShaderMaterial = residency._unit.material
	var saved: Variant = material.get_shader_parameter("ray")
	var c: Vector3 = target.get_meta("bounds").get_center()
	var feet := c + Vector3(30,-30,0)
	var clear := feet + Vector3(30,30,0)
	var through := c + Vector3(-30,30,0)
	var steps := [[Vector2(1,0),clear,true,"is live off the sightline"],
		[Vector2(1,0),through,false,"drops out on the eye segment"],
		[Vector2(1,0),clear,true,"returns once the eye is clear"],
		[Vector2(-1,0),clear,false,"drops out on the shader hole axis"],
		[Vector2(1,0),clear,true,"returns once the hole axis is clear"]]
	var live := []
	for step in steps:
		material.set_shader_parameter("ray",step[0])
		live.append(residency.sightline(feet,step[1]))
		check(target.visible == step[2],"occluder %s" % step[3])
	check(live[2] == live[0] and live[4] == live[0],"live count returns with the sightline %s" % [live])
	material.set_shader_parameter("ray",saved)
	city.occlude()

# Recipes with fewer than four pads have no service lot (pad 3) to fold.
# split() must still run, fold the residential lot of pad 0 and nothing else.
func _few_pads(city):
	var residency = city._stream
	if not residency.has_method("split"):
		return
	var all: Array = city._world.recipe.surfaces.duplicate(true)
	var tint := Color(0.5,0.5,0.5,1.0)
	var home := Vector3(all[0].x,0.0,all[0].z)/Q
	var folded := Transform3D(Basis.from_scale(Vector3(7,9,7)),home+Vector3(14,4.5,-28))
	var open := Transform3D(Basis.from_scale(Vector3(7,9,7)),home+Vector3(0,4.5,40))
	var loading := Transform3D(Basis.from_scale(Vector3(7,9,7)),Vector3(all[3].x,0.0,all[3].z)/Q+Vector3(7,4.5,-28))
	var token := {"key":Vector2i(0,0), "run":0, "digest":"", "serial":0}
	var unit := AABB(-Vector3.ONE*0.5,Vector3.ONE)
	for count in [1,3]:
		var rows := {Vector2i(0,0):_row(folded,tint)+_row(open,tint)+_row(loading,tint)}
		var result: Variant = residency.split({"token":token, "rows":rows}, all.slice(0,count), false)
		# A failed call returns an empty Dictionary after a script error.
		if not (result is Dictionary and result.has("occluders") and result.has("pieces")):
			check(false,"split runs with %d pads" % count)
			continue
		var want := [(open*unit).grow(-residency.INSET),(loading*unit).grow(-residency.INSET)]
		var same: bool = result.occluders.size() == want.size()
		for i in mini(want.size(),result.occluders.size()):
			same = same and result.occluders[i].is_equal_approx(want[i])
		check(same,"with %d pads only existing lots fold (%d occluders)" % [count,result.occluders.size()])

# docs/frontage-payload.md, fed a synthetic bake: a later bake may change every
# row and only this contract decides detail, stand-ins and occluders.
func _row(t: Transform3D, c: Color) -> PackedFloat32Array:
	var b := t.basis
	return PackedFloat32Array([b.x.x,b.y.x,b.z.x,t.origin.x, b.x.y,b.y.y,b.z.y,t.origin.y,
		b.x.z,b.y.z,b.z.z,t.origin.z, c.r,c.g,c.b,c.a])

func _contract(city):
	var residency = city._stream
	if not residency.has_method("split"):
		check(false,"install side exposes split(payload, pads, resident)")
		return
	var pads: Array = city._world.recipe.surfaces.duplicate(true)
	var pad := 2
	var hub := Vector3(pads[pad].x,0.0,pads[pad].z)/Q + Vector3(0,0,40)
	var fold := Vector3(pads[0].x,0.0,pads[0].z)/Q + Vector3(14,0,-28)
	var mass := Transform3D(Basis.from_scale(Vector3(7,12,6)),hub+Vector3(0,6,0))
	var turned := Transform3D(Basis(Vector3.UP,deg_to_rad(30.0))*Basis.from_scale(Vector3(7,12,6)),hub+Vector3(20,6,0))
	var thin := Transform3D(Basis.from_scale(Vector3(7,0.2,6.5)),hub+Vector3(-20,12,0))
	var folded := Transform3D(Basis.from_scale(Vector3(7,9,7)),fold+Vector3(0,4.5,0))
	var trim := Transform3D(Basis.from_scale(Vector3(1.5,0.3,0.4)),hub+Vector3(3,2,-3))
	var sill := Transform3D(Basis.from_scale(Vector3(6.9,0.2,0.8)),hub+Vector3(0,3,-3.5))
	var stud := Transform3D(Basis.from_scale(Vector3(0.05,0.6,0.05)),hub+Vector3(1,3.4,-3.6))
	var tint := Color(0.2,0.3,0.4,1.0)
	var low: PackedFloat32Array = _row(mass,tint)+_row(trim,tint)+_row(turned,tint)+_row(thin,tint)
	var rows := {Vector2i(pad,0):low, Vector2i(pad,1):_row(sill,tint), Vector2i(pad,2):_row(stud,tint),
		Vector2i(0,0):_row(folded,tint)}
	var token := {"key":Vector2i(0,0), "run":0, "digest":"", "serial":0}
	var result: Dictionary = residency.split({"token":token, "rows":rows}, pads, true)
	check(result.token == token and result.resident,"split keeps the token")
	check(result.pieces.keys() == [pad,0] or result.pieces.keys() == [0,pad],"one piece per baked pad")
	var piece: Dictionary = result.pieces.get(pad,{})
	if piece.is_empty():
		return
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for t: Transform3D in [mass,trim,turned,thin,sill,stud]:
		lo = lo.min(t.origin)
		hi = hi.max(t.origin)
	var centre := (lo+hi)*0.5
	check(piece.centre.is_equal_approx(centre),"piece origin is the middle of its row origins")
	check(piece.levels == [4,1,1],"levels count rows per level")
	var order := [mass,trim,turned,thin,sill,stud]
	var ok: bool = piece.rows.size() == order.size()*16
	for i in mini(order.size(),piece.rows.size()>>4):
		var t: Transform3D = order[i]
		ok = ok and Array(piece.rows.slice(i*16,i*16+16)) == Array(_row(Transform3D(t.basis,t.origin-centre),tint))
	check(ok,"detail rows keep bake order by level, around the piece origin")
	var far: Array = []
	for t: Transform3D in [mass,turned,thin]:
		far.append_array(Array(_row(Transform3D(t.basis,t.origin-centre),tint)))
	check(Array(piece.far) == far,"stand-in keeps the level-0 rows at least FAR long, in order")
	var want := (mass * AABB(-Vector3.ONE*0.5,Vector3.ONE)).grow(-residency.INSET)
	check(result.occluders.size() == 1 and result.occluders[0].is_equal_approx(want),
		"only the upright mass occludes: thin, turned and folded rows never do (%d)" % result.occluders.size())
