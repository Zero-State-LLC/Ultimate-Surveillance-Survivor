extends SceneTree

const Contact := preload("res://contact.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
var failures := 0


func check(ok: bool, label: String):
	if ok:
		print("PASS ", label)
	else:
		print("FAIL ", label)
		failures += 1


func pose(x: int, z: int) -> Dictionary:
	return {"x":(-64 + x)*256, "z":z*256, "surface":"21", "y":0, "id":"124"}


func _initialize():
	var world := World.compile({"seed":"0", "mode":"standard", "generatorVersion":"uss-worldgen-001",
		"arenaVersion":"uss-civic-seam-001", "sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT})
	var sim := Contact.new()
	sim.reset(world.recipe)
	var first := sim.step(1, pose(-8, -4), {})
	check(first.snapshot.cameras.size() == 14 and first.snapshot.cameras[0].contact
		and first.snapshot.cameras[0].confidence == 12 and first.snapshot.exposure == 2
		and first.events.size() == 1 and first.events[0].primaryId == "71", "A03 enter one field")

	first.snapshot.cameras[0].field.clear()
	check(not sim.snapshot().cameras[0].field.is_empty(), "A12 detached fields")
	var side := sim.step(2, pose(-17,-14), {})
	check(side.snapshot.cameras[0].contact and side.events.is_empty(), "A03 mount front")
	var cover := sim.step(3, pose(-22,-14), {})
	check(not cover.snapshot.cameras[0].contact and cover.snapshot.cameras[0].confidence == 18
		and cover.events.size() == 1 and not cover.events[0].payload.contact, "A03 A05 mount breaks contact")
	check(sim.step(4, pose(-22,-9), {}).snapshot.cameras[0].contact, "A03 emerge from cover")
	check(not sim.step(5, pose(-7,-4), {}).snapshot.cameras[0].contact, "A03 outside range")
	check(sim.step(6, pose(8,-3), {}).snapshot.cameras[1].contact, "A03 inclusive mirrored edge")

	sim.reset(world.recipe)
	var inside := pose(-10,-5)
	var outside := pose(-8,0)
	var crossings := []
	for tick in range(1, 351):
		var result := sim.step(tick, inside, {})
		for e in result.events:
			if e.eventType == "detectionChanged":
				crossings.append([e.tick, e.payload.to, e.payload.exposure])
	check(crossings == [[100,"observed",200],[200,"tracked",400],[350,"hunted",700]], "A03 upward thresholds")
	for tick in range(351, 411):
		sim.step(tick, outside, {})
	check(sim.snapshot().exposure == 700 and sim.snapshot().cameras[0].confidence == 640, "A03 60 clear ticks")
	var reversal := sim.step(411, outside, {})
	check(reversal.snapshot.exposure == 697 and reversal.events.size() == 1
		and reversal.events[0].payload.to == "tracked", "A03 recovery tick 61")
	for tick in range(412, 601):
		sim.step(tick, inside, {})
	for tick in range(601, 1001):
		sim.step(tick, outside, {})
	check(sim.snapshot().exposure == 0 and sim.snapshot().get("detection") == "lockdown", "A03 latch survives recovery")

	sim.reset(world.recipe)
	sim.step(1, inside, {})
	var off: Dictionary = sim.step(2, inside, {"71":"suppressed"}).snapshot
	check(off.exposure == 2 and off.recoveryFloor == 0 and off.cameras[0].confidence == 6
		and off.cameras[0].field.is_empty(), "A07 suppression discards provisional gain")
	check(sim.step(3, inside, {}).snapshot.cameras[0].confidence == 18, "A07 resumed")
	var destroyed := {"71":"destroyed","72":"destroyed","74":"destroyed","75":"destroyed","77":"destroyed"}
	var hit := sim.step(4, inside, destroyed)
	check(hit.snapshot.exposure == 754 and hit.snapshot.recoveryFloor == 250
		and hit.snapshot.detection == "hunted" and hit.events.size() == 7, "A07 five spikes, one transition")
	check(sim.step(5, inside, destroyed).snapshot.exposure == 754, "A07 no second spike")
	for tick in range(6, 241):
		sim.step(tick, inside, {})
	check(sim.snapshot().exposure == 250 and sim.snapshot().cameras[0].field.is_empty(), "A07 permanent floor")
	check(hit.snapshot.cameras[0].confidence == 0 and sim.snapshot().cameras[0].confidence == 0, "A07 retire Confidence on destruction")
	var all := {}
	for camera in sim.snapshot().cameras:
		all[camera.id] = "destroyed"
	var capped: Dictionary = sim.step(241, outside, all).snapshot
	check(capped.exposure == 1000 and capped.recoveryFloor == 500, "A07 destruction caps")
	var previous := ""
	for trial in 3:
		var digest := replay(world.recipe, trial)
		print("Replay ", trial, " ", digest)
		if trial:
			check(digest == previous, "A12 stable states and ordered events")
		previous = digest
	print("Contact failures ", failures)
	quit(1 if failures else 0)


func replay(recipe: Dictionary, trial: int) -> String:
	var sim := Contact.new()
	sim.reset(recipe)
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	var transitions := []
	for tick in range(1, 701):
		var player := pose(-8,-4) if tick <= 500 else pose(-8,0)
		var result := sim.step(tick, player, {})
		for event in result.events:
			if event.eventType == "detectionChanged":
				transitions.append([event.tick, event.payload.to])
		if tick % (trial + 1) == 0:
			sim.snapshot().cameras.clear()
		hash_context.update(JSON.stringify(result).to_utf8_buffer())
	check(transitions == [[100,"observed"],[200,"tracked"],[350,"hunted"],[450,"lockdown"]],
		"A03 exact thresholds and one final transition")
	return hash_context.finish().hex_encode()
