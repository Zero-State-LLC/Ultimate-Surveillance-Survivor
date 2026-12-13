extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.gate.pause()
	game._show_state()
	for key in [KEY_1,KEY_2,KEY_3]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		game._input(event)
		game._show_state()
	var ok: bool = game.get("mix") == [75,75,75] and game.course.clock()==0
	await game.silence()
	print("PASS mixer" if ok else "FAIL mixer")
	quit(0 if ok else 1)
