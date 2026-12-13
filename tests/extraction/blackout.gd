extends SceneTree
## #23 A10/A12. Win at Phoenix Steps with every designated Camera destroyed.
var route := preload("res://route.gd").new()
var tape := preload("res://departure.gd").new()
var trace := HashingContext.new()
var destroyed := {}
var awards := 0
var endings := 0


func observe() -> bool:
	trace.update(JSON.stringify(route.events).to_utf8_buffer())
	for event in route.events:
		match event.eventType:
			"nodeDestroyed":
				if event.payload.kind == "camera":
					if event.primaryId in destroyed:
						return false
					destroyed[event.primaryId] = true
			"networkBlackout":
				awards += 1
				if route.complete() or route.state.extraction.active or route.state.nodes.activeCameras != 0:
					return false
			"studyEnded":
				endings += 1
				if event.payload.result != "extracted":
					return false
	var nodes: Dictionary = route.state.nodes
	var all_down := destroyed.size() == 14
	return nodes.destroyedCameras == destroyed.size() and nodes.blackout == all_down and awards == int(all_down)


func command(x: int, z: int, dodge := false, hit := false) -> bool:
	return route.move({"moveX":x*127,"moveZ":z*127,"dodge":dodge,
		"interact":hit,"targetCycle":hit,"choiceId":null}) and observe()


# Waypoints in metres. Stay within one walking tick and allow room for a full dodge.
func walk(x: int, z: int) -> bool:
	for tick in 4000:
		var p: Dictionary = route.state.player
		var dx: int = x*256-p.x
		var dz: int = z*256-p.z
		if absi(dx) <= 18 and absi(dz) <= 18:
			return true
		if absi(dx) <= 18:
			dx = 0
		else:
			dz = 0
		if not command(signi(dx),signi(dz),p.cooldownTicks <= 1 and maxi(absi(dx),absi(dz)) > 1100):
			return false
	return false


func destroy() -> bool:
	var id: String = route.state.nodes.targetId
	if not id:
		return false
	for tick in 180:
		if not command(0,0,false,true):
			return false
		if id in destroyed:
			return true
	return false


# Cross each district’s north lane from the west Camera to the east one.
func sweep(x: int, z: int) -> bool:
	return walk(x,z) and walk(x,z-14) and walk(x-16,z-14) and destroy() \
		and walk(x+16,z-14) and destroy() and walk(x,z-14) and walk(x,z)


func trial() -> bool:
	if not route.extraction("20261212","chorus","assist") or route.state.nodes.totalCameras != 14:
		return false
	while "moderate" not in route.state.gates:
		if route.clock() >= 12000 or not tape.advance(route,"phoenixSteps") or not observe():
			return false
	# Court, Grid, Civic, Service, Transit, Residential, then the restored road to Phoenix.
	for district in [Vector2i(128,0),Vector2i(64,0),Vector2i(0,0),Vector2i(0,64),
			Vector2i(-64,64),Vector2i(-64,0),Vector2i(192,0)]:
		if not sweep(district.x,district.y):
			return false
	# Strafe inside the pad. Cross east after the Warden locks onto the west edge.
	if awards != 1 or route.state.extraction.active != "phoenixSteps":
		return false
	for leg in [[46,-1],[86,1],[126,-1],[166,1],[206,-1],[220,1],[235,-1],[279,1],[300,0]]:
		for tick in range(route.state.extraction.hold,leg[0]):
			if not command(leg[1],0) or route.state.extraction.hold != tick+1:
				return false
	var status: Dictionary = route.state.extraction
	return awards == 1 and endings == 1 and route.state.terminal == "extracted" and route.state.pulse.hp > 0 \
		and status.active == "phoenixSteps" and status.hold == 300 and status.won


func _initialize():
	trace.start(HashingContext.HASH_SHA256)
	if not trial():
		print("FAIL Extraction blackout ",route.state.get("tick")," ",destroyed.size()," ",route.state.get("terminal")," ",route.state.get("player"))
		quit(1)
		return
	print("PASS Extraction blackout ",route.clock()," ",trace.finish().hex_encode()," ",route.kernel.digest())
	quit()
