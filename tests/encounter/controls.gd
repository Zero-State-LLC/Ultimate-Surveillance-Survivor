extends SceneTree
## Use Godot's input queue to exercise short taps and held levels across ticks.
var game


func _initialize():
	call_deferred("_play")


func key(code: Key, pressed: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func advance(count := 1):
	for i in count:
		game._physics_process(1.0 / 60)


func tap(code: Key):
	key(code, true)
	key(code, false)
	advance()


func _play():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	tap(KEY_TAB)
	var first: String = game.course.state.pulse.lockId
	tap(KEY_TAB)
	var second: String = game.course.state.pulse.lockId
	tap(KEY_ESCAPE)
	key(KEY_SPACE, true)
	advance(2)
	tap(KEY_ESCAPE)
	var frozen: bool = game.gate.paused and game.course.clock() == 2
	key(KEY_SPACE, false)
	advance()
	tap(KEY_ESCAPE)
	var resumed: bool = not game.gate.paused and game.course.clock() == 2
	tap(KEY_R)
	key(KEY_W, true)
	advance(56)
	key(KEY_W, false)
	advance(30)
	key(KEY_S, true)
	advance(56)
	key(KEY_S, false)
	advance(73)
	var delivered: bool = game.course.state.terminal == "clear" and game.course.clock() == 215
	await game.silence()
	game.queue_free()
	await process_frame
	if first != "126" or second != "125" or not frozen or not resumed or not delivered:
		print("FAIL queued controls ", [first,second,frozen,resumed,delivered])
		quit(1)
		return
	print("PASS queued controls")
	quit()
