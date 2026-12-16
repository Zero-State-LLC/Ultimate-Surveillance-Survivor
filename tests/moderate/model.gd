extends SceneTree
## U-13 / A05, A09, A12. Encounter owns player settlement and the Court gate.
var boss
var failures := 0
var events := []


func expect(ok: bool, why: String):
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func _initialize():
	if not ResourceLoader.exists("res://moderate.gd"):
		printerr("FAIL missing Moderate model")
		quit(1)
		return
	boss = load("res://moderate.gd").new()
	expect(thresholds() == true, "thresholds completed")
	expect(policies() == true, "policies completed")
	expect(lines() == true, "lines completed")
	expect(geometry() == true, "geometry completed")
	expect(pressure() == true, "pressure completed")
	expect(recovery() == true, "recovery completed")
	if not failures:
		print("MODERATE_MODEL_OK")
	quit(int(failures > 0))


func thresholds():
	for row in [["assist",850,14],["normal",1000,18],["hard",1250,23]]:
		boss.reset(row[0])
		var s: Dictionary = boss.snapshot()
		expect(s.hp == row[1] and s.maxHp == row[1] and s.damage == row[2], "scaled health and attack")
	boss.reset("normal")
	expect(boss.hit(100,1200,events) == 300, "first threshold")
	expect(events == [{"kind":"hit","attempted":1200,"applied":300,"hp":700},
		{"kind":"transition","phase":2,"until":190}], "ordered hit and transition")
	expect(boss.hit(100,999,events) == 0, "simultaneous impact blocked")
	boss.begin_tick(189,events)
	expect(boss.snapshot().phase == 1 and boss.hit(189,1,events) == 0, "last protected tick")
	boss.begin_tick(190,events)
	expect(boss.snapshot().phase == 2 and boss.hit(190,999,events) == 350, "second threshold")
	boss.begin_tick(280,events)
	expect(boss.snapshot().phase == 3 and boss.hit(280,999,events) == 350, "direct defeat")
	expect(events.back().kind == "defeat", "defeat announced")
	events.clear()
	expect(boss.hit(280,999,events) == 0 and events.is_empty(), "single defeat")
	return true


func policies():
	boss.reset("normal")
	boss.hit(100,300,events)
	var timeline := []
	for tick in range(101,912):
		events.clear()
		boss.begin_tick(tick,events)
		for event in events:
			if event.kind in ["policyWarning","policy"]:
				timeline.append([tick,event.kind,event.policy,event.get("changeTick",0)])
		var s: Dictionary = boss.snapshot()
		if tick == 129:
			expect(s.policy == "" and s.nextPolicy == "", "no early policy")
		if tick == 130:
			expect(s.policy == "" and s.nextPolicy == "safety" and s.changeTick == 190, "first announcement")
		if tick == 549:
			expect(s.policy == "safety" and s.nextPolicy == "liberties", "prior policy remains active")
		if tick == 550:
			expect(s.policy == "liberties" and s.nextPolicy == "", "switch at boundary")
	expect(timeline == [[130,"policyWarning","safety",190],[190,"policy","safety",0],
		[490,"policyWarning","liberties",550],[550,"policy","liberties",0],
		[850,"policyWarning","safety",910],[910,"policy","safety",0]], "60 tick notice, 360 tick terms")
	boss.hit(911,350,events)
	var after: Dictionary = boss.snapshot()
	expect(after.policy == "" and after.nextPolicy == "" and not after.changeTick, "clear when leaving phase two")
	return true


const ACTOR := {"id":"155","x":0,"y":256,"z":0,"surface":"6","solids":[],
	"bounds":{"x0":-2048,"x1":2048,"z0":-2048,"z1":2048}}
const PLAYER := {"x":1024,"y":256,"z":0,"surface":"6"}


func advance(tick: int, player := PLAYER, actor := ACTOR):
	events.clear()
	boss.begin_tick(tick,events)
	boss.step(tick,player,actor,false,events)


func lines():
	for probe in [[512,192,"6",true],[512,193,"6",false],[1216,0,"6",true],[1217,0,"6",false],
			[-192,0,"6",true],[-193,0,"6",false],[512,0,"7",false]]:
		boss.reset("normal")
		advance(1)
		var f: Dictionary = boss.snapshot().forecast
		expect(f.shape == "line" and f.charge and f.originX == 0 and f.originZ == 0, "charge origin")
		expect(f.x == 1024 and f.z == 0 and f.dueTick == 61 and f.damage == 18, "committed endpoint")
		expect(events == [{"kind":"warning","forecast":f}], "warning matches snapshot")
		f.x = 0
		events.back().forecast.x = 0
		var p := PLAYER.duplicate()
		p.x = probe[0]
		p.z = probe[1]
		p.surface = probe[2]
		advance(60,p)
		expect(events.is_empty() and boss.snapshot().forecast.x == 1024, "locked through windup")
		advance(61,p)
		expect(events.has({"kind":"charge","x":1024,"z":0}), "movement even on miss")
		expect(events.has({"kind":"pulse","amount":18}) == probe[3], "closed capsule on matching surface")
		expect(events.back() == {"kind":"resolved","hit":probe[3]}, "resolve once")
	advance(165)
	expect(events.is_empty() and not boss.snapshot().forecast, "full cooldown")
	for tick in [166,331]:
		advance(tick)
		var f: Dictionary = boss.snapshot().forecast
		expect(f.shape == "line" and not f.charge and f.radius == 128, "volley warning")
		advance(tick+60)
		expect(events == [{"kind":"pulse","amount":18},{"kind":"resolved","hit":true}], "stationary volley")
	advance(496)
	expect(boss.snapshot().forecast.charge, "return to charge")
	return true


