extends SceneTree
## #28 A02. Active gamepad disconnect pauses play safely, clears pad state for
## immediate keyboard fallback, and allows clean reconnect without rumble errors.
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


func pad_tap(code: JoyButton, device: int):
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.device = device
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0 / 60)


func advance(count := 1):
	for i in count:
		game._physics_process(1.0 / 60)


func check() -> bool:
	game.rumble = true
	pad_tap(JOY_BUTTON_X, 3)
	advance(2)
	var before_tick: int = game.course.clock()
	if not game.gamepad or game.pad_id != 3 or game.gate.paused or before_tick < 2:
		print("FAIL pad setup ", [game.gamepad, game.pad_id, game.gate.paused, before_tick])
		return false
	# Unrelated pad disconnect must NOT disturb active device 3.
	Input.joy_connection_changed.emit(9, false)
	if game.gate.paused or game.pad_id != 3 or not game.gamepad:
		print("FAIL unrelated disconnect ", [game.gate.paused, game.pad_id, game.gamepad])
		return false
	# Active pad disconnect must pause immediately, clear pad_id, and switch to keyboard prompts.
	Input.joy_connection_changed.emit(3, false)
	advance(2)
	var paused_safe: bool = (
		game.gate.paused
		and game.pad_id == -1
		and not game.gamepad
		and game.course.clock() == before_tick
	)
	var before := {"pulse": {"hp": 50}, "player": {"dodgeTicks": 0}}
	var after := {"pulse": {"hp": 40}, "player": {"dodgeTicks": 18}}
	var rumble_safe: bool = game._feedback(before, after, Input.get_connected_joypads()) == Vector3.ZERO
	if not (paused_safe and rumble_safe):
		print("FAIL disconnect pause ", [paused_safe, rumble_safe, game.gate.paused, game.pad_id, game.gamepad])
		return false
	# Keyboard immediately resumes and drives gameplay.
	advance(1) # neutral frame
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	advance(1)
	key(KEY_W, true)
	advance(3)
	key(KEY_W, false)
	var kb_recovered: bool = not game.gate.paused and game.course.clock() > before_tick
	if not kb_recovered:
		print("FAIL keyboard recovery ", [game.gate.paused, game.course.clock(), before_tick])
		return false
	# Reconnect on device 4 recovers gamepad state cleanly.
	Input.joy_connection_changed.emit(4, true)
	pad_tap(JOY_BUTTON_X, 4)
	var pad_recovered: bool = game.gamepad and game.pad_id == 4 and not game.gate.paused
	if not pad_recovered:
		print("FAIL pad reconnect ", [game.gamepad, game.pad_id, game.gate.paused])
		return false
	# Switching back to keyboard then unplugging idle pad 4 must NOT interrupt keyboard play.
	key(KEY_W, true)
	advance(1)
	key(KEY_W, false)
	Input.joy_connection_changed.emit(4, false)
	if game.gate.paused or game.gamepad:
		print("FAIL idle pad disconnect interrupted keyboard ", [game.gate.paused, game.gamepad])
		return false
	# Focus out with disconnected pad id must stay error-free.
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	return game.gate.paused


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS gamepad disconnect" if ok else "FAIL gamepad disconnect")
	if not game.leaving:
		await game.silence()
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
