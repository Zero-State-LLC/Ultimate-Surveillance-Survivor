extends SceneTree
## R5-City A03-05, A07-10, A14. Inspect street-scale meshes at the
## public presentation boundary, with the real recipe and node clocks.
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, reason: String):
	if not ok:
		failed = true
		print("FAIL ",reason)

func _skin(station: Node3D) -> AABB:
	var ext := AABB()
	for part: MeshInstance3D in station.find_children("*","MeshInstance3D",true,false):
		if part.is_visible_in_tree():
			ext = ext.merge(part.transform*part.get_aabb())
	return ext

func _optics(recipe: Dictionary):
	var works := preload("res://watchworks.gd").new()
	root.add_child(works)
	works.install(recipe)
	for strip in recipe.strips:
		var tread := works.get_node("Tread"+strip.id) as MeshInstance3D
		var shape := tread.get_aabb()
		check(shape.size.z>=1.21 and shape.end.y<0.06,"longitudinal notch at "+strip.id)
		for z in [-1,1]:
			var point := Vector3(0,0.04,z*0.58)
			check(Array(tread.mesh.get_faces()).any(func(p):return p.distance_to(point)<0.16),"opposing center marks on "+strip.id)
	for pad in recipe.sockets:
		var system := preload("res://nodes.gd").new()
		var frame := {"player":pad,"nodes":system.reset(recipe),"contact":{"cameras":[]}}
		var mount := works.get_node("Station"+pad.id) as Node3D
		works.present(frame,true)
		var intact := _skin(mount)
		if pad.kind=="relay":
			check(intact.size.x>1.6,"raised bronze foundation "+pad.id)
			continue
		var anchor: Vector3 = works.lenses()[pad.id]
		var last := intact
		for remaining in [2,1,0]:
			frame.nodes = system.step(frame.nodes.ready,pad,{"interact":true,"targetCycle":true},false).snapshot
			var original := frame.duplicate(true)
			works.present(frame,true)
			var new_skin := _skin(mount)
			if remaining:
				check(new_skin.end.x>last.end.x+0.19,"progressive torn rim on %s at %d HP" % [pad.id,remaining])
			else:
				check(new_skin.end.y<intact.end.y-0.25 and not mount.get_node("Lens").visible,"collapsed dead optic "+pad.id)
			check(frame==original and works.lenses()[pad.id]==anchor,"unchanged source "+pad.id)
			last = new_skin
		frame.nodes = system.reset(recipe)
		for tick in range(1,61):
			frame.nodes = system.step(tick,pad,{"interact":true,"targetCycle":false},false).snapshot
		for tick in [60,179,180]:
			frame.tick = tick
			if tick>60:frame.nodes = system.step(tick,pad,{"interact":false,"targetCycle":false},false).snapshot
			works.present(frame,true)
			var shutter := mount.get_node("Shutter") as MeshInstance3D
			if tick==180:
				check(not shutter.visible and _skin(mount)==intact,"restored profile "+pad.id)
			else:
				var lid := shutter.transform*shutter.get_aabb()
				check(shutter.visible and lid.end.y>intact.end.y+0.07,"raised vane survives through last closed tick "+pad.id)
	works.free()

