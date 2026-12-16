extends SceneTree

func _initialize():
	call_deferred("_exercise")

func _exercise():
	var route := preload("res://route.gd").new()
	var audio := preload("res://spatial.gd").new()
	root.add_child(audio)
	audio.toggle()
	if not route.patrol("20261212","arcLoom","normal"):
		quit(1)
		return
	var seen := false
	for tick in range(1,15):
		var before := route.state
		route.move({"moveX":0,"moveZ":0,"dodge":false,"targetCycle":tick==1,"interact":false,"choiceId":null})
		audio.present(before,route.state,route.events)
		if tick==1:
			seen = "LINE RIGHT" in audio.caption() and "DISK RIGHT" in audio.caption()
	var caption := audio.caption()
	audio.shutdown()
	audio.queue_free()
	await process_frame
	if not seen or route.state.pulse.forecasts or "LINE" in caption or "DISK" in caption or "RIGHT" not in caption:
		print("FAIL stale warnings ",caption)
		quit(1)
		return
	print("PASS interrupted forecasts")
	quit()
