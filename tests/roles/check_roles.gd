extends SceneTree
## U-11 / A05, A08, A12. Public attack step, independent of renderer and movement.
var roles
var failures := 0
var s: Dictionary
var p: Dictionary
var e: Dictionary
var events: Array


func expect(ok: bool, why: String):
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func start(kind: String, difficulty := "normal", solids := []):
	roles.reset({"solids":solids}, difficulty)
	p = {"x":1024, "y":0, "z":0, "surface":"1", "invulnerableTicks":0}
	e = {"id":"126", "x":0, "y":0, "z":0, "surface":"1", "kind":kind,
		"ready":1, "aware":true, "disruptedUntil":0, "stillUntil":0}
	s = {"enemies":[e], "forecasts":[], "nextId":127, "hp":100, "lastDamage":{}}
	events = []


func through(tick: int):
	for t in range(s.get("tick",0)+1, tick+1):
		s.tick = t
		roles.step(t, p, s, events)


func _initialize():
	if not ResourceLoader.exists("res://roles.gd"):
		printerr("FAIL missing role authority")
		quit(1)
		return
	roles = load("res://roles.gd").new()
	vendor()
	overlap()
	charge()
	bolts()
	warden()
	contact_arc()
	fog()
	commitment()
	crowd()
	print("roles failures=", failures)
	quit(int(failures > 0))


func vendor():
	start("victorianVendor")
	through(48)
	expect(s.hp == 100 and s.forecasts.size() == 1 and s.forecasts[0].hitTick == 49,
		"Vendor gives 48 ticks warning")
	through(49)
	expect(s.hp == 90 and s.forecasts.is_empty() and s.lastDamage.sourceId == "126"
		and s.lastDamage.id == "127" and events.front().payload.radius == 512
		and events.back().eventType == "damage", "Vendor impact attributed to warning")


func commitment():
	var wall := {"surface":"1", "x0":512, "z0":0, "x1":768, "z1":256}
	start("victorianVendor","normal",[wall])
	through(1)
	expect(s.forecasts.is_empty(), "solid edge blocks windup")
	start("victorianVendor")
	e.aware = false
	through(1)
	e.aware = true
	e.disruptedUntil = 4
	through(3)
	expect(s.forecasts.is_empty(), "unaware or Disrupted enemy cannot start attack")
	through(4)
	p.z = 513
	through(52)
	expect(s.hp == 100 and events.back().eventType == "miss" and e.ready == 202,
		"fixed disk, one tick outside range, recovery after missed cast")


func fog():
	start("fogAnalyticsCloud","hard")
	through(49)
	expect(s.hp == 90 and s.get("fogPulse") == 20, "hard Fog pulse damages and adds Exposure")
	through(50)
	expect(s.get("fogPulse") == 0, "Fog pulse is one tick")
	start("fogAnalyticsCloud")
	through(1)
	p.x = 768
	through(49)
	expect(s.hp == 100 and events.back().eventType == "miss", "Fog hollow center safe")
	start("fogAnalyticsCloud")
	through(1)
	e.disruptedUntil = 62
	through(2)
	expect(s.forecasts.is_empty() and events.back().eventType == "interrupted",
		"disrupting a Fog windup withdraws warning immediately")


func contact_arc():
	start("autonomousInformant","assist")
	through(1)
	expect(s.forecasts.is_empty(), "contact only at close range")
	p.x = 512
	through(2)
	p.x = -64
	through(26)
	expect(s.hp == 100 and e.ready == 116, "step behind contact arc")
	p.x = 512
	through(140)
	expect(s.hp == 95, "Assist 7 damage rounded to 5 on arc boundary")


func warden():
	start("relayWarden")
	through(1)
	expect(e.get("guardedUntil") == 181, "Warden announces one defense phase")
	e.guardedUntil = 0
	s.guardedUntil = 50
	through(49)
	expect(e.guardedUntil == 0 and s.guardedUntil == 0 and s.hp == 100,
		"Guarded consumes one incoming hit and never refreshes during windup")
	s.hp = 1
	through(247)
	expect(s.hp == 0 and events.back().eventType == "death" and s.lastDamage.amount == 1
		and s.lastDamage.attempted == 12, "lethal Warden hit clamps and emits death")


func bolts():
	start("sutroSignalWitch")
	through(36)
	expect(s.hp == 100 and s.forecasts.size() == 1 and s.forecasts[0].hitTick == 37,
		"Witch line announced 36 ticks before launch")
	through(37)
	expect(s.hp == 100 and s.forecasts[0].frontX == 128, "bolt sweeps 128 Q8 per tick")
	s.enemies.clear()
	through(44)
	expect(s.hp == 90 and s.forecasts.is_empty(), "launched bolt persists after defeat")
	start("interceptorDrone")
	p.x = 2049
	through(1)
	expect(s.forecasts.is_empty(), "Drone bolt short reach")
	p.x = 1024
	through(31)
	p.x = 70
	p.invulnerableTicks = 1
	through(32)
	expect(s.hp == 100 and events.back().eventType == "evaded" and events.back().payload.projectile,
		"swept Drone hit dodged on launch tick")


func charge():
	start("cableCarCorrelator","hard")
	through(42)
	expect(e.x == 0 and s.forecasts.size() == 1, "charge waits for 42 tick tell")
	p.x = 170
	through(43)
	expect(e.x == 128 and s.hp == 82, "charging enemy moves and hits once")
	through(50)
	expect(e.x == 1024 and s.hp == 82 and e.stillUntil > 50 and s.forecasts.is_empty(),
		"charge finishes fixed corridor before recovery without repeated damage")


func overlap():
	start("autonomousInformant")
	p.x = 0
	through(1)
	p.x = -1
	through(25)
	expect(s.hp == 100 and events.front().payload.x > 0,
		"coincident contact still announces only one half disk, facing positive X")


func crowd():
	start("victorianVendor")
	for i in range(5):
		var other := e.duplicate()
		other.id = str(201+i)
		s.enemies.append(other)
	s.hp = 200
	var times := []
	var sources := {}
	for tick in range(1,181):
		through(tick)
		if s.forecasts.size() > 3:
			expect(false,"unreadable simultaneous forecast count")
			return
	for event in events:
		if event.eventType == "warning":
			times.append(event.tick)
			sources[event.primaryId] = true
	expect(sources.size()==6,"all six Vendors get a turn")
	for i in range(1,times.size()):
		expect(times[i] - times[i-1] >= 20,"stacked disk warnings")