func _opening(city):
	var intake := city.find_child("Apron64",true,false) as MeshInstance3D
	var other := city.find_child("Apron41",true,false) as MeshInstance3D
	var a := intake.get_aabb()
	var b := other.get_aabb()
	check(a.end.y>b.end.y+0.013 and a.end.y<0.052,"only the near condenser has a flush brass return")
	check(intake.global_position==Vector3(-69,0,-4),"corner anchored at the actual blocker")
	var lids := {}
	for wall: MeshInstance3D in city.find_children("*","MeshInstance3D",true,false):
		if not wall.has_meta("ground") or wall.position.x not in [-69.0,-77.0]:continue
		if wall.position.z not in [-4.0,12.0]:continue
		var shell := wall.find_children("*","MeshInstance3D",true,false)
		if shell:
			var wheel := 0
			for p: Vector3 in shell.front().mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if p.y>=1.46 and Vector2(p.x,p.z).length()<1.25:wheel+=1
			lids[int(wall.position.z)] = wheel
	check(lids.get(-4,0)>230 and lids.get(12,999)<200,"only one large fan at the opening")
	var signs: Array = city.find_children("*","Label3D",true,false)
	check(signs.any(func(sign):return "PRIVACY" in sign.text and sign.global_position.z<0 and sign.global_position.x< -65),"opening civic notice")
	var room := city.find_child("WaitingRoom",true,false) as MeshInstance3D
	var bounds := room.global_transform*room.get_aabb()
	check(bounds.size.z>=1.6 and bounds.end.z<40.0,"glass return outside the Transit approach")
	var span := city.find_child("Streetcar",true,false) as MeshInstance3D
	var cable_hits := 0
	var faces := span.mesh.get_faces()
	for i in range(0,faces.size(),3):
		for z in [44.0,46.95,49.0]:
			var eye := Vector3(-64,2,z)+preload("res://main.gd").VIEW
			for n in 16:
				var v := span.global_transform*faces[i].lerp(faces[i+1],n/16.0)
				if v.z>=eye.z:continue
				var letter := eye+(v-eye)*(39.99-eye.z)/(v.z-eye.z)
				if Rect2(-60,2.72,6.53,2.55).has_point(Vector2(letter.x,letter.y)):cable_hits+=1
	check(cable_hits==0,"span clear of illuminated notice")

func _districts(city):
	# The feet stay flush even when the 3D columns vanish. Service keeps
	# its fire escape overhead. The harbor is behind the deck, never on it.
	for id in ["48","49"]:
		var shoe := city.find_child("Apron"+id,true,false) as MeshInstance3D
		var extent := shoe.get_aabb()
		check(extent.size.x>3.86 and extent.end.y<0.052,"stepped limestone surround at "+id)
	var gallery := city.find_child("DispatchGallery",true,false) as MeshInstance3D
	check(gallery.get_aabb().end.z> -2.5 and gallery.get_aabb().position.y>3.75,"return stair clears the bay")
	var key := city.find_child("BellKey",true,false) as MeshInstance3D
	check(key.get_aabb().size.x>=3.14 and key.get_aabb().end.y<0.05,"recessed, bolted keyway")
	var court := city.find_child("Scales",true,false) as MeshInstance3D
	check(court.get_aabb().position.z< -4 and court.get_aabb().position.y>3.75,"second fluted arch above the court")
	# The outer suspension wires may pass overhead. Neither solid bank
	# of flutes should appear planted inside CAM 86 or 87 in this approach.
	var conflicts := 0
	for point: Vector3 in court.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if point.z>=-4 or point.y>7.91 or absf(point.x)>12:continue
		for x in [-5.0,0.0]:
			var eye := Vector3(x,0,0)+preload("res://main.gd").VIEW
			var foot := eye+(point-eye)*eye.y/(eye.y-point.y)
			if absf(foot.x)>=7.5 and absf(foot.x)<=18.5 and foot.z>=-22.5 and foot.z<=-5.5:conflicts+=1
	check(conflicts==0,"court fins clear the active fields")
	var pier := city.find_child("FerryRope",true,false) as MeshInstance3D
	var span := pier.global_transform*pier.get_aabb()
	check(span.position.z< -34 and span.end.z< -24 and span.position.y>=-4.0,"waterfront silhouette on open water")
	var open := 0
	for p: Vector3 in pier.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var v := pier.global_transform*p
		if v.z>= -34 or v.y< -3.0:continue
		var eye := Vector3(192,2,0)+preload("res://main.gd").VIEW
		var rope := eye+(v-eye)*(-25.05-eye.z)/(v.z-eye.z)
		if rope.y>4.60:open+=1
	check(open>40,"wheelhouse rises above the rope and deck in projection")

func run():
	var route := preload("res://route.gd").new()
	if not route.operation("standard","20261212","civicPulse","normal",false,true):
		quit(1)
		return
	var recipe: Dictionary = route.world.recipe
	var before := recipe.duplicate(true)
	_optics(recipe)
	var city := preload("res://city.gd").new()
	root.add_child(city)
	check(city.reset(recipe,1),"admitted world")
	city.present(route.state,[],"high")
	preload("res://evening.gd").present(city,0,true)
	_opening(city)
	_districts(city)
	check(city.find_children("*","CollisionObject3D",true,false).is_empty(),"no extra solids")
	city.free()
	check(recipe==before,"unchanged geometry")
	if not failed:print("PASS R5 city")
	quit(int(failed))
