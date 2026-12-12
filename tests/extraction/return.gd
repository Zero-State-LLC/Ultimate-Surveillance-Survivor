extends SceneTree
## A10. Lose a live hold, turn back and survive the remaining finite response.
func _initialize():
	var route := preload("res://route.gd").new()
	if not route.extraction("20261212","chorus","assist"):
		quit(1)
		return
	var script = load("res://departure.gd").new()
	if not script.has_method("turn_back"):
		print("FAIL missing return route")
		quit(1)
		return
	var arrivals := 0
	var entries := 0
	var resets := 0
	var last := 0
	var last_hold := 0
	var endings := 0
	while not route.complete() and route.clock()<13000:
		if not script.turn_back(route):
			quit(1)
			return
		if route.clock()<11865:
			continue
		for event in route.events:
			match event.eventType:
				"exitEntered":
					entries += 1
					if route.state.extraction.hold!=1:
						quit(1)
						return
				"exitReset":
					resets += 1
					if route.state.extraction.hold!=0 or last_hold<60 or route.state.director.pending:
						quit(1)
						return
				"reinforcement":
					if event.payload.get("summoned",false):
						if route.clock()-last<120:
							quit(1)
							return
						last = route.clock()
						arrivals += 1
				"studyEnded":
					endings += 1
		last_hold = route.state.extraction.hold
	print("Return ",route.clock()," ",entries," ",resets," ",arrivals," ",endings," ",route.state.terminal)
	if entries==2 and resets==1 and arrivals==3 and endings==1 and route.state.terminal=="extracted":
		print("PASS return ",route.clock()," ",route.kernel.digest())
		quit()
	else:
		quit(1)
