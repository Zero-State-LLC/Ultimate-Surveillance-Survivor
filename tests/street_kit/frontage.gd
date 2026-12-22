extends SceneTree
## CS-1A (#24) A04 A14. Exercise the actual city from a street-level approach.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const City := preload("res://city.gd")
const Evening := preload("res://evening.gd")
var failed := false

func _initialize():
	run.call_deferred()

func run():
	var world := World.compile({"seed":"0","mode":"standard",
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
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var frame := {"tick":120,"gates":["open"],"player":{"surface":pad.id,"x":pad.x,"y":pad.y,"z":pad.z-18*256}}
	for quality in ["performance","high"]:
		city.present(frame,[],quality)
		Evening.present(city,frame.tick,false)
		var bay := false
		var warm := false
		for node in city.find_children("*","MeshInstance3D",true,false):
			var box: AABB = node.global_transform * node.get_aabb()
			box.position -= hub
			if not node.is_visible_in_tree() or box.end.y < 5 or not box.intersects_segment(Vector3(0,3,-24),Vector3(0,3,-30)):
				continue
			if box.end.z > -24:
				print("FAIL facade intrudes into navigable pavement")
				failed = true
			# A three-sided window must face both oblique directions.
			var angles := {}
			for point in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
				var axis: Vector3 = node.global_basis*point
				if absf(axis.x)>0.5 and axis.z > 0.5 and absf(axis.y)<0.01:
					angles[signf(axis.x)] = true
			bay = bay or angles.size()==2
		for lamp in city.find_children("*","OmniLight3D",true,false):
			var local: Vector3 = lamp.global_position-hub
			warm = warm or (local.z < -24 and absf(local.x)<3 and lamp.light_color.r>lamp.light_color.b and not lamp.shadow_enabled)
		if not bay or not warm:
			print("FAIL missing Residential bay or doorway light ",quality)
			failed = true
	if world.recipe != before or not city.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL changed authority")
		failed = true
	city.free()
	if not failed:
		print("PASS street kit frontage")
	quit(int(failed))
