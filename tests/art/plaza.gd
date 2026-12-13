extends SceneTree
## #24 U-15 A04/A14. Observe the installed surfaces against an admitted 001 city.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")

func _initialize():
	_check.call_deferred()

func _check():
	var world := World.compile({"seed":"20261212","mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,"generatorVersion":Source.TUNING.generatorVersion})
	if not world.ok or not ResourceLoader.exists("res://plaza.gd"):
		print("FAIL plaza fixture or installer unavailable")
		quit(1)
		return
	var before: Dictionary = world.recipe.duplicate(true)
	var plaza = load("res://plaza.gd").new()
	root.add_child(plaza)
	plaza.install(world.recipe)
	if world.recipe != before or not plaza.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL paving must be presentation only")
		quit(1)
		return
	if not _registered(plaza, world.recipe.surfaces[5]):
		print("FAIL Court inlay registration")
		quit(1)
		return
	if not _registered(plaza, world.recipe.surfaces[4]):
		print("FAIL Grid crossing registration")
		quit(1)
		return
	print("PASS plaza")
	quit()

func _registered(plaza: Node3D, pad: Dictionary) -> bool:
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var center := false
	var approaches := {}
	var surfaces := 0
	var faces := {}
	for mesh in plaza.find_children("*","MeshInstance3D",true,false):
		if mesh.global_position.distance_to(hub) > 24:
			continue
		surfaces += mesh.mesh.get_surface_count()
		var vertices: PackedVector3Array = mesh.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			var a: Vector3 = mesh.to_global(vertices[i])
			var b: Vector3 = mesh.to_global(vertices[i+1])
			var c: Vector3 = mesh.to_global(vertices[i+2])
			# Reject back faces and duplicate triangles on the same layer.
			var key := [(a*1000).round(),(b*1000).round(),(c*1000).round()]
			if (b-a).cross(c-a).y >= 0 or faces.has(key):
				return false
			faces[key] = true
		for point in vertices:
			var p: Vector3 = mesh.to_global(point) - hub
			# Stay above pavement, below the courier halo and inside the edge stripe.
			if not p.is_finite() or p.y <= 0 or p.y >= 0.026 or maxf(absf(p.x),absf(p.z)) >= 23.7:
				return false
			if p.length() < 2:
				center = true
			if absf(p.x) > 18 and absf(p.z) < 2:
				approaches[signf(p.x)] = true
	return center and approaches.size() == 2 and surfaces <= 2
