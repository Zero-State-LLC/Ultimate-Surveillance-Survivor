extends SceneTree
## #24 U-15. Inspect world geometry and motion at the public presentation seam.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")

func _initialize():
	_check.call_deferred()

func _check():
	var world := World.compile({"seed":"20261212","mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,"generatorVersion":Source.TUNING.generatorVersion})
	if not world.ok or not ResourceLoader.exists("res://transit.gd"):
		print("FAIL transit fixture or installer unavailable")
		quit(1)
		return
	var before: Dictionary = world.recipe.duplicate(true)
	var view = load("res://transit.gd").new()
	root.add_child(view)
	view.install(world.recipe)
	var pad: Dictionary = before.surfaces[1]
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var state := {"tick":0,"player":{"x":pad.x0,"z":pad.z,"y":pad.y}}
	var original := state.duplicate(true)
	view.present(state,false)
	if world.recipe != before or state != original or not view.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL transit must be presentation only")
		quit(1)
		return
	var crossings := {}
	for mesh in view.find_children("*","MeshInstance3D",true,false):
		for vertex in mesh.mesh.get_faces():
			var p: Vector3 = mesh.to_global(vertex)-hub
			if p.x < -24:
				continue
			if p.y <= 0 or p.y >= 0.026 or absf(p.x) >= 23.7 or absf(p.z) >= 23.7:
				print("FAIL obstruction on pad or approach ",p)
				quit(1)
				return
			if absf(absf(p.x)-8.85)<1.15 and absf(absf(p.z)-2.18)<0.82:
				crossings[Vector2(signf(p.x),signf(p.z))] = true
	if crossings.size()!=4:
		print("FAIL both zebra crossings must span both tracks")
		quit(1)
		return
	if not _service(view,state,hub):
		print("FAIL shuttle and crossing signal motion, clearance, replay or reduced pose")
		quit(1)
		return
	state.player = before.surfaces[6].duplicate()
	view.present(state,false)
	if view.is_visible_in_tree():
		print("FAIL distant transit scenery still visible at Phoenix Steps")
		quit(1)
		return
	state.player = pad.duplicate()
	view.present(state,false)
	if not view.is_visible_in_tree():
		print("FAIL missing transit on return")
		quit(1)
		return
	print("PASS transit")
	quit()

func _pose(view: Node3D,state: Dictionary,tick: int,reduced: bool) -> Array:
	state.tick = tick
	view.present(state,reduced)
	var pose := []
	for model in view.find_children("*","MeshInstance3D",true,false):
		pose.append(model.global_transform)
	return pose

func _service(view: Node3D,state: Dictionary,hub: Vector3) -> bool:
	var departure := _pose(view,state,0,false)
	var crossing := _pose(view,state,240,false)
	if crossing != _pose(view,state,240,false) or departure != _pose(view,state,0,false):
		return false
	var shuttle := false
	var semaphore := false
	var models := view.find_children("*","MeshInstance3D",true,false)
	var surfaces := 0
	for i in models.size():
		var model: MeshInstance3D = models[i]
		surfaces += model.mesh.get_surface_count()
		if departure[i] == crossing[i]:
			continue
		for pose in [departure[i],crossing[i]]:
			var box: AABB = pose * model.get_aabb()
			box.position -= hub
			if box.end.x >= -24 or box.position.y < -0.01:
				return false
			if box.size.z >= 6:
				# Beyond the outer platform edge. Wheels sit on the rail head.
				if box.end.x >= -30.75 or box.position.y > 0.2 or box.size.y < 2:
					return false
				shuttle = absf(departure[i].origin.z-crossing[i].origin.z)>6
			elif box.position.x > -30 and box.end.y > 1:
				semaphore = true
	return shuttle and semaphore and surfaces <= 5 and _pose(view,state,0,true)==_pose(view,state,240,true)
