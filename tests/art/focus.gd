extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var voices = game.score.find_children("*","AudioStreamPlayer",false,false)
	var deadline := Time.get_ticks_msec()+5000
	while not voices[0].playing and Time.get_ticks_msec()<deadline:
		await process_frame
	var ok: bool = voices[0].playing
	game._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await process_frame
	ok = ok and game.gate.paused and not voices[0].playing
	game._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	for button in [JOY_BUTTON_A,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_X]:
		for step in 4:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			event.pressed = true
			game._input(event)
			game._show_state()
	ok = ok and game.mix == [0,0,0] and game.course.clock()==0 and not voices[0].playing
	await game.silence()
	print("PASS focus" if ok else "FAIL focus")
	quit(0 if ok else 1)
