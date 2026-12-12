extends RefCounted
## Practice replay through the Court. Respond to projected warnings only.
func advance(route) -> bool:
	var s: Dictionary = route.state
	var p: Dictionary = s.player
	var input := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
	if s.build.pending:
		input.choiceId = "vitality" if "vitality" in s.build.options else s.build.options.front()
	elif p.x < 128*256-20:
		input.moveX = 127
	if not s.build.pending:
		for warning in s.pulse.forecasts:
			if warning.surface == p.surface and warning.hitTick-s.tick == 5 and p.cooldownTicks <= 1:
				input.moveX = 0
				input.moveZ = -127 if p.z>0 else 127
				input.dodge = true
				break
	return route.move(input)
