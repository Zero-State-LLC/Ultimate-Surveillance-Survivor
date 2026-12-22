extends SceneTree
## CS-1A (#24) A03–05 A14. A real louvered condenser must follow cover through a cutaway.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const City := preload("res://city.gd")
const Evening := preload("res://evening.gd")
var failed := false

func _initialize():
	run.call_deferred()

func run():
	var world := World.compile({"seed":"20261212","mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,"generatorVersion":Source.TUNING.generatorVersion})
	var city := City.new()
	root.add_child(city)
	if not world.ok or not city.reset(world.recipe,1):
		print("FAIL admission")
		quit(1)
		return
	var before: Dictionary = world.recipe.duplicate(true)
	var pad: Dictionary = before.surfaces[0]
	for solid in before.solids:
		if solid.surface != pad.id or solid.kind not in ["mount","column"]:
			continue
		var low := Vector3(solid.x0,solid.y0,solid.z0)/256.0
		var high := Vector3(solid.x1,solid.y1,solid.z1)/256.0
		var foot := Vector3(low.x,low.y,low.z).lerp(Vector3(high.x,low.y,high.z),0.5)
		for retreat: float in [6.0,-0.5,6.0]:
			var frame := {"tick":200,"gates":["open"],"player":{"surface":pad.id,
				"x":roundi(foot.x*256),"y":pad.y,"z":roundi((low.z+retreat)*256)}}
			var saved := frame.duplicate(true)
			var report := city.present(frame,[],"performance")
			Evening.present(city,frame.tick,true)
			var cut := retreat < 0
			if (report.cutaways>0) != cut or saved != frame or before != world.recipe:
				print("FAIL fixture sightline or mutated state")
				failed = true
			var bounds := AABB(low,high-low)
			if not _has_grille(city,bounds,cut):
				print("FAIL no bolted grille on ",solid.id," cut=",cut)
				failed = true
	if not city.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL new collision in cosmetic scene")
		failed = true
	city.free()
	if not failed:
		print("PASS street kit cover")
	quit(int(failed))

func _has_grille(city: Node3D, bounds: AABB, cut: bool) -> bool:
	# Expect holes and a round grille with at least 12 distinct rim points.
	# A flat textured cube must fail even if it covers the right extent.
	var roof := bounds.position.y + bounds.size.y*(0.038 if cut else 1.0)
	var seen := false
	for node in city.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or node.layers == 0:
			continue
		var box: AABB = node.global_transform * node.get_aabb()
		if not box.intersects(bounds) or box.size.y < 0.07:
			continue
		if not bounds.grow(0.01).encloses(box) or box.end.y > roof+0.01:
			return false
		if absf(box.end.y-roof) > 0.02 or box.size.x < bounds.size.x-0.02:
			continue
		var points := {}
		for vertex in node.mesh.get_faces():
			var p: Vector3 = node.to_global(vertex)-bounds.get_center()
			var distance := Vector2(p.x,p.z).length()/bounds.size.x
			if distance > 0.32 and distance < 0.45 and p.y+bounds.get_center().y > roof-0.12:
				points[Vector2(p.x,p.z).snapped(Vector2.ONE*0.02)] = true
		seen = seen or points.size() >= 12
	return seen
