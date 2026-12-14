extends SceneTree
## #26/#28 A01/A02. Score loops stay paused on Title, History and Settings so
## front-end screens remain silent and immediate teardown cannot leak voices.
var game


func _initialize():
	call_deferred("_run")


func press(code: Key):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0 / 60)


func voices() -> Array:
	return game.score.find_children("*", "AudioStreamPlayer", false, false)


func any_playing() -> bool:
	return voices().any(func(v): return v.playing)


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var deadline := Time.get_ticks_msec() + 5000
	while not voices().any(func(v): return v.stream != null) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not voices().any(func(v): return v.stream != null):
		print("FAIL score synthesis timed out")
		await game.silence()
		quit(1)
		return
	await process_frame
	var home_silent: bool = game.home.visible and not any_playing()
	# Open History (row 4) and verify silence persists.
	for i in 4:
		press(KEY_DOWN)
	press(KEY_ENTER)
	await process_frame
	var history_silent: bool = game.history.visible and not any_playing()
	press(KEY_ESCAPE)
	# Open Settings (row 5), change Music volume, and verify silence persists.
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_UP)
	press(KEY_ENTER)
	await process_frame
	var options_silent: bool = game.options.visible and not any_playing()
	press(KEY_ESCAPE)
	# Start Quick (row 1 from row 5 -> up 4) and confirm score starts in play.
	for i in 4:
		press(KEY_UP)
	press(KEY_ENTER)
	var picker_silent: bool = game.choosing and not any_playing()
	press(KEY_ENTER)
	game._physics_process(1.0 / 60)
	await process_frame
	var play_audible: bool = not game.home.visible and not game.choosing and any_playing()
	# Return to Title from pause and confirm score stops immediately.
	press(KEY_ESCAPE)
	press(KEY_HOME)
	await process_frame
	var return_silent: bool = game.home.visible and not any_playing()
	var ok := home_silent and history_silent and options_silent and picker_silent and play_audible and return_silent
	await game.silence()
	game.queue_free()
	await process_frame
	if not ok:
		print("FAIL title audio ", [home_silent, history_silent, options_silent, picker_silent, play_audible, return_silent])
		quit(1)
		return
	print("PASS title audio")
	quit()
