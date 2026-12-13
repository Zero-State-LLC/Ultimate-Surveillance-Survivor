extends SceneTree
const Route := preload("res://route.gd")
const Tour := preload("res://tour.gd")

func trial(disrupt: bool) -> String:
	var route := Route.new()
	var tour := Tour.new()
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	if not route.daemon("20261212","chorus","assist"):
		return ""
	var phases := []
	var opened := 0
	var interrupts := 0
	var after := 0
	while route.clock()<9000:
		if not tour.advance(route,disrupt):
			print("Rejected ",route.clock()," ",route.state.build.options," ",route.state.terminal)
			return ""
		var s := route.state
		for e in route.events:
			if e.eventType == "daemonPhase":
				phases.append(e.payload.fact.phase)
			if e.eventType == "daemonVulnerable" and e.payload.fact.reason == "interrupt":
				interrupts += 1
			if e.eventType == "courtUnlocked":
				if opened or s.contact.exposure!=700 or s.contact.detection=="lockdown" or s.build.pending!="perk":
					return ""
				opened = s.tick
				after = s.pulse.hp
		if opened and s.tick <= opened+120 and s.pulse.hp < after:
			return ""
		trace.update(JSON.stringify(route.events).to_utf8_buffer())
	var end := route.state
	if not opened or phases != [2,3] or (interrupts>0)!=disrupt or tour.picks!=7 or end.build.milestones!=2:
		print("Partial ",opened," ",phases," ",interrupts," ",tour.picks)
		return ""
	if end.gates != ["open","restore","daemon"] or end.daemon.status!="defeated":
		return ""
	return str(opened," ",interrupts," ",trace.finish().hex_encode()," ",route.kernel.digest())

func _initialize():
	var direct := trial(false)
	var exposed := trial(true)
	if direct and exposed:
		print("PASS daemon ",direct," ",exposed)
		quit()
	else:
		print("FAIL daemon ",direct," ",exposed)
		quit(1)
