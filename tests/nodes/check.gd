extends SceneTree

const Nodes := preload("res://nodes.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const SHOT := {"interact":true, "targetCycle":true}
const HOLD := {"interact":true, "targetCycle":false}
const IDLE := {"interact":false, "targetCycle":false}
var failures := 0


func check(ok: bool, label: String):
	if not ok:
		failures += 1
		print("FAIL ", label)


func pose(socket: Dictionary, dx := 0) -> Dictionary:
	return {"id":"124", "surface":socket.surface, "x":socket.x+dx, "y":socket.y, "z":socket.z}


func suppression(recipe: Dictionary):
	var sim := Nodes.new()
	sim.reset(recipe, true)
	var edge := pose(recipe.sockets[0], 512)
	for tick in range(1, 60):
		var row := sim.step(tick, edge, HOLD, false)
		check(row.disabled.is_empty() and row.snapshot.holdTicks == tick, "A07 continuous hold")
	var start := sim.step(60, edge, HOLD, false)
	check(start.disabled == {"71":"suppressed"} and start.snapshot.activeCameras == 13
		and start.snapshot.nodes[0].until == 240 and start.snapshot.holdTicks == 0
		and start.events[0].eventType == "nodeSuppressed", "A03 suppression starts on 60")
	for tick in range(61, 240):
		var row := sim.step(tick, edge, HOLD, false)
		check(row.disabled == {"71":"suppressed"} and row.events.is_empty(), "A07 no extension")
	var end := sim.step(240, edge, IDLE, false)
	check(end.disabled.is_empty() and end.snapshot.activeCameras == 14
		and end.events[0].eventType == "nodeRestored", "A07 restored after 180 ticks")


func _initialize():
	var world := World.compile({"seed":"0", "mode":"standard", "generatorVersion":"uss-worldgen-001",
		"arenaVersion":"uss-civic-seam-001", "sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT})
	suppression(world.recipe)
	damage(world.recipe)
	blackout(world.recipe)
	interruptions(world.recipe)
	var expected := replay(world.recipe, 0)
	for repeat in [1, 2]:
		check(replay(world.recipe, repeat) == expected, "A12 replay")
	if failures == 0:
		print("PASS nodes")
	quit(1 if failures else 0)


func damage(recipe: Dictionary):
	var sim := Nodes.new()
	sim.reset(recipe, true)
	var player := pose(recipe.sockets[0])
	var hit := sim.step(1, player, SHOT, false)
	check(hit.events.size() == 1 and hit.events[0].eventType == "nodeHit"
		and hit.snapshot.nodes[0].integrity == 2 and hit.snapshot.ready == 25,
		"A07 confirmed deliberate hit")
	for tick in range(2, 24):
		sim.step(tick, pose(recipe.sockets[1]), IDLE, false)
	check(sim.step(24, player, SHOT, false).events.is_empty(), "A07 before cadence")
	var second := sim.step(25, player, SHOT, false)
	check(second.snapshot.nodes[0].get("integrity") == 1, "A07 damage persists across target loss")
	for tick in range(26, 49):
		sim.step(tick, player, IDLE, false)
	var last := sim.step(49, player, SHOT, false)
	check(last.disabled == {"71":"destroyed"} and last.snapshot.targetId == ""
		and last.events.size() == 2 and last.events[1].eventType == "nodeDestroyed"
		and last.snapshot.destroyedCameras == 1, "A07 three hits destroy")
	for tick in range(50, 80):
		var row := sim.step(tick, player, SHOT if tick == 79 else IDLE, false)
		check(row.disabled == {"71":"destroyed"} and row.events.is_empty(), "A07 no repeats")


func blackout(recipe: Dictionary):
	var sim := Nodes.new()
	var relay: Dictionary = recipe.sockets[2]
	var player := pose(relay)
	sim.reset({"sockets":[relay]})
	for tick in range(1, 74):
		var row := sim.step(tick, player, SHOT if tick in [1,25,49,73] else IDLE, false)
		check(not row.snapshot.get("blackout", true) and row.snapshot.destroyedCameras == 0,
			"A07 zero designated grants nothing")
	check(sim.snapshot().nodes[0].status == "destroyed", "A07 Relay takes four")
	var camera: Dictionary = recipe.sockets[0]
	sim.reset({"sockets":[camera, relay]}, true)
	player = pose(camera)
	for tick in range(1, 61):
		sim.step(tick, player, HOLD, false)
	check(sim.snapshot().activeCameras == 0 and not sim.snapshot().blackout,
		"A03 temporary coverage loss is reversible")
	var awards := []
	for tick in range(61, 250):
		var row := sim.step(tick, player, SHOT if tick in [61,85,109,133] else IDLE, false)
		for event in row.events:
			if event.eventType == "networkBlackout":
				awards.append(tick)
	check(awards == [109] and sim.snapshot().blackout and sim.snapshot().nodes[0].until == 0,
		"A07 award once, destruction overrides suppression")


func interruptions(recipe: Dictionary):
	var sim := Nodes.new()
	sim.reset(recipe, true)
	var socket: Dictionary = recipe.sockets[2]
	var player := pose(socket)
	var wrong := pose(socket)
	wrong.surface = "22"
	for tick in range(1, 61):
		sim.step(tick, player, HOLD, tick == 60)
	check(sim.snapshot().holdTicks == 0 and sim.snapshot().nodes[2].status == "active",
		"A07 damage interrupts on completion tick")
	sim.step(61, player, HOLD, false)
	check(sim.step(62, pose(socket, 513), HOLD, false).snapshot.holdTicks == 0, "A07 exit")
	sim.step(63, player, HOLD, false)
	check(sim.step(64, player, IDLE, false).snapshot.holdTicks == 0, "A07 release")
	check(sim.step(65, wrong, SHOT, false).snapshot.targetId == "", "A07 wrong surface")
	check(sim.step(66, pose(socket, 513), SHOT, false).events.is_empty(), "A07 outside radius")
	check(sim.step(67, player, {"interact":false, "targetCycle":true}, false).events.is_empty(),
		"A07 no automatic node hits")
	var row := {}
	for tick in range(68, 128):
		row = sim.step(tick, player, HOLD, false)
	check(row.disabled == {"73":"suppressed"} and row.snapshot.activeCameras == 14,
		"A07 Relay disabled independently")
	row.snapshot.nodes.clear()
	row.disabled.clear()
	check(sim.snapshot().nodes[2].status == "suppressed", "A12 detached state")


func replay(recipe: Dictionary, repeat: int) -> String:
	var sim := Nodes.new()
	sim.reset(recipe, true)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var tick := 0
	var spikes := 0
	var awards := 0
	var contact := preload("res://contact.gd").new()
	contact.reset(recipe)
	for socket in recipe.sockets:
		var player := pose(socket)
		for offset in 96:
			tick += 1
			var row := sim.step(tick, player, SHOT if offset % 24 == 0 else IDLE, false)
			var result := contact.step(tick, player, row.disabled)
			for event in row.events + result.events:
				if event.eventType == "networkBlackout":
					awards += 1
				if event.eventType == "tamperSpike":
					spikes += 1
					check(event.payload.amount == 150 and socket.kind == "camera"
						and offset == 48, "A03 single Tamper Spike on final hit")
			if repeat == 2 or (repeat == 1 and offset == 0):
				sim.snapshot().nodes.clear()
			hash.update(JSON.stringify(row).to_utf8_buffer())
	check(awards == 1 and spikes == 14 and sim.snapshot().activeCameras == 0
		and sim.snapshot().nodes.all(func(n): return n.status == "destroyed"),
		"A07 all designated destroyed, one award")
	var digest := hash.finish().hex_encode()
	print("Nodes ", repeat, " ", digest)
	return digest
