extends "six.gd"
## U-09 A06. Quick Recovery stacks with Slipstream after the fourth pick.


func _initialize():
	var route := Course.new()
	var error := trial(route, "ghostStep", "slipstream")
	if not error:
		error = crossing(route)
	if error:
		print("FAIL combo tick ", route.clock(), " ", error)
		quit(1)
		return
	print("PASS combo ", route.kernel.digest())
	quit()


func crossing(route: Course) -> String:
	# Wait for the east Camera to reactivate, then dodge out to the south.
	const START := 1529
	var crossed := false
	while route.clock() < START + 42:
		var tick := route.clock() + 1
		var command := {"moveX":0, "moveZ":127 if tick > 1410 else 0,
			"dodge":tick in [START, START + 41, START + 42], "interact":false,
			"targetCycle":false, "choiceId":null}
		if not route.move(command) or route.clock() != tick:
			return "movement"
		var started := false
		for event in route.events:
			if event.eventType == "slipstream" and event.payload.startedTick == START:
				crossed = true
			if event.eventType == "dodgeStarted":
				started = true
		if tick == START + 41 and (started or route.state.player.cooldownTicks != 1):
			return "expected one tick left, got " + str(route.state.player.cooldownTicks)
		if tick == START + 42 and not started:
			return "dodge unavailable at 42 ticks"
	return "" if crossed else "missing clean crossing"
