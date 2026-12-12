extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.contracts = true
	game.network = true
	game.patrol = true
	game.reset()
	var s: Dictionary = game.course.state
	s.contracts.core = "done"
	s.contracts.side = ""
	s.contracts.target = {}
	s.contracts.history.token = "complete"
	s.gates = ["open","restore","daemon","moderate"]
	s.extraction = game.course.kernel._exit.step(s)
	var digest: String = game.course.kernel.digest()
	var ok: bool = s.extraction.routes.size()==3
	for i in 3:
		var zone: Dictionary = s.extraction.routes[i]
		for key in ["x","y","z","surface"]:
			s.player[key] = zone[key]
		game.enlarged = i==1
		game._show_state()
		var goal: Dictionary = game.info.contract_goal()
		if goal.get("kind")!=zone.kind or not game.signals.captions().checkpoint.contains(zone.kind.capitalize()):
			ok = false
			break
		var key = InputEventKey.new() if i==0 else InputEventJoypadButton.new()
		if i==0:
			key.keycode = KEY_V
		else:
			key.button_index = JOY_BUTTON_LEFT_SHOULDER
		key.pressed = true
		game._input(key)
	s.extraction.active = "transitExit"
	s.extraction.hold = 360
	game._show_state()
	ok = ok and game.info.contract_goal().kind=="transitExit" and game.signals.captions().checkpoint.contains("1.0 s")
	ok = ok and game.course.kernel.digest()==digest
	await game.silence()
	print("PASS exit view" if ok else "FAIL exit view")
	quit(0 if ok else 1)
