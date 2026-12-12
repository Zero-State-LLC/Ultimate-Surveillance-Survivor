extends SceneTree
## U-09 A06 A08. Test Contact.step outputs and Director coordination.
const Contact := preload("res://contact.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const INSIDE := {"id":"124","x":-72*256,"z":-4*256,"surface":"21","y":0}
const OUTSIDE := {"id":"124","x":-71*256,"z":-4*256,"surface":"21","y":0}
var recipe: Dictionary
var failed := false


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func _initialize():
	recipe = World.compile({"seed":"0","mode":"standard","generatorVersion":Source.TUNING.generatorVersion,
		"arenaVersion":Source.TUNING.arenaVersion,"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT}).recipe
	for test in [jammer,dead_air,recovery,crossing,long_fade]:
		check(test.call() == true, "Incomplete " + test.get_method())
	print("U-09 branch sensing ", "FAIL" if failed else "PASS")
	quit(int(failed))


func has(result: Dictionary, kind: String) -> bool:
	return result.events.any(func(event): return event.eventType == kind)


func jammer():
	var sim := Contact.new()
	sim.reset(recipe)
	var build := {"branch":"signalJammer","specialization":"","perks":[]}
	for tick in range(1,101):
		var result := sim.step(tick,INSIDE,{},0,build)
		var expected := roundi(1.3*tick)
		check(result.snapshot.exposure == expected, "Cumulative 35% attenuation")
		check(result.snapshot.jammer.attenuated == 2*tick-expected,"actual savings")
		if tick <= 17:
			check(has(result,"countermeasureFeat") == (tick == 17), "Sync on twelfth effective point")
		else:
			build.syncEligible = false
	check(sim.snapshot().exposure == 130, "Exactly 70 points saved from 200")
	return true


func start(p: Dictionary) -> Dictionary:
	return {"eventType":"dodgeStarted","payload":{"x":p.x,"z":p.z,"surface":p.surface}}


func dead_air():
	var sim := Contact.new()
	sim.reset(recipe)
	var build := {"branch":"signalJammer","specialization":"deadAir","perks":[]}
	var fog := {"eventType":"fogPulse","payload":{"amount":20}}
	sim.step(1,OUTSIDE,{},0,build,[start(OUTSIDE)])
	var pair := sim.step(36,OUTSIDE,{},40,build,[fog,fog])
	check(pair.snapshot.exposure == 15 and has(pair,"countermeasureFeat"), "Cancel one pulse through T+35")
	check(sim.step(37,OUTSIDE,{},20,build,[fog]).snapshot.exposure == 30, "Second pulse only attenuated")
	sim.step(80,OUTSIDE,{},0,build,[start(OUTSIDE)])
	check(sim.step(116,OUTSIDE,{},20,build,[fog]).snapshot.exposure == 45, "No cancellation on T+36")
	sim.reset(recipe)
	sim.step(1,OUTSIDE,{},840)
	var capped := sim.step(2,OUTSIDE,{"71":"destroyed"},20,build,[fog])
	check(capped.snapshot.exposure == 1000 and capped.snapshot.jammer.attenuated == 0,
		"Final cap after Tamper Spike excludes nominal reduction")
	sim.reset(recipe)
	build.syncEligible = false
	var locked := sim.step(1,OUTSIDE,{},20,build,[start(OUTSIDE),fog])
	check(locked.snapshot.jammer.attenuated == 20 and locked.snapshot.jammer.progress == 0
		and not has(locked,"countermeasureFeat"), "Locked Sync can't bank progress")
	return true


func recovery():
	for row in [["signalJammer","shortMemory",[],30,4],["signalJammer","shortMemory",["fieldDiscipline"],18,4],
			["ghostStep","",["fieldDiscipline"],48,3]]:
		var sim := Contact.new()
		sim.reset(recipe)
		var build := {"branch":row[0],"specialization":row[1],"perks":row[2]}
		var initial: int = sim.step(1,OUTSIDE,{},20,build).snapshot.exposure
		for tick in range(2,row[3]+2):
			sim.step(tick,OUTSIDE,{},0,build)
		check(sim.snapshot().exposure == initial, "Full clear delay")
		check(sim.step(row[3]+2,OUTSIDE,{},0,build).snapshot.exposure == initial-row[4],
			"Recovery after %d clear ticks" % row[3])
	return true


func crossing():
	var build := {"branch":"ghostStep","specialization":"slipstream","perks":[]}
	var finish := {"eventType":"dodgeEnded","payload":{"netSquared":65536}}
	var hit := {"eventType":"damage","secondaryId":"124","payload":{"amount":8}}
	var dodge := {"eventType":"evaded","payload":{"projectile":true}}
	for scenario in ["exit","locked","wounded","suppressed","destroyed","stay","empty","evade","hurt","area"]:
		var sim := Contact.new()
		sim.reset(recipe,true)
		build.syncEligible = scenario != "locked"
		var inside: bool = scenario in ["exit","locked","wounded","suppressed","destroyed","stay"]
		var origin := INSIDE if inside else OUTSIDE
		var first := sim.step(1,origin,{},0,build,[start(origin)])
		var camera: Dictionary = first.snapshot.cameras[0]
		check(camera.get("rawContact") == inside and not camera.contact and camera.confidence == 0
			and first.snapshot.exposure == 0, "Ghost samples live fields while concealed")
		if scenario in ["evade","hurt","area"]:
			dodge.payload.projectile = scenario != "area"
			sim.step(5,OUTSIDE,{},0,build,[dodge])
		if scenario in ["wounded","hurt"]:
			sim.step(14,OUTSIDE,{},0,build,[hit])
		var disabled := {"71":scenario} if scenario in ["suppressed","destroyed"] else {}
		var result := sim.step(18,INSIDE if scenario == "stay" else OUTSIDE,disabled,0,build,[finish])
		check(has(result,"slipstream") == (scenario in ["exit","locked"]), "Slipstream " + scenario)
		check(has(result,"countermeasureFeat") == (scenario in ["exit","evade"]), "Ghost Sync " + scenario)
		if scenario == "stay":
			check(not sim.step(30,INSIDE,{},0,build).snapshot.cameras[0].contact
				and sim.step(31,INSIDE,{},0,build).snapshot.cameras[0].contact, "30 concealed ticks")
	return true


func long_fade():
	var sim := Contact.new()
	sim.reset(recipe)
	var build := {"branch":"ghostStep","specialization":"longFade","perks":[]}
	var origin: Dictionary = recipe.slots[0]
	var p := origin.duplicate()
	p.id = "124"
	p.x += 128
	var first := sim.step(1,p,{},0,build,[start(origin)])
	var decoy: Dictionary = first.snapshot.ghost.decoy
	check(decoy.get("x") == origin.x and decoy.get("z") == origin.z
		and decoy.get("surface") == origin.surface and decoy.get("expiresTick") == 61,
		"Long Fade places the decoy at the pre-motion pose")
	check(not sim.step(48,INSIDE,{},0,build).snapshot.cameras[0].contact
		and sim.step(49,INSIDE,{},0,build).snapshot.cameras[0].contact, "48 concealed ticks")
	check(sim.step(60,p,{},0,build).snapshot.ghost.decoy.size() > 0
		and sim.step(61,p,{},0,build).snapshot.ghost.decoy.is_empty(), "60 decoy ticks")
	var director := preload("res://director.gd").new()
	var squad := {"nextId":125}
	director.reset(recipe,"normal",squad)
	var scout: Dictionary = squad.enemies[0]
	director.coordinate(5,p,first.snapshot,squad)
	check(scout.mode == "investigation" and not scout.aware and scout.goalX == origin.x,
		"Decoy interrupts pursuit on the scout's intention tick")
	director.coordinate(11,p,first.snapshot,squad)
	check(scout.mode == "pursuit" and scout.aware and scout.goalX == p.x,
		"Same decoy never draws the scout twice")
	squad = {"nextId":125}
	director.reset(recipe,"normal",squad)
	director.coordinate(65,p,first.snapshot,squad)
	check(squad.enemies[0].aware and squad.enemies[0].goalX == p.x,"Expired prior snapshot cannot distract")
	return true
