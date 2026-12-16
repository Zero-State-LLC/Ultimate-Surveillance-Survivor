extends SceneTree
## Compare repeatable pressure and burst damage in the actual practice route.
const Route := preload("res://route.gd")

func _initialize():
	var proof := []
	for style in ["sprint","return","north","line","idle"]:
		var data := measure(style)
		print("Route ",style," ",data)
		if not data or (style in ["sprint","north"] and (not data.arrivals or data.gap >= 3600)):
			print("FAIL no sustained pressure ",style)
			quit(1)
			return
		if style == "return" and (data.tick <= 1200 or data.burst >= 63):
			print("FAIL incomplete return or stacked damage")
			quit(1)
			return
		proof.append(data)
	print("PASS pressure ",JSON.stringify(proof).sha256_text())
	quit()


func direction(style: String, tick: int) -> Vector2i:
	match style:
		"sprint":
			return Vector2i.RIGHT if tick <= 220 else Vector2i.UP
		"north":
			return Vector2i.UP
		"return":
			return Vector2i.UP if tick <= 900 else (Vector2i.DOWN if tick <= 1200 else Vector2i.ZERO)
		"line":
			return Vector2i.RIGHT if (tick-1)%400 < 200 else Vector2i.LEFT
	return Vector2i.ZERO


func measure(style: String) -> Dictionary:
	var route := Route.new()
	if not route.patrol("20261212","civicPulse","normal"):
		return {}
	var last := 0
	var recent := []
	var damage := 0
	var data := {"tick":0,"hp":100,"gap":0,"lockdown":0,"burst":0,"arrivals":0}
	for tick in range(1,5401):
		var axis := direction(style,tick)
		if not route.move({"moveX":axis.x*127,"moveZ":axis.y*127,"targetCycle":tick==1 and axis==Vector2i.ZERO,
				"interact":false,"choiceId":null,"dodge":false}):
			return {}
		if route.state.contact.detection == "lockdown":
			data.lockdown += 1
		for event in route.events:
			match event.eventType:
				"launch","warning":
					data.gap = maxi(data.gap,tick-last)
					last = tick
				"reinforcement":
					data.arrivals += 1
				"damage":
					if event.secondaryId != route.state.player.id:
						continue
					while recent and tick-recent.front().tick >= 60:
						damage -= recent.pop_front().payload.amount
					recent.append(event)
					damage += event.payload.amount
					data.burst = maxi(data.burst,damage)
		if route.complete():
			break
	data.gap = maxi(data.gap,route.clock()-last)
	data.tick = route.clock()
	data.hp = route.state.pulse.hp
	return data
