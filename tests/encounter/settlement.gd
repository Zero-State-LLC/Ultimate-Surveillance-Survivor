extends SceneTree
const Encounter := preload("res://encounter.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")


func _initialize():
	var world := World.compile({"generatorVersion":Source.TUNING.generatorVersion,
		"arenaVersion":Source.TUNING.arenaVersion, "seed":"20261212", "mode":"standard",
		"sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT})
	for idle_until in [480, 481]:
		if not lockdown(world, idle_until):
			quit(1)
			return
	print("PASS settlement")
	quit(0)


func lockdown(world: Dictionary, idle_until: int) -> bool:
	var run := Encounter.new()
	var reply := run.reset(Encounter.identity_for(world), world.recipe)
	for tick in range(1, 550):
		var x := -127 if tick <= 60 else (127 if tick > idle_until and tick <= 536 else 0)
		var z := -127 if tick > 60 and tick <= 140 else 0
		reply = run.step({"tick":tick, "moveX":x, "moveZ":z, "dodge":false,
			"targetCycle":false, "interact":false, "choiceId":null})
		if not reply.ok:
			printerr("FAIL route at ", tick)
			return false
		if tick == 548 and reply.snapshot.pulse.sync != (idle_until == 480):
			printerr("FAIL expected held Sync only on earlier approach")
			return false
	var focus := false
	var granted := false
	for event in reply.events:
		if event.eventType == "damage" and event.payload.get("focus", false):
			focus = true
		if event.eventType == "syncGranted":
			granted = true
	if reply.snapshot.terminal != "lockdown" or focus != (idle_until == 481) or granted or reply.snapshot.pulse.sync:
		printerr("FAIL Focus on Lockdown ", reply.snapshot.terminal, " ", reply.events)
		return false
	print("Lockdown ", idle_until, " ", run.digest())
	return true
