extends SceneTree
## U-16 A01 A02 A14. The shell owns one ambience node and the runtime buses. Ambience is silent on
## Title and in pause, follows the city district in a Quick run, honours Master and Effects, and
## teardown releases every stream and leaves the buses at unity. Score-independent, so it also
## runs in the silent SDK build.
const Mix := preload("res://mix.gd")
const Soundscape := preload("res://soundscape.gd")
var game
var failed := false

func _initialize():
	_run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)

func press(code: Key):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0 / 60)

func quiet() -> bool:
	return game.ambience.voices().all(func(v): return not v.playing)

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check(Mix.layout().size() == 4, "Runtime buses exist")
	check(game.ambience.get_parent() == game, "Shell owns the ambience node")
	var deadline := Time.get_ticks_msec() + 30000
	while not game.ambience.prepared() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(game.ambience.prepared(), "Ambience prepared")
	await process_frame
	check(game.home.visible and quiet(), "Title is silent")
	press(KEY_DOWN)
	press(KEY_ENTER)
	check(game.choosing and quiet(), "Picker is silent")
	press(KEY_ENTER)
	for i in 120:
		game._physics_process(1.0 / 60)
		await process_frame
	var amb = game.ambience
	check(amb._district in Soundscape.DISTRICTS, "Ambience follows the city district: " + amb._district)
	check(amb._beds[amb._front].playing and amb._beds[amb._front].volume_db > -60, "District bed audible in play")
	press(KEY_ESCAPE)
	await process_frame
	check(game.gate.paused and quiet(), "Pause silences ambience")
	for key in [KEY_1, KEY_2]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		game._input(event)
	check(game.mix[0] == 75 and game.mix[1] == 75 and is_equal_approx(amb._gain, linear_to_db(0.75*0.75)), "Master and Effects reach ambience")
	game.cues.toggle()
	press(KEY_ESCAPE)
	for i in 10:
		game._physics_process(1.0 / 60)
		await process_frame
	check(not game.gate.paused and game.cues.muted and quiet(), "Mute silences ambience in play")
	await game.silence()
	check(amb.voices().all(func(v): return not v.playing and v.stream == null), "Teardown releases ambience streams")
	check(Mix.layout().values().all(func(b): return b.db == 0.0), "Teardown leaves buses at unity")
	game.queue_free()
	await process_frame
	if not failed:
		print("PASS audio shell")
	quit(int(failed))
