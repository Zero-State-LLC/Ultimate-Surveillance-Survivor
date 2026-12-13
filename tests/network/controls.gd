extends SceneTree
var game


func _initialize():
	call_deferred("_test")


func press(code: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func advance(ticks: int):
	for i in ticks:
		game._physics_process(1.0/60)


func _test():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	if game.course.state.study != "civic-network-002":
		print("FAIL network startup")
		quit(1)
		return
	press(KEY_A,true)
	advance(107)
	press(KEY_A,false)
	press(KEY_W,true)
	advance(187)
	press(KEY_W,false)
	press(KEY_E,true)
	advance(59)
	var selected: bool = game.course.state.nodes.targetId == "71" and game.course.state.nodes.holdTicks == 59
	advance(1)
	press(KEY_E,false)
	var muted: bool = game.course.state.contact.cameras[0].field.is_empty() and game.course.state.contact.recoveryFloor == 0
	advance(119)
	muted = muted and game.course.state.contact.cameras[0].field.is_empty()
	advance(1)
	var restored: bool = game.course.state.contact.cameras[0].contact
	press(KEY_E,true)
	for i in 3:
		press(KEY_TAB,true)
		advance(1)
		press(KEY_TAB,false)
		advance(23)
	press(KEY_E,false)
	var retired: bool = game.course.state.nodes.destroyedCameras == 1 and game.course.state.contact.recoveryFloor == 50
	press(KEY_N,true)
	advance(1)
	press(KEY_N,false)
	var running: bool = game.course.state.has("nodes")
	press(KEY_ESCAPE,true)
	advance(1)
	press(KEY_ESCAPE,false)
	press(KEY_N,true)
	advance(1)
	press(KEY_N,false)
	var changed: bool = game.course.state.study == "residential-trace-002" and game.course.clock() == 0
	await game.silence()
	game.queue_free()
	await process_frame
	if not (selected and muted and restored and retired and running and changed):
		print("FAIL network controls ", [selected,muted,restored,retired,running,changed])
		quit(1)
		return
	print("PASS network controls")
	quit()
