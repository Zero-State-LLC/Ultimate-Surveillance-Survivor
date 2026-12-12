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

func check() -> bool:
	input(KEY_P)
	input(KEY_TAB)
	input(KEY_TAB)
	input(KEY_ENTER)
	if game.course.state.study != "civic-extraction-001":
		return false
	input(KEY_Y)
	var clock: int = game.course.clock()
	if clock != 1 or game.course.state.contracts.remaining != 1199:
		return false
	input(KEY_ESCAPE)
	input(JOY_BUTTON_DPAD_DOWN,true)
	for i in 10:
		game._physics_process(1.0/60)
	if game.course.clock() != clock or game.course.state.contracts.remaining != 1199:
		return false
	input(KEY_ENTER)
	game._physics_process(1.0/60)
	if game.course.clock()!=2:
		return false
	input(KEY_R)
	input(JOY_BUTTON_DPAD_DOWN,true)
	if game.course.state.contracts.history:
		return false
	input(JOY_BUTTON_B,true)
	if game.course.state.contracts.history.get("token") != "declined":
		return false
	game._physics_process(1.0/60)
	input(JOY_BUTTON_LEFT_STICK,true)
	return game.course.state.contracts.side == "rescue" and game.course.state.contracts.remaining==1199

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS contract controls" if ok else "FAIL contract controls"," ",game.course.clock())
	await game.silence()
	quit(0 if ok else 1)
