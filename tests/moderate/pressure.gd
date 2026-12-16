extends SceneTree
## A four-warning Court frame and a player-centered floor attack.
func _initialize():
	call_deferred("run")

func run():
	var route := preload("res://route.gd").new()
	route.moderate("20261212","civicPulse","normal")
	var frame := route.state
	var net := preload("res://signals.gd").new()
	var large := preload("res://large.gd").new()
	var cues := preload("res://spatial.gd").new()
	root.add_child(large)
	root.add_child(cues)
	cues.toggle()
	frame.tick = 1
	var hazard := {}
	var names := ["autonomousInformant","interceptorDrone","victorianVendor","algorithmicModerate"]
	for i in names.size():
		hazard = {"id":str(i),"shape":"disk","kind":names[i],"damage":18,"hitTick":61,
			"x":frame.player.x-1024,"y":0,"z":frame.player.z}
		frame.pulse.forecasts.append(hazard)
	net.present(frame,[],false,false)
	large.present(frame,false,false,{},0,"",net.captions(),false)
	var count := 0
	for label in large.get_children():
		if label.visible and label.position.y==205:
			if label.position.x>=0 and label.position.x+label.size.x<=1920:
				count += 1
	var origin: Dictionary = frame.pulse.enemies.front()
	origin.x = frame.player.x+1024
	origin.z = frame.player.z
	cues.present(frame,frame,[{"eventType":"warning","primaryId":origin.id,"payload":hazard}])
	var result := cues.caption()
	cues.present(frame,frame,[{"eventType":"moderatePhase","primaryId":origin.id,"payload":{"fact":{"phase":2}}}])
	var phase := cues.caption()
	net.free()
	cues.shutdown()
	await process_frame
	if count!=4 or "DISK LEFT" not in result or "PHASE 2" not in phase:
		print("FAIL Court pressure ",count," ",result," ",phase)
		quit(1)
		return
	print("PASS Court pressure")
	quit()
