extends SceneTree

func _initialize():
	var view = load("res://overlay.gd").new()
	root.add_child(view)
	view.caption = ""
	view.enlarged = true
	view.state = {"tick":4}
	for kind in ["cableCarCorrelator","autonomousInformant","relayWarden"]:
		var actor := {"kind":kind,"markedUntil":5,"guardedUntil":5,"disruptedUntil":5}
		if not view.has_method("actor_label") or view.actor_label(actor) != view.TYPES[kind]+"  ×+◇":
			print("FAIL status truncated")
			view.free()
			quit(1)
			return
		view.state.tick = 5
		if view.actor_label(actor) != view.TYPES[kind]:
			print("FAIL stale markers")
			view.free()
			quit(1)
			return
		view.state.tick = 4
	view.free()
	print("PASS enlarged markers")
	quit()
