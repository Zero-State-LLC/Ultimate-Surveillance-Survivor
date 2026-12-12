extends SceneTree
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
var failures := 0
var city := World.compile({"mode":"standard", "seed":"0", "contentDigest":Source.CONTENT,
	"sourceDigest":Source.SOURCE, "arenaVersion":Source.TUNING.arenaVersion,
	"generatorVersion":Source.TUNING.generatorVersion})
var pulse
var player: Dictionary


func expect(ok: bool, why: String):
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func start():
	pulse.reset(city.recipe)
	player = city.recipe.slots[0].duplicate()
	player.invulnerableTicks = 0


func advance(t: int, cycle := false) -> Dictionary:
	return pulse.step(t, player, {"targetCycle":cycle})


func targeting():
	start()
	var first := advance(1).snapshot as Dictionary
	expect(first.targetId == "125", "equal distance prefers 125")
	first.enemies.clear()
	expect(pulse.snapshot().enemies.size() == 2, "detached enemies")
	expect(advance(2, true).snapshot.targetId == "126", "cycle lock")
	player.z = -1536
	expect(advance(3).snapshot.targetId == "125", "invalidate out-of-range lock")


func _initialize():
	if not ResourceLoader.exists("res://pulse.gd"):
		printerr("FAIL missing Pulse authority")
		quit(1)
		return
	pulse = load("res://pulse.gd").new()
	targeting()
	lock_after_defeat()
	focus()
	expiry()
	danger()
	sweep()
	lethal()
	replay()
	print("pulse failures=", failures)
	quit(int(failures > 0))


func lock_after_defeat():
	start()
	for t in range(1, 90):
		var state: Dictionary = advance(t, t == 80).snapshot
		if t == 73:
			expect(state.projectiles[0].targetId == "125", "shot commits to first Vendor")
		if t >= 80:
			expect(state.targetId == "126" and state.lockId == "126", "cycle holds through tick %d" % t)
		if t == 89:
			expect(state.enemies.size() == 1 and state.enemies[0].id == "126", "earlier shot defeats 125")


func focus():
	start()
	var hits := []
	var grants := []
	var spends := []
	for t in range(1, 91):
		var result := advance(t)
		for event in result.events:
			if event.eventType == "damage" and event.primaryId == "124":
				hits.append([t,event.payload.attempted,event.payload.amount])
			if event.eventType == "syncGranted":
				grants.append(t)
			if event.eventType == "syncSpent":
				spends.append(t)
	expect(hits == [[17,10,10],[41,10,10],[65,15,15],[89,15,11]], "confirmed consecutive hits and clamped kill")
	expect(grants == [65] and spends == [73], "one Sync spend at launch")


func expiry():
	for cutoff in [17,65]:
		start()
		for t in range(1,cutoff+1):
			advance(t)
		player.x -= 20*256
		for t in range(cutoff+1,cutoff+181):
			advance(t)
		var s: Dictionary = pulse.snapshot()
		expect(s.sync if cutoff == 65 else s.focus == 1, "valid through +180")
		s = advance(cutoff+181).snapshot
		expect(not s.sync and s.focus == 0, "expired at +181")
	start()
	for t in range(1,18):
		advance(t)
	expect(advance(18,true).snapshot.focus == 0, "switch drops Focus")


func danger():
	for offset in [512,513,0]:
		start()
		var forecast: Array = advance(1).snapshot.forecasts
		expect(forecast.size() == 2 and forecast[0].hitTick == 49 and forecast[0].radius == 512,
			"48 ticks of disk warning")
		for t in range(2,49):
			advance(t)
		player.z += offset
		player.invulnerableTicks = int(offset == 0)
		var s: Dictionary = advance(49).snapshot
		expect(s.hp == (80 if offset == 512 else 100), "disk boundary and dodge")
		if offset == 512:
			expect(s.lastDamage.get("sourceId") == "126", "attributed damage")
	start()
	player.x -= 4*256
	for t in range(1,842):
		advance(t)
	var dead := advance(842)
	expect(dead.snapshot.hp == 0 and not dead.snapshot.sync, "lethal at 841")
	expect(dead.events.is_empty() and dead.snapshot.tick == 841, "terminal freeze")


func sweep():
	start()
	player.x = -64*256 - 75
	player.z = -1536
	var first := advance(1)
	expect(first.snapshot.enemies[0].hp == 36, "segment crosses entire Vendor between endpoints")
	var fixture: Dictionary = city.recipe.duplicate(true)
	fixture.solids.append({"surface":player.surface,"x0":-64*256-32,"x1":-64*256-31,
		"z0":-1600,"z1":-1500})
	pulse.reset(fixture)
	expect(advance(1).snapshot.enemies[0].hp == 46, "thin wall wins exact entry tie")


func lethal():
	start()
	for t in range(1,842):
		player.x = (-76 if t < 777 else -72)*256
		var result := advance(t)
		if t == 841:
			var kinds := []
			for event in result.events:
				kinds.append(event.eventType)
			expect(kinds == ["damage","damage","damage","death"] and result.snapshot.hp == 0
				and not result.snapshot.sync, "death outranks simultaneous Focus grant")


func replay():
	var digest := ""
	for iteration in range(3):
		start()
		var tape := []
		for t in range(1,221):
			if t == 49:
				player.invulnerableTicks = 10
			elif t > 49:
				player.invulnerableTicks = maxi(0, player.invulnerableTicks-1)
			tape.append(advance(t))
			if iteration and t % iteration == 0:
				pulse.snapshot().enemies.clear()
		var actual := JSON.stringify(tape).sha256_text()
		print("A12 seed 0 standard ", iteration, " ", actual)
		expect(iteration == 0 or digest == actual, "repeatable snapshots and events")
		expect(pulse.snapshot().enemies.is_empty() and pulse.snapshot().hp == 100, "clear after dodge")
		digest = actual
