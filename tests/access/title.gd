extends SceneTree
var game

func _initialize():
	call_deferred("_run")

func input(code: int, pad := false):
	for down in [true,false]:
		var event: InputEvent
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = code
		else:
			event = InputEventKey.new()
			event.keycode = code
			event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0/60)

func click(x: int, y: int):
	var event := InputEventMouseButton.new()
	event.position = Vector2(x,y)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	game._input(event)

func check() -> bool:
	if not game.home.visible:
		return false
	for i in 5:
		input(KEY_DOWN)
	input(KEY_ENTER)
	if game.leaving or not game.options.visible:
		return false
	input(KEY_ENTER)
	if not game.enlarged:
		return false
	click(90,252)
	if not game.enlarged:
		return false
	click(90,411)
	click(90,556)
	click(90,720)
	if not game.signals.contrast or not game.rumble or game.mix[0]!=75:
		return false
	if not game.has_method("_feedback"):
		return false
	var before := {"pulse":{"hp":50},"player":{"dodgeTicks":0}}
	var after := {"pulse":{"hp":50},"player":{"dodgeTicks":18}}
	game.pad_id = 3
	game.gamepad = true
	if game._feedback(before,after,[2]) or game._feedback(before,before,[3]):
		return false
	if game._feedback(before,after,[3])!=Vector3(0.28,0,0.06):
		return false
	after.pulse.hp = 40
	if game._feedback(before,after,[3])!=Vector3(0.24,0.46,0.12):
		return false
	game.gamepad = false
	if game._feedback(before,after,[3]):
		return false
	click(1580,1000)
	if not game.home.visible or game.course.clock()!=0:
		return false
	var fresh = load("res://main.tscn").instantiate()
	root.add_child(fresh)
	fresh.set_physics_process(false)
	var valid: bool = fresh.enlarged and fresh.home.visible and fresh.info.contrast and fresh.rumble and fresh.mix[0]==75
	await fresh.silence()
	fresh.queue_free()
	return valid

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := await check()
	print("PASS title options" if ok else "FAIL title options")
	if not game.leaving:
		await game.silence()
	quit(0 if ok else 1)
