extends SceneTree
## U-08 A05/A06. Exercise kernel launch, contact and settlement at the
## composition boundary. No profile persistence or rendered cue assertions.
const Arsenal := preload("res://arsenal.gd")
var errors := 0


func check(actual, expected):
	if actual != expected:
		errors += 1
		push_error("Expected %s, got %s" % [expected, actual])


func _initialize():
	check(Arsenal.available("arcLoom", false, false), false)
	check(Arsenal.available("arcLoom", false, true), true)
	check(Arsenal.available("arcLoom", true, false), true)
	check(Arsenal.available("unknown", true, true), false)
	pulse()
	chorus()
	loom()
	afterimage()
	statuses()
	moving_target()
	interception()
	print("U-08 vector failures ", errors)
	quit(mini(1, errors))


const PLAYER := {"id":"124", "x":0, "y":0, "z":0, "surface":"1"}
var combat := Arsenal.new()


func setup(loadout: String, enemies: Array, solids := []):
	combat.reset({"slots":[PLAYER], "solids":solids})
	check(combat.configure(loadout), true)
	check(combat.snapshot().enemies, [])
	combat.live().enemies.assign(enemies)


func enemy(id: String, x: int, z := 0, aware := true) -> Dictionary:
	return {"id":id, "kind":"victorianVendor", "x":x, "z":z, "surface":"1",
		"hp":100, "aware":aware, "markedUntil":0, "disruptedUntil":0}


func advance(last: int) -> Array:
	var hits := []
	for tick in range(combat.snapshot().tick + 1, last + 1):
		var result := combat.step(tick, PLAYER, {"targetCycle":false})
		for event in result.events:
			if event.eventType == "damage":
				hits.append([tick, event.secondaryId, event.payload.amount])
	return hits


func pulse():
	setup("civicPulse", [enemy("200", 128)])
	check(advance(73), [[1,"200",10],[25,"200",10],[49,"200",15],[73,"200",15]])
	check(combat.snapshot().sync, false)
	check(combat.snapshot().forecasts, [])


func chorus():
	setup("chorus", [enemy("200",128)])
	check(advance(1), [[1,"200",12]])
	setup("chorus", [enemy("311",256), enemy("200",128), enemy("30",128,128), enemy("99",140,0,false)])
	check(advance(1), [[1,"200",8],[1,"30",4]])
	combat.settle(true,false,[])
	check(advance(25), [[25,"200",8],[25,"30",4],[25,"311",4]])
	check(combat.snapshot().sync, false)
	setup("chorus", [enemy("200",2817)])
	check(advance(30), [])


func loom():
	setup("arcLoom", [enemy("200",128), enemy("201",256), enemy("202",896), enemy("203",897)])
	check(advance(1), [[1,"200",7],[1,"201",3],[1,"202",3]])
	check(combat.snapshot().sync, true)
	check(combat.snapshot().enemies[0].disruptedUntil, 61)
	check(advance(25), [[25,"200",11],[25,"201",3],[25,"202",3]])
	check(combat.snapshot().enemies[0].disruptedUntil, 85)
	check(combat.snapshot().enemies[1].markedUntil, 205)
	check(advance(49), [[49,"200",7],[49,"201",6],[49,"202",6]])
	check(combat.snapshot().enemies[1].markedUntil, 0)
	check(advance(73), [[73,"200",7],[73,"201",3],[73,"202",3]])
	check(combat.snapshot().sync, false)
	setup("arcLoom", [enemy("200",128), enemy("201",256)],
		[{"surface":"1", "x0":190, "x1":195, "z0":-8, "z1":8}])
	check(advance(1), [[1,"200",7]])


func sample_tick(camera: Dictionary, events := [], node_shot := false):
	var outcome := combat.resolve(combat.snapshot().tick+1, PLAYER, {"targetCycle":false}, events, true)
	if node_shot:
		combat.commit_node_shot()
	combat.sense(PLAYER, {"cameras":[camera]}, events)
	combat.settle(outcome.focusGrant, false, events)


func afterimage():
	setup("afterimage", [enemy("200",128)])
	var camera := {"id":"33", "contact":true, "status":"active"}
	for i in 12:
		sample_tick(camera)
	camera.contact = false
	sample_tick(camera)
	check(combat.snapshot().primeUntil, 103)
	check(combat.snapshot().sync, true)
	sample_tick(camera, [], true)
	check(advance(66), [[40,"200",18],[66,"200",10]])
	check(combat.snapshot().primeUntil, 0)
	setup("afterimage", [enemy("200",128)])
	camera.contact = true
	for i in 12:
		sample_tick(camera)
	camera.contact = false
	camera.status = "destroyed"
	sample_tick(camera)
	check(combat.snapshot().primeUntil, 0)
	sample_tick(camera,[{"eventType":"dodgeEnded","payload":{"netSquared":589823}}])
	check(combat.snapshot().primeUntil, 0)
	sample_tick(camera,[{"eventType":"dodgeEnded","payload":{"netSquared":589824}}])
	check(advance(16), [[16,"200",14]])


func statuses():
	var guarded := enemy("200",128)
	guarded.guardedUntil = 61
	guarded.markedUntil = 61
	setup("civicPulse",[guarded])
	check(advance(1), [])
	check(combat.snapshot().enemies[0].guardedUntil, 0)
	check(advance(25), [[25,"200",13]])
	check(combat.snapshot().enemies[0].markedUntil, 0)
	setup("arcLoom",[enemy("200",128)])
	sample_tick({}, [{"eventType":"nodeSuppressed", "payload":{"kind":"relay"}}])
	check(combat.snapshot().sync, true)
	combat.settle(false,true,[])
	check(combat.snapshot().sync, false)
	setup("afterimage",[enemy("200",128)])
	var off := {"id":"33", "status":"active", "contact":false}
	sample_tick(off,[{"eventType":"dodgeStarted"},{"eventType":"evaded","payload":{"projectile":true}}])
	sample_tick(off,[{"eventType":"dodgeEnded","payload":{"netSquared":589824}}])
	check(combat.snapshot().sync, true)


func moving_target():
	setup("arcLoom",[enemy("200",2048)])
	check(advance(1), [])
	combat.live().enemies[0].x = 2090
	check(advance(20), [])
	setup("arcLoom",[enemy("200",2048)])
	check(advance(14), [[14,"200",7]])
	setup("civicPulse",[enemy("200",2048)])
	check(advance(1), [])
	combat.live().enemies[0].surface = "2"
	check(advance(20), [])


func interception():
	for roster in [[enemy("201",384),enemy("200",128)],[enemy("201",128),enemy("200",128)]]:
		setup("civicPulse",roster)
		var result := combat.step(1, PLAYER, {"targetCycle":true})
		check(result.snapshot.lockId,"201")
		var hit: Array = result.events.filter(func(e): return e.eventType == "damage")
		check(hit.map(func(e): return e.secondaryId),["200"])
