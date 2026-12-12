extends SceneTree
const Route := preload("res://route.gd")
const Tour := preload("res://tour.gd")

func trial() -> bool:
	var route := Route.new()
	var tour := Tour.new()
	if not route.moderate("20261212","chorus","assist"):
		return false
	while route.clock() < 8460:
		if not tour.advance(route):
			return false
	var appeal := preload("res://appeal.gd").new()
	var tick := 0
	var phases := []
	var policies := []
	var announced := {}
	var warnings := {}
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	while tick < 4000 and not route.complete():
		if not appeal.advance(route):
			return false
		trace.update(JSON.stringify(route.events).to_utf8_buffer())
		for event in route.events:
			match event.eventType:
				"moderatePhase":
					phases.append(event.payload.fact.phase)
				"moderatePolicyWarning":
					var fact: Dictionary = event.payload.fact
					if fact.changeTick != route.clock()+60:
						return false
					announced[fact.policy] = fact.changeTick
				"moderatePolicy":
					var key: String = event.payload.fact.policy
					if announced.get(key) != route.clock():
						return false
					policies.append(key)
				"warning":
					if event.payload.kind == "algorithmicModerate":
						if event.payload.hitTick-route.clock()<60 or not route.state.pulse.forecasts.has(event.payload):
							return false
						warnings[event.payload.id] = event.payload.hitTick
				"damage":
					if event.payload.kind == "algorithmicModerate" and warnings.get(event.payload.id)!=route.clock():
						return false
		if "moderate" in route.state.gates:
			if phases != [2,3] or policies.slice(0,2) != ["safety","liberties"] or warnings.size()<3:
				return false
			print("PASS Court ",route.clock()," ",trace.finish().hex_encode()," ",route.kernel.digest())
			return true
		tick += 1
	print("FAIL Court ",route.clock()," ",route.state.player.x," ",route.state.get("moderate")," ",route.state.pulse.hp)
	return false

func _initialize():
	quit(0 if trial() else 1)
