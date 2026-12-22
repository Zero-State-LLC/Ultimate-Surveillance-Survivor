extends SceneTree
## SDK-P2 · City labels reach both HUD scales through projections only.
const Streets := preload("res://sdk_streets.gd")
const Route := preload("res://route.gd")
const City := preload("res://sdk_city.gd")
const Captions := preload("res://signals.gd")
const Large := preload("res://large.gd")
const Overlay := preload("res://overlay.gd")


func _initialize():
	_run.call_deferred()


func _run():
	var route := Route.new()
	var city := City.template()
	if not route.custom_operation("quick","20261212","chorus","assist",city):
		quit(1)
		return
	var before := route.kernel.digest()
	var ok := _labels(route,city) and _scenery(route,city) and _mirrored() and _approaches()
	if not ok or before != route.kernel.digest():
		print("FAIL SDK city presentation")
		quit(1)
		return
	print("PASS SDK city presentation")
	quit()


func _labels(route: Route, city: Dictionary) -> bool:
	var hud := Captions.new()
	var large := Large.new()
	var overlay := Overlay.new()
	for layer in [hud,large,overlay]:
		root.add_child(layer)
	var names: Array = city.districts.map(func(d): return d.name)
	hud.district_names = names
	overlay.district_names = names
	var frame := route.kernel.snapshot()
	hud.present(frame,[],false,false)
	if names[0] not in hud.captions().summary:
		return false
	for number in [0,1,2]:
		var fixture := frame.duplicate(true)
		fixture.pulse.enemies.clear()
		for i in number:
			fixture.pulse.enemies.append({"hp": 1,"id": str(i+1)})
		fixture.nodes.activeCameras=number
		hud.present(fixture,[],false,false)
		var words: String = hud.captions().summary
		var suffix := "" if number == 1 else "s"
		if not words.ends_with("%d hostile%s • %d live camera%s" % [number,suffix,number,suffix]):
			print("FAIL HUD count ",words)
			return false
		hud.district_names=[]
		if not hud.captions().summary.ends_with("%d HOSTILE%s    •    %d LIVE CAMERA%s" % [number,suffix.to_upper(),number,suffix.to_upper()]):
			return false
		hud.district_names=names
	hud.present(frame,[],false,false)
	frame.contracts.core = "pulse"
	frame.contracts.target = route.world.recipe.slots[2]
	frame.contracts.waves = 1
	if names[2] not in hud.captions().checkpoint:
		return false
	frame.contracts.core = "done"
	frame.contracts.target = {}
	frame.contracts.side = ""
	frame.contracts.history = {"token":"complete","restore":"complete"}
	frame.gates.append_array(["daemon","moderate","restore"])
	frame.extraction = preload("res://extraction.gd").new(route.world.recipe).step(frame)
	overlay.set_view(frame,names[0],false,false,false)
	overlay.layout = route.world.recipe
	if overlay.contract_goal().surface != "32":
		return false
	for i in 3:
		hud.exit_cursor = i
		if names[[6,3,1][i]] not in hud.captions().checkpoint:
			return false
	hud.exit_cursor = 0
	frame.extraction.active = "phoenixSteps"
	frame.extraction.hold = 300
	frame.terminal = "extracted"
	var text := hud.captions()
	large.present(frame,false,false,{},0,"",text,false)
	var visible := large.get_children().any(func(node): return node.visible and names[6] in node.text)
	var long_name := "W".repeat(24)
	hud.district_names = [long_name,long_name,long_name,long_name,long_name,long_name,long_name]
	var longest := hud.captions()
	var font := ThemeDB.fallback_font
	if font.get_string_size(longest.summary,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x > 1090 \
			or font.get_string_size(longest.checkpoint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x > 686:
		return false
	hud.district_names = []
	return visible and "Phoenix Steps" in hud.captions().checkpoint


func _scenery(route: Route, city: Dictionary) -> bool:
	var scene := Streets.new()
	root.add_child(scene)
	var recipe: Dictionary = route.world.recipe.duplicate(true)
	var sketch := city.duplicate(true)
	scene.install(recipe,sketch)
	if scene.get_child_count() != 7 or scene.find_children("*","CollisionObject3D").size() != 0:
		return false
	for i in 7:
		var pad: Dictionary = recipe.surfaces[i]
		var layer: MeshInstance3D = scene.get_child(i)
		if layer.position != Vector3(pad.x,pad.y,pad.z)/256.0 or not layer.mesh:
			return false
		# Every raised facade sits beyond the player pad, outside every
		# ramp mouth. All in-pad graphics are flush markings.
		for v: Vector3 in layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y >= 0.026 and (maxf(absf(v.x),absf(v.z)) < 24.0 or minf(absf(v.x),absf(v.z)) < 3.0):
				return false
	if recipe != route.world.recipe or sketch != city:
		return false
	var first: Array = scene.get_child(0).mesh.surface_get_arrays(0)
	sketch.theme = "moss"
	sketch.districts[0].facade = "glass"
	scene.install(recipe,sketch)
	var edited: Array = scene.get_child(0).mesh.surface_get_arrays(0)
	if first[Mesh.ARRAY_VERTEX] == edited[Mesh.ARRAY_VERTEX] or first[Mesh.ARRAY_COLOR] == edited[Mesh.ARRAY_COLOR]:
		return false
	scene.install(recipe,{})
	return not scene.get_child_count()


func _mirrored() -> bool:
	var city := City.template()
	for d in city.districts:
		d.x = -d.x
		d.z = -d.z
		d.height = 0
	city.districts[0].height = 4
	var op := Route.new()
	if not op.custom_operation("quick","5","chorus","assist",city):
		return false
	var recipe: Dictionary = op.world.recipe
	var start: Dictionary = op.state.player
	if [start.x,start.y,start.z] != [56*256,4*256,0]:
		return false
	var clear := true
	for view in [preload("res://street_detail.gd").new(),preload("res://transit.gd").new()]:
		root.add_child(view)
		view.install(recipe)
		if view.has_method("present"):
			view.present({"player":recipe.surfaces[1],"tick":240},false)
		var blocked := false
		for mesh in view.find_children("*","MeshInstance3D",true,false):
			for point in mesh.mesh.get_faces():
				var p: Vector3 = mesh.to_global(point)-view.position
				if p.x < -24 and absf(p.z) < 2 or view.position.z == 0 and p.z < -24 and absf(p.x) < 2:
					blocked = true
					break
		if blocked:
			print("occluded ramp at ",view.position)
			clear = false
		view.free()
	return clear


func _approaches() -> bool:
	var correct := true
	for layout in ["harbor","compact","standard"]:
		var world := City.compile(City.template(layout),"20261212","standard")
		if not world.ok:
			return false
		var r: Dictionary = world.recipe
		var plaza := preload("res://plaza.gd").new()
		var quay := preload("res://quay.gd").new()
		for layer in [plaza,quay]:
			root.add_child(layer)
			layer.install(r)
		for i in [4,5,6]:
			var pad: Dictionary = r.surfaces[i]
			var hub := Vector3(pad.x,pad.y,pad.z)/256.0
			var deck: Node3D = quay if i == 6 else plaza
			var trim := {}
			for mesh in deck.find_children("*","MeshInstance3D",true,false):
				if not mesh.global_position.is_equal_approx(hub):
					continue
				for vertex in mesh.mesh.get_faces():
					var p: Vector3 = mesh.to_global(vertex)-hub
					if absf(p.x) > 18 and absf(p.z) < 1.8:
						trim[Vector2i(signi(roundi(p.x)),0)] = true
					if absf(p.z) > 18 and absf(p.x) < 1.8:
						trim[Vector2i(0,signi(roundi(p.z)))] = true
			for neighbor in [[2,5],[4,6],[5]][i-4]:
				var other: Dictionary = r.surfaces[neighbor]
				var direction := Vector2i(signi(other.x-pad.x),signi(other.z-pad.z))
				if direction not in trim:
					print("missing ",layout," approach on ",pad.id," toward ",direction)
					correct = false
		plaza.free()
		quay.free()
	return correct
