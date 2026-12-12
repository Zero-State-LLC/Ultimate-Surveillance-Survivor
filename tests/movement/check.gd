extends SceneTree

const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
var failures := 0
var Movement: Script


func expect(condition: bool, reason: String):
	if not condition:
		failures += 1
		if failures <= 10:
			printerr("FAIL ", reason)


func city(mode := "standard", seed := "0") -> Dictionary:
	return World.compile({"mode": mode, "seed": seed, "contentDigest": Source.CONTENT,
		"sourceDigest": Source.SOURCE, "arenaVersion": Source.TUNING.arenaVersion,
		"generatorVersion": Source.TUNING.generatorVersion})


func start(mode := "standard", seed := "0"):
	var w := city(mode, seed)
	var m = Movement.new()
	expect(m.reset(Movement.identity_for(w), w.recipe).ok, "fresh run")
	return m


func command(tick: int, x: int, z: int, dodge := false) -> Dictionary:
	return {"tick":tick, "moveX":x, "moveZ":z, "targetCycle":false,
		"interact":false, "dodge":dodge, "choiceId":null}


func walking():
	var m = start()
	var x := -72 * 256
	for d in [19, 19, 19, 19, 20]:
		var result: Dictionary = m.step(command(m.snapshot().tick + 1, 127, 0))
		x += d
		expect(result.ok and result.snapshot.player.x == x, "axial carry")
	for t in range(6, 61):
		m.step(command(t, 127, 0))
	expect(m.snapshot().player.x == -17280, "one second east")


func advance(m, x: int, z: int, ticks: int) -> Dictionary:
	var t: int = m.snapshot().tick
	for i in ticks:
		m.step(command(t + i + 1, x, z))
	return m.snapshot().player


func axes():
	var m = start()
	var p := advance(m, 127, -127, 60)
	expect(p.x == -17617 and p.z == -815, "diagonal speed 1152 / sqrt(2)")
	p = advance(m, -127, 127, 60)
	expect(p.x == -18432 and p.z == 0, "opposite signs cancel")
	p = advance(m, 64, -1, 60)
	expect(p.x == -17851 and p.z == -9, "preserve partial stick magnitude")
	p = advance(m, -127, 0, 1)
	expect(p.carryX == -12, "signed carry")


func rejections():
	var m = start()
	var w := city()
	var id: Dictionary = Movement.identity_for(w)
	var base: String = m.digest()
	var c := command(1, 0, 0)
	for invalid in [{"tick":2}, {"moveX":1.0}, {"moveZ":-128}, {"dodge":1},
			{"choiceId":"stale"}, {"interact":null}, {"extra":false}]:
		var bad := c.duplicate()
		bad.merge(invalid, true)
		var result: Dictionary = m.step(bad)
		expect(not result.ok and result.error == "InvalidCommand" and m.digest() == base, "reject command")
	for invalid in [{"seed":"4"}, {"mode":"quick"}, {"contentVersion":"old"},
			{"loadout":"other"}, {"recipeDigest":"0"}, {"extra":false}]:
		var bad := id.duplicate()
		bad.merge(invalid, true)
		expect(not m.reset(bad, w.recipe).ok and m.digest() == base, "reject identity")
	w.recipe.slots[0].z = 0x10000
	expect(not m.reset(id, w.recipe).ok and m.digest() == base, "reject world")
	w = city("daily")
	expect(not m.reset(Movement.identity_for(w, "arcLoom", "hard"), w.recipe).ok, "Daily is normal")
	var snap: Dictionary = m.snapshot()
	snap.player.x = 0
	snap.identity.mode = "daily"
	expect(m.digest() == base, "detached snapshot")
	expect(m.step(c).ok and m.snapshot().tick == 1, "rejections consumed no ticks")


func dodge():
	var m = start()
	var p: Dictionary
	for tick in range(1, 77):
		# Preserve launch direction against later steering or a second press.
		var dx := 127 if tick == 1 else (-127 if tick <= 18 else 0)
		var result: Dictionary = m.step(command(tick, dx, 0, tick in [1, 3, 75, 76]))
		p = result.snapshot.player
		expect(p.get("invulnerableTicks", -1) == (10 if tick == 76 else maxi(11-tick, 0)), "invulnerability window")
		expect(p.get("dodgeTicks", -1) == (18 if tick == 76 else maxi(19-tick, 0)), "dodge window")
		expect(p.get("cooldownTicks", -1) == (75 if tick == 76 else maxi(76-tick, 0)), "cooldown window")
		if tick in [1,76]:
			expect(result.events.size() == 1 and result.events[0].eventType == "dodgeStarted", "one start")
		if tick in [18,75]:
			expect(p.x == -17396 and p.carryX == 48, "three times walk speed for 18 ticks")
	expect(p.x == -17338, "neutral dodge keeps facing")


