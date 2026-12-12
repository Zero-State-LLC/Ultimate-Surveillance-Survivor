extends SceneTree
func _initialize():
	var route := preload("res://route.gd").new()
	var tape := preload("res://departure.gd").new()
	if not tape.has_method("sidestep") or not route.extraction("20261212","chorus","assist"):
		quit(1)
		return
	var hp := 0
	var warned := false
	while not route.complete() and route.clock()<12200:
		if not tape.sidestep(route):
			quit(1)
			return
		if route.state.extraction.hold==1:
			hp = route.state.pulse.hp
		if hp and route.events.any(func(event): return event.eventType=="warning" and event.payload.kind=="sutroSignalWitch"):
			warned = true
	if not warned or route.state.pulse.hp!=hp or route.state.terminal!="extracted" or route.clock()!=12164:
		print("Missed ",route.clock()," ",hp," ",route.state.pulse.hp)
		quit(1)
		return
	print("PASS sidestep ",hp," ",route.kernel.digest())
	quit()
