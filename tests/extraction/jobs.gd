extends SceneTree
func _initialize():
	run.call_deferred()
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
	s.contracts.target = {}
	s.gates = ["open","daemon","moderate"]
	s.extraction = game.course.kernel._exit.step(s)
	game.gamepad = true
	game._show_state()
	var press := InputEventJoypadButton.new()
	press.pressed = true
	press.button_index = JOY_BUTTON_LEFT_STICK
	game._input(press)
	var ok: bool = game.decision=="accept" and game.signals.captions().side.contains("Accept")
	s.contracts.sideState = "active"
	s.contracts.remaining = 600
	game._show_state()
	var goal: Dictionary = game.info.contract_goal()
	ok = ok and game.signals.captions().side.contains("10.0 s") and goal.get("kind") == "ramp" and goal.z>0
	await game.silence()
	print("PASS late jobs" if ok else "FAIL late jobs")
	quit(0 if ok else 1)