func ground():
	var m = start()
	advance(m, 127, 0, 107)
	var p := advance(m, 0, 127, 320)
	expect(p.surface == "21" and p.y == 0 and p.z == 6144, "first landing stays on pad")
	p = advance(m, 0, 127, 40)
	expect(p.surface == "31" and p.y == 96 and p.z == 6912, "linear height")
	p = advance(m, 0, 127, 173)
	p = advance(m, 0, 45, 1)
	expect(p.surface == "22" and p.z == 10240 and p.y == 512, "second landing stays on pad")
	p = advance(m, 0, -127, 214)
	expect(p.surface == "21" and p.y == 0, "reverse down ramp")
	p = advance(m, 127, 0, 20)
	expect(p.x == -16128, "trailing edge of footprint has not cleared the ramp")
	advance(m, 0, -127, 20)
	p = advance(m, 127, 0, 415)
	expect(p.x == -10496, "no walk over void")
	m = start()
	p = advance(m, 127, 0, 500)
	expect(p.surface == "21" and p.x == -10496, "closed standard gate")
	m = start("quick")
	p = advance(m, 127, 0, 500)
	expect(p.surface == "32" and p.x == -8832 and p.y == 176, "quick bypass")
	p = advance(m, 0, 127, 32)
	expect(p.z == 256, "side clearance")
	p = advance(m, 127, 0, 400)
	expect(p.surface == "23" and p.y == 512, "tangent along rail can enter pad")


func cover():
	# Seed 0 has a 4 x 4 column at (-54, 12). Its near face is 10 m
	# and a 1 m half-width player touches it at z=9 m.
	var m = start()
	var p := advance(m, 127, 0, 240)
	expect(p.x == -13824, "line up with column 41")
	p = advance(m, 0, 127, 114)
	var first: Dictionary = m.step(command(355, 0, 127, true))
	expect(first.snapshot.player.z == 2246, "first dodge tick")
	var hit: Dictionary = m.step(command(356, 0, 127))
	expect(hit.snapshot.player.z == 2304, "exact face")
	hit = m.step(command(357, 0, 127))
	expect(hit.events.size() == 1 and hit.events[0].secondaryId == "41", "correct blocker")
	p = advance(m, 0, 127, 14)
	hit = m.step(command(372, 0, 127))
	expect(hit.snapshot.player.z == 2304, "dodge cannot penetrate")
	expect(hit.events[-1].payload.netSquared == 13456, "squared net movement after clipping")
	p = advance(m, 127, 127, 40)
	expect(p.z == 2304 and p.x == -13281, "tangent slide")
	p = advance(m, 127, 127, 35)
	expect(p.z > 2304 and p.x > -13056, "leave the corner")


func pausing():
	if not ResourceLoader.exists("res://movement_input.gd"):
		expect(false, "missing focus and choice adapter")
		return
	var gate = load("res://movement_input.gd").new()
	var m = start()
	var idle := command(1, 0, 0)
	var moving := command(1, 127, 0, true)
	var digest: String = m.digest()
	expect(gate.sample(moving, false).is_empty(), "focus interruption")
	expect(gate.sample(moving, true, true).is_empty(), "held input cannot resume")
	expect(gate.sample(idle, true, true).is_empty(), "held resume cannot resume")
	expect(gate.sample(idle).is_empty() and gate.sample(idle).is_empty(), "no auto-resume")
	expect(gate.sample(idle, true, true).is_empty(), "explicit resume edge consumed")
	expect(m.digest() == digest and gate.sample(moving) == moving, "resume without advancing")
	gate.offer(["a","b"])
	var pick := idle.duplicate()
	pick.choiceId = "b"
	expect(gate.sample(pick).is_empty(), "held selection")
	expect(gate.sample(idle).is_empty(), "neutral before choice")
	expect(gate.sample(moving).is_empty(), "no movement during choice")
	expect(gate.sample(idle).is_empty(), "fresh neutral after action")
	gate.pause()
	expect(gate.sample(pick).is_empty(), "interrupted choice")
	gate.sample(idle)
	gate.sample(idle, true, true)
	expect(gate.sample(pick).is_empty(), "choice needs fresh neutral after resume")
	gate.sample(idle)
	var wrong := pick.duplicate()
	wrong.choiceId = "c"
	expect(gate.sample(wrong).is_empty() and gate.sample(pick).is_empty(), "invalid choice requires release")
	gate.sample(idle)
	expect(gate.sample(pick) == pick and gate.sample(pick).is_empty(), "fresh choice exactly once")
	expect(m.digest() == digest, "no authority advance during deliberation")
	expect(gate.sample(moving).is_empty(), "release after selection")
	gate.sample(idle)
	expect(m.step(gate.sample(moving)).ok, "first post-choice move")


