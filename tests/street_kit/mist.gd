extends SceneTree
## CS-1A (#24) A03 A04 A14. Only a traversable, sight-only vent may emit vapor.
const Weather := preload("res://atmosphere.gd")

func _initialize():
	run.call_deferred()

func run():
	var rig := Weather.new()
	root.add_child(rig)
	if not rig.has_method("vent"):
		print("FAIL missing permeable sight screen")
		quit(1)
		return
	var screens := [{"id":"65","surface":"21","kind":"mist","coverMask":4,
		"x0":2560,"x1":2816,"y0":512,"y1":1024,"z0":-768,"z1":-256}]
	var before := screens.duplicate(true)
	var count := rig.get_child_count()
	rig.vent([])
	if count != rig.get_child_count():
		print("FAIL phantom vent on empty recipe")
		quit(1)
		return
	rig.vent(screens)
	var bounds := AABB(Vector3(10,2,-3),Vector3(1,2,2))
	var found := false
	for node in rig.find_children("*","MeshInstance3D",true,false):
		var box: AABB = node.global_transform * node.get_aabb()
		if not box.intersects(bounds):
			continue
		if not bounds.grow(0.002).encloses(box):
			print("FAIL vent moved off declared rectangle")
			quit(1)
			return
		if box.size.y>0.2:
			found = found or box.size.y > 1.95 and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not found or before != screens or not rig.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL mist footprint, collision or read-only input")
		quit(1)
		return
	print("PASS street kit mist")
	quit()
