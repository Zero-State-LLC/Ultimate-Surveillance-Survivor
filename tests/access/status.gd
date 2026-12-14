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
	for kind in view.TYPES:
		var hint: String = view.retry_hint(kind) if view.has_method("retry_hint") else ""
		var font := ThemeDB.fallback_font
		if hint.is_empty() or font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x>800 or font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x>1880:
			print("FAIL retry guidance ",kind," ",hint)
			view.free()
			quit(1)
			return
	for pair in [["improperSearchDaemon","ring"],["relayWarden","circle"],["interceptorDrone","sideways"],["autonomousInformant","arc"],["algorithmicModerate","line"]]:
		if not view.retry_hint(pair[0]).contains(pair[1]):
			print("FAIL wrong hazard ",pair)
			view.free()
			quit(1)
			return
	view.free()
	print("PASS enlarged markers")
	quit()
