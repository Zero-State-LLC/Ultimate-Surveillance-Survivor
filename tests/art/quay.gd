extends SceneTree
## #24 U-15 A04/A14. Probe rendered geometry around the admitted primary exit.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")

func _initialize():
	_check.call_deferred()

func _check():
	var world := World.compile({"seed":"20261212","mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,"generatorVersion":Source.TUNING.generatorVersion})
	if not world.ok or not ResourceLoader.exists("res://quay.gd"):
		print("FAIL missing Phoenix Steps landing")
		quit(1)
		return
	var before: Dictionary = world.recipe.duplicate(true)
	var quay = load("res://quay.gd").new()
	root.add_child(quay)
	quay.install(world.recipe)
	var slot: Dictionary = before.slots.filter(func(s): return s.kind == "phoenixSteps").front()
	var state := {"player":slot.duplicate(),"tick":10}
	var snapshot := state.duplicate(true)
	for reduced in [true,false]:
		quay.present(state,reduced)
		if not quay.visible or not _landing(quay,slot):
			print("FAIL landing registration or cue clearance")
			quit(1)
			return
	if state != snapshot or world.recipe != before or not quay.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL quay changed gameplay")
		quit(1)
		return
	print("PASS quay")
	quit()

func _landing(quay: Node3D,slot: Dictionary) -> bool:
	var center := Vector3(slot.x,slot.y,slot.z)/256.0
	var interior := false
	var approach := false
	var layers := 0
	for mesh in quay.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree():
			continue
		layers += mesh.mesh.get_surface_count()
		var faces: PackedVector3Array = mesh.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var a: Vector3 = mesh.to_global(faces[i])-center
			var b: Vector3 = mesh.to_global(faces[i+1])-center
			var c: Vector3 = mesh.to_global(faces[i+2])-center
			if (b-a).cross(c-a).y >= 0:
				return false
			# Only the enamel bed may cross the live extraction outline.
			if a.y > 0.006 and not _clear_ring(a,b,c,slot.radius/256.0):
				return false
			for p: Vector3 in [a,b,c]:
				if not p.is_finite() or p.y <= 0 or p.y >= 0.026 or maxf(absf(p.x),absf(p.z)) >= 23.7:
					return false
				interior = interior or p.length() < 1.6
				approach = approach or (p.x < -16 and absf(p.z) < 2)
	return interior and approach and layers <= 3

func _clear_ring(a: Vector3,b: Vector3,c: Vector3,radius: float) -> bool:
	var points := [Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)]
	var origin := Vector2.ZERO
	if Geometry2D.point_is_inside_triangle(origin,points[0],points[1],points[2]):
		return false
	var nearest := INF
	var farthest := 0.0
	for i in 3:
		var edge := Geometry2D.get_closest_point_to_segment(origin,points[i],points[(i+1)%3])
		nearest = minf(nearest,edge.length())
		farthest = maxf(farthest,points[i].length())
	return nearest > radius+0.18 or farthest < radius-0.18
