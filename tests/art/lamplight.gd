extends SceneTree
## #24 A04 A14. A light changing districts must be dark before it moves.
func _initialize():
	run.call_deferred()

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var start: Dictionary = game.course.state.duplicate(true)
	var pad: Dictionary = game.course.world.recipe.surfaces[0]
	var light := 0.0
	var last := {}
	var ok := true
	for metre in range(0,65):
		var frame := start.duplicate(true)
		frame.tick = 7200
		frame.player.x = pad.x+metre*256
		frame.player.z = pad.z
		game.course.state = frame
		game._show_state()
		for lamp in game.city._weather._lamps:
			var strength: float = lamp.light_energy if lamp.visible else 0.0
			if metre==0:
				light += strength
			if last.has(lamp) and last[lamp][0] != lamp.position and maxf(strength,last[lamp][1])>0.001:
				ok = false
			last[lamp] = [lamp.position,strength]
	ok = ok and light>0 and game.city._weather._lamps.size()==5
	await game.silence()
	game.free()
	print("PASS street lighting" if ok else "FAIL street lighting")
	quit(0 if ok else 1)
