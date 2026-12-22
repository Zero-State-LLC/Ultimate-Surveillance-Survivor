extends SceneTree

## Enter through the actual title, inspect the civic edition and confirm the first command.
var game

func _initialize():
	_run.call_deferred()

func press(code: int):
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	game._physics_process(1.0/60)

func check() -> bool:
	if not game.home.visible or not game.civic_rules or game.density_rules or not game.enlarged or not game.reduced:
		return false
	if not game.home.accessibility_name.contains("Civic Seam") or "density" in game.info.unlock_hint():
		return false
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	if not game.choosing or game.info.selection.mode != "standard":
		return false
	press(KEY_ENTER)
	press(KEY_TAB)
	return game.course.clock() == 1 and game.course.state.identity.rulesetVersion == "uss-rules-003" and game.journal.eligible

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS Civic title to Standard" if ok else "FAIL Civic launch")
	await game.silence()
	quit(0 if ok else 1)