func geometry():
	var actor := ACTOR.duplicate(true)
	actor.solids = [{"surface":"6","x0":600,"x1":620,"z0":-400,"z1":400}]
	boss.reset("normal")
	advance(1,PLAYER,actor)
	expect(not boss.snapshot().forecast, "no charge through cover")
	var p := PLAYER.duplicate()
	p.x = 500
	advance(2,p,actor)
	advance(62,{"x":650,"z":0,"surface":"6"},actor)
	expect(events.has({"kind":"resolved","hit":false}), "line cap cannot damage through cover")
	boss.reset("normal")
	actor.solids.clear()
	actor.bounds.x1 = 1024
	advance(1,PLAYER,actor)
	expect(boss.snapshot().forecast.x == 896, "stop inside pad")
	boss.reset("normal")
	p.x = 1920
	advance(1,p)
	expect(boss.snapshot().forecast.x == 1536, "six metre charge limit")
	boss.reset("normal")
	p.z = 1920
	advance(1,p)
	var f: Dictionary = boss.snapshot().forecast
	expect(f.x == 1086 and f.z == 1086, "diagonal reach")
	boss.hit(61,300,events)
	advance(61)
	expect(not events and not boss.snapshot().forecast, "phase break cancels charge")
	return true


func pressure():
	boss.reset("normal")
	boss.hit(1,300,events)
	advance(31)
	advance(91)
	var f: Dictionary = boss.snapshot().forecast
	expect(f.shape == "disk" and f.x == PLAYER.x and f.radius == 768, "Safety marks player's position")
	advance(151,{"surface":"6","x":256,"z":0})
	expect(events.has({"kind":"pulse","amount":18}), "disk edge included")
	advance(256)
	advance(316,{"surface":"6","x":255,"z":0})
	expect(events == [{"kind":"resolved","hit":false}], "outside disk")
	advance(391)
	advance(421)
	expect(not boss.snapshot().forecast, "no stale attack crossing policy change")
	advance(451)
	f = boss.snapshot().forecast
	expect(f.shape == "line" and not f.charge and f.dueTick == 511, "Liberties volley")
	advance(511)
	expect(events.has({"kind":"pulse","amount":18}), "volley lands")
	advance(751)
	boss.hit(752,350,events)
	expect(not boss.snapshot().nextPolicy and not boss.snapshot().changeTick, "cancel pending switch")
	advance(811)
	expect(not events and not boss.snapshot().policy, "no stale policy")
	return true


func recovery():
	boss.reset("normal")
	boss.hit(1,300,events)
	advance(31)
	advance(91)
	boss.hit(92,350,events)
	advance(182)
	expect(events.has({"kind":"summon","count":2}), "one pair of adds")
	var f: Dictionary = boss.snapshot().forecast
	expect(f.shape == "disk" and f.x == 512 and f.z == 0, "first sector")
	expect(boss.hit(242,7,events) == 7, "ordinary damage before attack")
	advance(242)
	expect(events.has({"kind":"vulnerable","until":393,"reason":"recovery"}), "announce recovery")
	expect(boss.damage_at(242,7) == 7, "late impact on recovery tick stays ordinary")
	expect(boss.hit(243,7,events) == 11, "first boosted impact")
	advance(347)
	expect(events.size() == 1 and boss.snapshot().forecast.x == 1536, "alternate sector without more adds")
	expect(boss.hit(392,8,events) == 12, "last boosted impact")
	expect(boss.hit(393,8,events) == 8, "ordinary damage after 150 ticks")
	events.clear()
	boss.begin_tick(407,events)
	expect(boss.hit(407,999,events) == 312, "final direct impact")
	boss.step(407,PLAYER,ACTOR,false,events)
	expect(events.size() == 2 and events.back().kind == "defeat", "defeat beats pending attack")
	expect(not boss.snapshot().forecast and not boss.snapshot().vulnerableUntil, "clear hazards")
	advance(800)
	expect(not events, "no post-defeat events")
	return true
