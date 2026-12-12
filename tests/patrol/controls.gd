extends SceneTree
var game

func _initialize():
	call_deferred("_play")

func tap(code: Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	game._physics_process(1.0/60)

func _play():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	tap(KEY_P)
	tap(KEY_LEFT)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	var entered: bool = game.course.state.study == "civic-patrol-002" and game.course.clock() == 0
	if entered:
		entered = game.course.state.pulse.loadout == "arcLoom" and game.course.state.identity.difficulty == "hard"
	tap(KEY_TAB)
	tap(KEY_P)
	var frozen: bool = game.course.clock() == 1
	tap(KEY_ESCAPE)
	tap(KEY_R)
	var retried: bool = game.course.clock() == 0 and game.course.state.study == "civic-patrol-002"
	tap(KEY_N)
	var left: bool = game.course.state.study == "residential-trace-002"
	await game.silence()
	game.queue_free()
	await process_frame
	if not (entered and frozen and retried and left):
		print("FAIL menu ",[entered,frozen,retried,left])
		quit(1)
		return
	print("PASS patrol controls")
	quit()
