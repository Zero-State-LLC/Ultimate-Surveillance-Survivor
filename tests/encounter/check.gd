extends SceneTree
## Exercise the same composition root as the player. No authority test hooks.
const Encounter := preload("res://encounter.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")

func _initialize():
	var world := World.compile({"generatorVersion":Source.TUNING.generatorVersion,
		"arenaVersion":Source.TUNING.arenaVersion, "seed":"20261212", "mode":"standard",
		"sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT})
	var previous := ""
	for trial in 3:
		var digest := replay(world)
		if digest == "" or (trial > 0 and previous != digest):
			print("FAIL replay")
			quit(1)
			return
		print("Trace ", trial, " ", digest)
		previous = digest
	print("PASS encounter return")
	quit(0)


func record(hash_context: HashingContext, reply: Dictionary) -> bool:
	var phase := 0
	for i in reply.events.size():
		var event: Dictionary = reply.events[i]
		if event.ordinal != i or event.phase < phase or event.tick != reply.snapshot.tick:
			return false
		phase = event.phase
	hash_context.update(JSON.stringify(reply).to_utf8_buffer())
	return true


func replay(world: Dictionary) -> String:
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	var run := Encounter.new()
	var id := Encounter.identity_for(world)
	var reply := run.reset(id, world.recipe)
	if not reply.ok or reply.snapshot.contact.exposure != 0 or reply.snapshot.terminal != "":
		print("FAIL initial state")
		return ""
	var original := run.digest()
	reply.snapshot.player.x = 0
	reply.snapshot.contact.cameras.clear()
	id.loadout = "chorus"
	if run.reset(id, world.recipe).ok or run.step({}).ok or run.digest() != original:
		print("FAIL admission or snapshot alias")
		return ""
	for tick in range(1, 87):
		reply = run.step({"tick":tick, "moveX":0, "moveZ":-127 if tick <= 56 else 0,
			"dodge":false, "targetCycle":false, "interact":false, "choiceId":null})
		if not reply.ok or not record(hash_context, reply) or not reply.snapshot.has("traceTicks"):
			print("FAIL missing trace at ", tick)
			return ""
	if reply.snapshot.traceTicks != 30 or reply.snapshot.contact.exposure == 0:
		print("FAIL trace at four metres ", reply.snapshot.traceTicks)
		return ""
	for tick in range(87, 401):
		reply = run.step({"tick":tick, "moveX":0, "moveZ":127 if tick <= 142 else 0,
			"dodge":false, "targetCycle":false, "interact":false, "choiceId":null})
		if not reply.ok or not record(hash_context, reply):
			return ""
		if reply.snapshot.terminal != "":
			break
	if reply.snapshot.terminal != "clear" or reply.snapshot.tick != 215:
		print("FAIL return ",reply.snapshot.pulse.enemies)
		return ""
	var final := run.digest()
	if run.step({}).get("error") != "Terminal" or run.digest() != final:
		print("FAIL terminal lock")
		return ""
	return hash_context.finish().hex_encode()
