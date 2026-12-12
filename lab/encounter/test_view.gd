extends SceneTree
## A03 / A05. Public projection seam catches scale, axes, ground height,
## radius and camera-transform errors. Native occlusion still needs review.
func _initialize():
	call_deferred("_test")

func _test():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(7,25,14)
	camera.look_at(Vector3.ZERO)
	var view = load("res://overlay.gd").new()
	root.add_child(view)
	var field := {"x0":-256,"x1":512,"z0":-512,"z1":256}
	var corners: PackedVector2Array = view.field_polygon(camera, field, 384)
	var expected := [Vector3(-1,1.5,-2),Vector3(2,1.5,-2),Vector3(2,1.5,1),Vector3(-1,1.5,1)]
	if corners.size() != 4:
		quit(1)
		return
	for i in 4:
		if not corners[i].is_equal_approx(camera.unproject_position(expected[i])):
			quit(1)
			return
	var ring: PackedVector2Array = view.forecast_polygon(camera, {"x":256,"y":128,"z":0,"radius":512})
	for v in [Vector3(3,0.5,0),Vector3(1,0.5,2),Vector3(-1,0.5,0),Vector3(1,0.5,-2)]:
		var point := camera.unproject_position(v)
		if not Array(ring).any(func(p): return point.is_equal_approx(p)):
			quit(1)
			return
	# The final hit survives Vendor removal and follows camera movement.
	var before := {"player":{"id":"1"},"pulse":{"enemies":[{"id":"2","x":256,"y":128,"z":0}]}}
	var after := {"tick":20,"pulse":{"enemies":[]}}
	view.consume([{"eventType":"damage","tick":20,"primaryId":"1","secondaryId":"2",
		"payload":{"amount":5,"attempted":15,"sync":true}}],before)
	view.set_view(after,"",false,false,false)
	camera.position.x += 1
	var hits: Array = view.hit_labels(camera)
	if hits.size()!=1 or hits[0].text!="SYNC −5" or not hits[0].anchor.is_equal_approx(camera.unproject_position(Vector3(1,2.8,0))):
		print("FAIL final Sync impact")
		quit(1)
		return
	after.tick = 37
	if view.hit_labels(camera).size()!=1:
		quit(1)
		return
	after.tick = 38
	if not view.hit_labels(camera).is_empty():
		quit(1)
		return
	before.tick = 40
	before.pulse.enemies.append({"id":"3","x":512,"y":128,"z":0})
	view.consume([{"eventType":"damage","tick":41,"primaryId":"1","secondaryId":"2",
		"payload":{"id":"16","kind":"arcLoom","amount":7,"secondary":false,"sync":false}},
		{"eventType":"damage","tick":41,"primaryId":"1","secondaryId":"3",
		"payload":{"id":"16","kind":"arcLoom","amount":3,"secondary":true,"sync":false}}],before)
	after.tick = 41
	if not view.has_method("links") or view.links().size()!=1 or view.links()[0].to != Vector3(2,1.5,0):
		print("FAIL missing chain after impact")
		quit(1)
		return
	after.tick = 53
	if view.links():
		print("FAIL expired chain")
		quit(1)
		return
	view.free()
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var entrance: Vector3 = game.info.signal_goal()
	if entrance != Vector3(-72,0,-3):
		print("FAIL expected three metre entrance ",entrance)
		quit(1)
		return
	var settled: Dictionary = game.course.state.duplicate(true)
	settled.traceTicks = 30
	settled.pulse.targetId = "125"
	game.info.set_view(settled,"",false,false,false)
	if game.info.guidance(false) != "Auto-fire active   /   Keep moving":
		print("FAIL target guidance")
		quit(1)
		return
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	game._input(click)
	game._physics_process(1.0/60)
	var cycled: bool = game.course.clock()==1 and game.course.state.pulse.lockId!=""
	click.button_index = MOUSE_BUTTON_RIGHT
	game._input(click)
	game._physics_process(1.0/60)
	var dodged: bool = game.course.state.player.dodgeTicks==18
	await game.silence()
	game.queue_free()
	await process_frame
	if not cycled or not dodged:
		print("FAIL mouse cycle or dodge")
		quit(1)
		return
	print("PASS encounter projection")
	quit()
