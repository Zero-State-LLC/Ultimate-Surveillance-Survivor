extends SceneTree
## #29 A15. Synthetic input dispatch through menu selection only, excluding drawing.

func _initialize():
	call_deferred("run")

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var samples := []
	for i in 1000:
		var event := InputEventKey.new()
		event.keycode = KEY_DOWN
		event.physical_keycode = KEY_DOWN
		event.pressed = true
		var t := Time.get_ticks_usec()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		var delta := Time.get_ticks_usec()-t
		if not game.home.visible or game.home.index!=(i+1)%game.home.OPTIONS.size():
			print("FAIL title navigation ",i)
			quit(1)
			return
		samples.append(delta)
		var release := event.duplicate()
		release.pressed = false
		Input.parse_input_event(release)
		Input.flush_buffered_events()
		await process_frame
	samples.sort()
	print("title us p50 p95 p99 max ",[samples[499],samples[949],samples[989],samples[999]])
	await game.silence()
	quit()
