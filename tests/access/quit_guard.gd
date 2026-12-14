extends SceneTree
## #26/#28 A02. Accidental Q during active unpaused play must never quit the
## game; Q quits only when paused or after a terminal outcome (matching B).
var game


func _initialize():
	call_deferred("_run")


func key(code: Key, pressed: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key):
	key(code, true)
	key(code, false)
	game._physics_process(1.0 / 60)


func tap_pad(code: JoyButton):
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0 / 60)


func advance(count := 1):
	for i in count:
		game._physics_process(1.0 / 60)


func _run():
	var terminal_mode := OS.get_cmdline_user_args().has("--terminal")
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	# Active unpaused play at tick 0 and tick > 0: Q and gamepad B must NOT quit.
	tap(KEY_Q)
	var alive_tick0: bool = not game.leaving and not game.gate.paused
	if not alive_tick0:
		print("FAIL unpaused Q quit at tick 0")
		quit(1)
		return
	key(KEY_W, true)
	advance(5)
	tap(KEY_Q)
	var alive_moving: bool = not game.leaving and not game.gate.paused and game.course.clock() >= 5
	tap_pad(JOY_BUTTON_B)
	var alive_pad_b: bool = not game.leaving and not game.gate.paused
	key(KEY_W, false)
	if not (alive_moving and alive_pad_b):
		print("FAIL unpaused quit ", [alive_moving, alive_pad_b])
		if not game.leaving:
			await game.silence()
		quit(1)
		return
	if terminal_mode:
		# Reset and complete Residential trace to terminal == "clear" (unpaused).
		tap(KEY_R)
		key(KEY_W, true)
		advance(56)
		key(KEY_W, false)
		advance(30)
		key(KEY_S, true)
		advance(56)
		key(KEY_S, false)
		advance(73)
		if not game.course.complete() or game.gate.paused or game.leaving:
			print("FAIL terminal setup ", [game.course.state.terminal, game.gate.paused, game.leaving])
			await game.silence()
			quit(1)
			return
		tap(KEY_Q)
		if not game.leaving:
			print("FAIL terminal Q did not quit")
			await game.silence()
			quit(1)
			return
		print("PASS quit guard terminal")
		# Let close_lab() finish silence() and exit cleanly with code 0.
		return
	# Pause mode: Esc pauses, then Q must quit cleanly.
	tap(KEY_ESCAPE)
	if not game.gate.paused or game.leaving:
		print("FAIL pause setup ", [game.gate.paused, game.leaving])
		await game.silence()
		quit(1)
		return
	tap(KEY_Q)
	if not game.leaving:
		print("FAIL paused Q did not quit")
		await game.silence()
		quit(1)
		return
	print("PASS quit guard paused")
	# Let close_lab() finish silence() and exit cleanly with code 0.
