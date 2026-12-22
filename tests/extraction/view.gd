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
		# C1 / A10. The guide previews the price before entering a ring.
		game._show_state()
		var preview: String = game.signals.captions().checkpoint
		var expected: Array = {"phoenixSteps":["Hold 5 s","Witch line"],"serviceGate":["Hold 6 s","Fog ring"],
			"transitExit":["Hold 7 s","Drone line"]}[zone.kind]
		if s.extraction.active or s.extraction.hold or expected[0] not in preview or expected[1] not in preview:
			print("FAIL exit preview ",zone.kind," ",preview)
			ok = false
		var font: Font = game.signals.bold
		for scale in [[17,686],[38,1920]]:
			if font.get_string_size(preview,HORIZONTAL_ALIGNMENT_LEFT,-1,scale[0]).x > scale[1]:
				print("FAIL exit width ",scale," ",preview)
				ok = false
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
