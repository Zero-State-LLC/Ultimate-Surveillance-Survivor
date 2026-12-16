extends SceneTree
## U-09 A05/A06. Kernel launch, impact and settlement vectors at the Arsenal
## composition seam. Encounter owns build admission and contextual interaction.
const Arsenal := preload("res://arsenal.gd")
const PLAYER := {"id":"124", "x":0, "y":0, "z":0, "surface":"1"}
var combat := Arsenal.new()
var errors := 0


func check(actual, expected):
	if actual != expected:
		errors += 1
		push_error("Expected %s, got %s" % [expected, actual])


func _initialize():
	continuation()
	group_hits()
	node_hits()
	priority()
	cadence()
	raw_contact()
	print("U-09 Ricochet vector failures ", errors)
	quit(mini(1, errors))


func enemy(id: String, x: int, hp := 100) -> Dictionary:
	return {"id":id, "kind":"victorianVendor", "x":x, "z":0, "surface":"1",
		"hp":hp, "aware":true, "markedUntil":0, "disruptedUntil":0}


func setup(loadout: String, enemies: Array, specialization := "", solids := [], perks := []):
	combat.reset({"slots":[PLAYER], "solids":solids})
	check(combat.configure(loadout), true)
	combat.live().enemies.assign(enemies)
	combat.apply_build({"branch":"ricochetPulse", "specialization":specialization, "perks":perks})


func hits(events: Array) -> Array:
	var results := []
	for event in events:
		if event.eventType == "damage":
			results.append([event.secondaryId, event.payload.amount, event.payload.id])
	return results


func shoot() -> Array:
	return hits(combat.step(combat.snapshot().ready, PLAYER, {"targetCycle":false}).events)


func continuation():
	setup("civicPulse",[enemy("200",128,10),enemy("311",1408),enemy("30",1408,5),enemy("201",1500)])
	check(shoot(), [["200",10,"127"],["30",5,"127"]])
	setup("civicPulse",[enemy("200",128,10),enemy("201",1409)])
	check(shoot(), [["200",10,"127"]])
	setup("civicPulse",[enemy("200",128,10),enemy("201",2176)],"longWire")
	check(shoot(), [["200",10,"127"],["201",5,"127"]])
	setup("civicPulse",[enemy("200",128,10),enemy("201",2177)],"longWire")
	check(shoot(), [["200",10,"127"]])
	setup("civicPulse",[enemy("200",128,10),enemy("201",256)],"longWire",
		[{"surface":"1","x0":190,"x1":194,"z0":-8,"z1":8}])
	check(shoot(), [["200",10,"127"]])
	setup("afterimage",[enemy("200",128),enemy("201",256)])
	check(shoot(), [["200",10,"127"]])
	setup("afterimage",[enemy("200",128),enemy("201",256)],"closedCircuit")
	check(shoot(), [["200",10,"127"],["201",5,"127"]])


func group_hits():
	var group := [enemy("200",128), enemy("201",256), enemy("202",384), enemy("203",512), enemy("204",640)]
	setup("chorus",group.duplicate(true),"closedCircuit")
	check(shoot(), [["200",8,"127"],["201",5,"127"],["202",4,"127"]])
	check(combat.snapshot().sync,true)
	check(shoot(), [["200",8,"128"],["201",5,"128"],["202",4,"128"],["203",4,"128"]])
	check(combat.snapshot().sync,false)
	setup("chorus",[enemy("200",128),enemy("201",256)],"closedCircuit")
	check(shoot(), [["200",12,"127"],["201",5,"127"]])
	check(combat.snapshot().sync,false)
	group[0].hp = 8
	group[1].guardedUntil = 61
	setup("chorus",group.duplicate(true))
	check(shoot(), [["200",8,"127"],["202",4,"127"]])
	check(combat.snapshot().sync,false)
	group[0].hp = 7
	group[1].guardedUntil = 0
	setup("arcLoom",group)
	check(shoot(), [["200",7,"127"],["201",5,"127"],["202",3,"127"],["203",3,"127"]])
	check(combat.snapshot().sync,true)


func node_hits():
	for kind in ["camera","relay"]:
		setup("chorus",[enemy("200",128,5),enemy("201",256)])
		var node := {"id":"50","kind":kind,"x":128,"z":128,"surface":"1"}
		var events := []
		combat.resolve(1,PLAYER,{"targetCycle":false},events,true)
		combat.commit_node_shot()
		combat.node_hook(node,events)
		combat.settle(false,false,events)
		check(hits(events), [["200",5,"127"]] if kind == "camera" else [])
		if kind == "camera":
			var hit: Dictionary = events[0].payload
			check(hit.kind,"ricochetPulse")
			check(hit.secondary,true)
			check(hit.get("originId"),"50")
			check(hit.get("originX"),128)
			check(hit.get("originZ"),128)
		check(combat.snapshot().sync,true)
		check(events.back().payload.kind,"ricochetPulse")


func priority():
	setup("arcLoom",[])
	combat.apply_build({"branch":"signalJammer","specialization":"","perks":[]})
	var events := [{"eventType":"nodeSuppressed","payload":{"kind":"relay"}}]
	combat.resolve(1,PLAYER,{"targetCycle":false},events,true)
	combat.sense(PLAYER,{"cameras":[]},events)
	combat.counter_feat("signalJammer")
	combat.settle(false,false,events)
	check(events.back().payload.kind,"signalJammer")
	check(events.size(),2)
	combat.counter_feat("signalJammer")
	combat.settle(false,true,events)
	check(combat.snapshot().sync,false)
	check(events.size(),2)


func cadence():
	for loadout in ["civicPulse","afterimage","arcLoom","chorus"]:
		setup(loadout,[enemy("200",128)],"",[],["kineticCadence"])
		shoot()
		var deadline := 24 if loadout == "afterimage" else 22
		check(combat.snapshot().ready,deadline)
		combat.resolve(deadline,PLAYER,{"targetCycle":false},[],true)
		combat.commit_node_shot()
		check(combat.snapshot().ready,2*deadline-1)


func raw_contact():
	setup("afterimage",[])
	combat.apply_build({"branch":"ghostStep","specialization":"","perks":[]})
	var camera := {"id":"33","contact":true,"rawContact":true,"status":"active"}
	for tick in range(1,15):
		var events := []
		camera.contact = tick <= 12
		camera.rawContact = tick <= 13
		combat.resolve(tick,PLAYER,{"targetCycle":false},events,true)
		combat.sense(PLAYER,{"cameras":[camera]},events)
		combat.settle(false,false,events)
		check(combat.snapshot().sync,tick == 14)
	check(combat.snapshot().primeUntil,104)
