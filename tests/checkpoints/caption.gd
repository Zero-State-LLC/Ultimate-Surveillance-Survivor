extends "six.gd"
## A branch selection must not discard the triggering node caption.
func _initialize():
	call_deferred("_exercise")


func _exercise():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.patrol = true
	game.workshop = true
	game.network = true
	game.difficulty = 0
	game.kit = 1
	if not game.reset():
		quit(1)
		return
	for leg in TAPE:
		while game.course.clock() < leg[0] and not game._offered():
			game._advance({"moveX":127*leg[1],"moveZ":127*leg[2],"interact":leg[3],
				"dodge":leg[4],"targetCycle":false,"choiceId":null})
			game._show_state()
			if game.course.clock()%12 == 0:
				await process_frame
		if game._offered():
			break
	var hidden: bool = not game.signals.visible
	var offered: bool = game._offered()
	game._advance({"moveX":0,"moveZ":0,"interact":false,"dodge":false,"targetCycle":false,"choiceId":"signalJammer"})
	game._show_state()
	var text: Dictionary = game.signals.captions()
	await game.silence()
	game.queue_free()
	await process_frame
	if not hidden or not offered or "Suppressed" not in text.feedback:
		print("FAIL caption ",text.feedback)
		quit(1)
		return
	print("PASS protected caption")
	quit()
