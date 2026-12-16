extends SceneTree
## #23 A09/A10/A12. Seed a cleared Court. Run each hold via accepted movement and combat ticks.
const Route := preload("res://route.gd")

func trial(blackout: bool, lethal: bool) -> bool:
	var r := Route.new()
	if not r.has_method("extraction") or not r.call("extraction","20261212","civicPulse","normal"):
		return false
	if r.state.extraction.routes or r.state.study!="civic-extraction-001":
		return false
	var k := r.kernel
	k._contracts._state.core = "done"
	k._state.contracts = k._contracts.snapshot()
	for gate in ["daemon","moderate"]:
		k._movement.unlock(gate)
	k._state.gates = k._movement.snapshot().gates
	k._boss = k._court
	k._court.status = "defeated"
	k._arsenal.tribunal = k._boss
	k._director._state.erase("bossSlot")
	# Model unused tokens earned on the way to the Court.
	k._director._state.districts["6"].tokens = 12
	var live: Dictionary = k._arsenal.live()
	live.enemies.clear()
	var p: Dictionary = k._movement._state.player
	var slot: Dictionary = k._court.court
	for key in ["x","y","z","surface"]:
		p[key] = slot[key]
	if blackout:
		var nodes: Dictionary = k._nodes._state
		for node in nodes.nodes:
			if node.kind=="camera":
				node.status = "destroyed"
				node.integrity = 0
		nodes.activeCameras = 0
		nodes.destroyedCameras = nodes.totalCameras
		nodes.blackout = true
	var warnings := {}
	var arrivals := 0
	var endings := []
	var command := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
	for tick in range(1,301):
		if tick == 276 and lethal:
			# A real Informant's warned swing lands on the final hold tick.
			live.enemies.clear()
			live.forecasts.clear()
			live.hp = 1
			live.ready = 400
			var at := p.duplicate()
			at.x -= 400
			k._director._post(live,at,"autonomousInformant",tick)
			k._director._accept(live.enemies.back(),p,tick,tick)
		command["tick"] = tick
		command.targetCycle = tick == 1
		var result := k.step(command)
		if not result.ok:
			print("Rejected ",tick," ",result.error)
			return false
		var s: Dictionary = result.snapshot
		if s.nodes.blackout!=blackout or s.extraction.routes.size()!=1:
			return false
		for event in result.events:
			match event.eventType:
				"arrivalWarning":
					warnings[event.primaryId] = event.payload.dueTick
				"reinforcement":
					if warnings.get(event.primaryId)!=tick or k._director._distance(event.payload,p)<64*256*256:
						return false
					arrivals += 1
				"studyEnded":
					endings.append(event.payload.result)
		if tick<300 and (s.terminal or s.extraction.hold!=tick):
			print("Early ",tick," ",s.terminal," ",s.extraction)
			return false
		if tick==300:
			var expected := "death" if lethal else "extracted"
			print("Hold ",blackout," ",lethal," ",arrivals," ",endings," ",s.extraction.hold)
			if s.terminal!=expected or endings!=[expected] or s.extraction.won==lethal or arrivals<1:
				return false
			var digest := k.digest()
			if k.step(command).get("error")!="Terminal" or digest!=k.digest():
				return false
	return true

func _initialize():
	var ok := trial(false,false) and trial(true,false) and trial(false,true)
	print("PASS settlement exits" if ok else "FAIL settlement exits")
	quit(0 if ok else 1)
