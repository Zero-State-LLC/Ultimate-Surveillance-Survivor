extends SceneTree

const Contact := preload("res://contact.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const INSIDE := {"x":-18944, "z":-1280, "surface":"21", "y":0, "id":"124"}
const OUTSIDE := {"x":-16384, "z":0, "surface":"21", "y":0, "id":"124"}
var failures := 0
var sim := Contact.new()


func check(ok: bool, label: String):
	if not ok:
		print("FAIL ", label)
		failures += 1


func _initialize():
	var world := World.compile({"seed":"0", "mode":"standard", "generatorVersion":"uss-worldgen-001",
		"arenaVersion":"uss-civic-seam-001", "sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT})
	sim.reset(world.recipe, true)
	for tick in range(1, 34):
		sim.step(tick, INSIDE, {})
	check(sim.snapshot().alerts.pending.is_empty(), "A03 below 400")
	var first := sim.step(34, INSIDE, {})
	check(first.snapshot.alerts.pending == [{"from":"71","to":"73","source":"71","sequence":1,
		"threshold":400,"confidence":408,"sector":"11","x":-18944,"y":0,"z":-1280,
		"emittedTick":34,"expiresTick":214,"dueTick":46,"hop":1}]
		and first.events.size() == 1 and first.events[0].eventType == "alertEmitted", "A03 crossing")
	first.snapshot.alerts.pending.clear()
	var arrivals := []
	for tick in range(35, 215):
		var result := sim.step(tick, OUTSIDE, {})
		for packet in result.snapshot.alerts.delivered:
			arrivals.append([tick, packet.to, result.snapshot.exposure, result.snapshot.clearTicks])
			check(packet.x == INSIDE.x and packet.z == INSIDE.z, "A08 observed position")
		if tick == 142:
			check(result.snapshot.exposure == 116, "A07 delay after last delivery")
		if tick == 143:
			check(result.snapshot.exposure == 113, "A07 clear tick 61")
		if tick == 213:
			check(not result.snapshot.alerts.seen.is_empty(), "A03 retain through TTL-1")
	check(arrivals == [[46,"73",80,0],[58,"76",92,0],[70,"79",104,0],[82,"82",116,0]],
		"A03 directed four-hop route")
	check(sim.snapshot().alerts.seen.is_empty(), "A03 expire on TTL boundary")
	for cut in [[40,"73","suppressed"], [46,"73","destroyed"], [40,"71","suppressed"],
			[34,"73","suppressed"], [34,"73","destroyed"]]:
		sim.reset(world.recipe, true)
		var drops := []
		for tick in range(1, 96):
			var disabled := {}
			if tick == cut[0]:
				disabled[cut[1]] = cut[2]
			var result := sim.step(tick, INSIDE if tick <= 34 or cut[2] == "destroyed" else OUTSIDE, disabled)
			for event in result.events:
				if event.eventType == "alertDropped":
					drops.append(tick)
			check(result.snapshot.alerts.delivered.is_empty(), "A07 interrupted link")
		check(drops.has(cut[0]), "A07 cut on commit")
		check(sim.snapshot().recoveryFloor == 0 and sim.snapshot().exposure == (190 if cut[2] == "destroyed" else 65),
			"A07 Relay has no tamper or floor")
	# Synthetic topology exercises paths absent from the admitted linear chain.
	var branch: Dictionary = world.recipe.duplicate(true)
	branch.edges = []
	for target in ["85","82","79","76","73","73"]:
		branch.edges.append({"from":"71","to":target})
		branch.edges.append({"from":target,"to":"88"})
	branch.edges.append({"from":"88","to":"73"})
	sim.reset(branch, true)
	var recipients := []
	for tick in range(1, 86):
		var result := sim.step(tick, INSIDE if tick <= 46 else OUTSIDE, {})
		for packet in result.snapshot.alerts.delivered:
			if packet.sequence == 1:
				recipients.append(packet.to)
		if tick == 46:
			check(result.snapshot.exposure == 114, "A03 direct and four deliveries capped together")
	check(recipients == ["73","76","79","82","88"], "A03 fanout, diamond, cycle and dedup")
	var previous := ""
	for trial in 3:
		sim.reset(world.recipe, true)
		var hash_context := HashingContext.new()
		hash_context.start(HashingContext.HASH_SHA256)
		var emissions := []
		for tick in range(1, 301):
			var changes := {"76":"suppressed"} if tick == 50 else {}
			var result := sim.step(tick, INSIDE if tick <= 90 else OUTSIDE, changes)
			if tick == 50:
				check(result.snapshot.alerts.get("blocked", {}) == {"76":true}, "A12 committed Relay outage")
			if tick % (trial + 1) == 0:
				sim.snapshot().alerts.seen.clear()
			for event in result.events:
				if event.eventType == "alertEmitted":
					emissions.append([tick, event.payload.sequence, event.payload.threshold])
			hash_context.update(JSON.stringify(result).to_utf8_buffer())
		check(emissions == [[34,1,400],[59,2,700],[75,3,900]], "A03 upward only")
		var digest := hash_context.finish().hex_encode()
		print("Alerts ", trial, " ", digest)
		check(trial == 0 or digest == previous, "A12 replay")
		previous = digest
	if failures == 0:
		print("PASS alerts")
	quit(1 if failures else 0)
