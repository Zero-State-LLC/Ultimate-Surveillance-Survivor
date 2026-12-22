extends SceneTree
## #28 A01/A02. Stage the encounter and use a fresh, disposable profile with -- --home.
var game
var failures := 0


func _initialize():
	call_deferred("_run")


func check(ok: bool, detail: String):
	if not ok:
		print("FAIL ", detail)
		failures += 1


func tap(code: int, pad := false):
	for down in [true, false]:
		var event: InputEvent
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = code
		else:
			event = InputEventKey.new()
			event.keycode = code
			event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0 / 60)


func visible_text(view: Control) -> String:
	var words := PackedStringArray()
	for line in view.find_children("*", "Label", true, false):
		if line.is_visible_in_tree():
			words.append(line.text)
	return " ".join(words)


func verify_warning(view: Control, pad: bool):
	var text := visible_text(view)
	check("Session only" in text, "Missing warning for unavailable profile")
	check("Save and back" not in text, "Inconsistent failed-save footer")
	var warning := text.get_slice("Session only", 1).get_slice(".", 1)
	check(("gamepad B" if pad else "Esc") in warning and "Back again" not in warning,
		"Save failure must name the working exit button. Saw " + warning)


func recovery():
	check(game.home.visible and not game.home.profile, "Expected unavailable profile at title")
	for pad in [false, true]:
		var confirm: int = JOY_BUTTON_A if pad else KEY_ENTER
		var back: int = JOY_BUTTON_B if pad else KEY_ESCAPE
		for i in 2:
			tap(JOY_BUTTON_DPAD_UP if pad else KEY_UP, pad)
		tap(confirm, pad)
		check(game.options.visible, "Settings entry")
		if not game.enlarged:
			tap(confirm, pad)
		for i in 2:
			tap(JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN, pad)
		var details := visible_text(game.options)
		check("muted" in details.to_lower() and "muted" in game.options.accessibility_description.to_lower(),
			"Explain that captions still work when muted in help and accessible text")
		tap(back, pad)
		verify_warning(game.options, pad)
		# A backup notice replaces the error, but browsing still cannot save this session.
		game.options.set_notice("Profile backup saved")
		tap(JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN, pad)
		check("Session only" in visible_text(game.options), "Lost session-only status after a notice")
		tap(back, pad)
		check(game.home.visible, "Second back action should leave Settings")
		for i in 2:
			tap(JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN, pad)
		tap(confirm, pad)
		tap(JOY_BUTTON_BACK if pad else KEY_K, pad)
		tap(confirm, pad)
		tap(JOY_BUTTON_Y if pad else KEY_Q, pad)
		var rejected := visible_text(game.large)
		check("key" in rejected and "button" in rejected, "Invalid binding should name valid input types")
		tap(JOY_BUTTON_START if pad else KEY_ESCAPE, pad)
		tap(back, pad)
		verify_warning(game.large, pad)
		tap(back, pad)
		check("GAMEPLAY CONTROLS" not in visible_text(game.large) and game.choosing,
			"Second back action should return to setup")
		tap(back, pad)
		check(game.home.visible, "Return to title")


func training():
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check("Camera field" in visible_text(game.large),
		"Training start should identify the Camera field")
	var lesson: String = game.info.lesson
	check("WASD" in lesson and "Move into" in lesson and "Camera" in lesson, "Training needs a first action")
	var controls = game.controls
	var replacement := InputEventKey.new()
	replacement.physical_keycode = KEY_BRACKETRIGHT
	replacement.pressed = true
	check(controls.capture("dodge", replacement), "Dodge remap")
	var up := InputEventKey.new()
	up.physical_keycode = KEY_W
	up.keycode = KEY_W
	up.pressed = true
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	for tick in 45:
		game._physics_process(1.0 / 60)
	var release := up.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	lesson = game.info.lesson
	check("Camera contact" in lesson and controls.label("dodge",false) in lesson,
		"First contact must show remapped dodge")
	check("Aim" not in lesson, "No manual aiming action exists")
	for line in lesson.split("\n"):
		check(line.length() <= 46 and game.info.bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x <= 720,
			"Contact hint exceeds its plate at the remapped key size")


func history():
	var view := preload("res://history.gd").new()
	root.add_child(view)
	var route := preload("res://route.gd").new()
	var record := preload("res://receipt.gd").new()
	check(route.operation("quick","20261212","chorus","assist"), "Run history fixture")
	check(record.begin(route.state,"2026-12-14"), "Record start")
	var receipt := record.finish(route.kernel.digest(), true)
	for large in [false,true]:
		view.present([],0,false,large)
		var empty := visible_text(view)
		check("Quick" in empty and "Standard" in empty and "Daily" in empty,
			"Empty history should identify recorded modes")
		view.present([receipt],0,false,large)
		var text := visible_text(view)
		check("Auto-fire" in text and "Core contracts" in text and "Peak detection" in text,
			"History should distinguish automatic launches, contracts and detection")
		check("20261212" not in text + view.summary, "Seed leaked through history")
		for item in view.find_children("*", "Label", true, false):
			if item.is_visible_in_tree() and item.position.y >= 432 and item.position.y < 860 and item.position.x in [746.0,1320.0]:
				check(item.size.x <= 276, "History statistic wider than its column. Saw " + item.text)
	var incompatible: Dictionary = receipt.duplicate(true)
	incompatible.identity.rulesetVersion = "uss-rules-002"
	view.present([incompatible],0,false,false)
	check("Density" in visible_text(view) and view.summary.is_empty(), "Explain unsupported density records without admitting them")
	view.free()


func _run():
	if DirAccess.dir_exists_absolute("user://ultimate-v3") or DirAccess.make_dir_recursive_absolute("user://ultimate-v3/generation-1") != OK:
		print("FAIL fresh profile required")
		quit(2)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	history()
	recovery()
	training()
	await game.silence()
	print("PASS onboarding" if not failures else "FAIL onboarding " + str(failures))
	quit(0 if not failures else 1)