func corners():
	# A diagonal dodge crosses the corner and ends outside the box.
	# Sampling just the endpoint would miss the near face at x=-14592.
	for axis in [93, 53]:
		var m = start()
		advance(m, 127, 0, 199)
		advance(m, 75, 0, 1)
		advance(m, 0, 127, 120)
		var p := advance(m, 0, axis, 1)
		expect(p.x == -14600 and p.z == (2318 if axis == 93 else 2312), "near corner setup")
		var hit: Dictionary = m.step(command(322,127,-127,true))
		p = hit.snapshot.player
		if axis == 93:
			expect(p.x == -14592 and p.z == 2278, "swept side hit outside endpoint")
			expect(hit.events.size() == 2 and hit.events[1].secondaryId == "41", "swept corner blocker")
			expect(hit.events.size() == 2 and hit.events[1].payload == {"x":-14592, "z":2310},
				"blocked event reports first contact before the tangent slide")
		else:
			expect(p.x == -14560 and p.z == 2272, "exact corner tangent")


func routes():
	# Walk the public route. Hold the final dodge only on the request edge.
	for mode in ["quick", "standard", "daily"]:
		var tape := [[107,127,0]]
		if mode != "quick":
			tape.append([853,0,127])
		tape.append([853,127,0])
		if mode != "quick":
			tape.append([853,0,-127])
		tape.append_array([[325,127,0],[18,127,0,true],[474,127,0]])
		var reference := {}
		var matrix := "--matrix" in OS.get_cmdline_user_args()
		for repeat in (102 if matrix else 3):
			var seed := str(maxi(0, repeat - 2)) if repeat < 101 else "18446744073709551615"
			var m = start(mode, seed)
			var events := []
			var tick := 0
			for segment in tape:
				for frame in segment[0]:
					tick += 1
					var c := command(tick, segment[1], segment[2], segment.size() == 4 and frame == 0)
					var result: Dictionary = m.step(c)
					if not result.ok:
						expect(false, "rejected route")
						return
					events.append_array(result.events)
					# Extra presentation reads have no effect on authority.
					if repeat and tick % (repeat * 3) == 0:
						m.snapshot()
			var player: Dictionary = m.snapshot().player
			expect(player.x == 16377 and player.z == 0 and player.y == 1024 and player.surface == "25", "Grid Junction")
			var record := {"mode":mode, "seed":seed, "ticks":tick, "state":m.digest(),
				"events":events.size(), "ordered":JSON.stringify(events).sha256_text()}
			if repeat == 0:
				reference = record
			elif repeat < 3:
				expect(record == reference, "repeatability")
			else:
				expect(record.ordered == reference.ordered, "seed-independent route")
			print(JSON.stringify(record))


func edges():
	var gate = load("res://movement_input.gd").new()
	var frame := command(1, 127, 0, true)
	frame.targetCycle = true
	expect(gate.sample(frame) == frame, "fresh buttons")
	var held: Dictionary = gate.sample(frame)
	expect(not held.dodge and not held.targetCycle and held.moveX == 127, "held buttons with steering")
	expect(frame.dodge and frame.targetCycle, "source frame is immutable")
	gate.sample(command(2, 0, 0))
	expect(gate.sample(frame) == frame, "release rearms buttons")
	var m = start()
	var result: Dictionary = m.step(frame)
	expect(result.events[0].secondaryId == m.snapshot().player.id, "self event references live actor")


func _initialize():
	if not ResourceLoader.exists("res://movement.gd"):
		printerr("FAIL Missing public movement seam")
		quit(1)
		return
	Movement = load("res://movement.gd")
	walking()
	axes()
	rejections()
	dodge()
	ground()
	cover()
	pausing()
	corners()
	routes()
	edges()
	print("movement failures ", failures)
	quit(int(failures != 0))
