extends "play.gd"
## Exercise the real Window input path in an isolated headless process.
func _initialize():
	super()
	_controls.call_deferred()

func _press(key: Key, down := true):
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	event.window_id = root.get_window_id()
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(key: Key):
	_press(key)
	_press(key,false)

func _controls():
	await process_frame
	var initial: String = trial.digest()
	_tap(KEY_ENTER)
	_press(KEY_D)
	for i in 6:
		await physics_frame
	_press(KEY_D,false)
	var ok: bool = state.tick > 1705 and state.player.x > -2074
	_tap(KEY_SPACE)
	await physics_frame
	ok = ok and state.player.invulnerableTicks > 0
	_tap(KEY_P)
	var held: String = trial.digest()
	for i in 3:
		await physics_frame
	ok = ok and trial.digest() == held and suspended
	_tap(KEY_R)
	ok = ok and trial.digest() == initial and waiting
	_tap(KEY_TAB)
	ok = ok and state.tick == 1705 and state.attack == "disk"
	_tap(KEY_M)
	ok = ok and reduced
	_tap(KEY_ENTER)
	root.focus_exited.emit()
	ok = ok and suspended
	print("PASS Service input" if ok else "FAIL Service input")
	quit(0 if ok else 1)
