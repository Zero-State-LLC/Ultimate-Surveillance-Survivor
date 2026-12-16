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
	tap(KEY_P)
	tap(KEY_TAB)
	tap(KEY_ENTER)
	if game.course.state.study != "civic-workshop-001":
		print("FAIL no upgrade session")
		await game.silence()
		quit(1)
		return
	tap(KEY_TAB)
	for tick in 800:
		if game.course.state.build.pending:
			break
		advance()
	var stop: int = game.course.clock()
	tap(KEY_ENTER)
	advance(4)
	var frozen: bool = game.course.clock()==stop and game.course.state.build.pending=="branch"
	tap(KEY_DOWN)
	advance(2)
	key(KEY_ENTER,true)
	advance(4)
	key(KEY_ENTER,false)
	var chosen: bool = game.course.state.build.branch=="ricochetPulse" and game.course.clock()==stop
	key(KEY_W,true)
	advance(3)
	key(KEY_W,false)
	advance()
	var held: bool = game.course.clock()==stop
	advance()
	var resumed: bool = game.course.clock()==stop+1
	await game.silence()
	game.queue_free()
	await process_frame
	if not (frozen and chosen and held and resumed):
		print("FAIL upgrade gate ",[frozen,chosen,held,resumed])
		quit(1)
		return
	print("PASS checkpoint menu")
	quit()
