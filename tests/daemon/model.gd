extends SceneTree
## U-12 / A05, A09, A12. Public Daemon model, before encounter damage and gate resolution.
var boss
var failures := 0
var events := []


func expect(ok: bool, why: String):
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func _initialize():
	if not ResourceLoader.exists("res://daemon.gd"):
		printerr("FAIL missing Daemon model")
		quit(1)
		return
	boss = load("res://daemon.gd").new()
	expect(thresholds() == true,"thresholds completed")
	expect(rings() == true,"rings completed")
	expect(relay() == true,"relay completed")
	expect(combined() == true,"combined completed")
	if not failures:
		print("DAEMON_MODEL_OK")
	quit(int(failures > 0))


func thresholds():
	boss.reset("normal")
	expect(boss.hit(7001,999,events) == 195,"first boundary")
	expect(events[0] == {"kind":"hit","attempted":999,"applied":195,"hp":455},"report capped hit")
	expect(events[1] == {"kind":"transition","phase":2,"until":7091},"announce transition")
	expect(boss.hit(7001,999,events) == 0,"simultaneous impact cannot skip phase")
	boss.begin_tick(7090,events)
	expect(boss.snapshot().phase == 1 and boss.hit(7090,1,events) == 0,"last protected tick")
	boss.begin_tick(7091,events)
	expect(boss.snapshot().phase == 2 and boss.snapshot().transitionUntil == 0,"phase two active")
	expect(boss.hit(7091,999,events) == 228,"35 percent rounds down")
	boss.begin_tick(7181,events)
	expect(boss.snapshot().phase == 3 and boss.hit(7181,999,events) == 227,"direct defeat")
	expect(events.back().kind == "defeat","defeat announced")
	events.clear()
	expect(boss.hit(7182,999,events) == 0 and events.is_empty(),"no duplicate defeat")
	return true


const ACTOR := {"id":"133","x":0,"y":256,"z":0,"surface":"6"}
const PLAYER := {"x":768,"y":256,"z":0,"surface":"6"}


func advance(tick: int, interrupt := false, player := PLAYER, actor := ACTOR):
	events.clear()
	boss.begin_tick(tick,events)
	boss.step(tick,player,actor,interrupt,events)


func rings():
	if not boss.has_method("step"):
		expect(false,"cannot issue forecasts")
		return false
	for row in [["assist",553,12],["normal",650,16],["hard",813,20]]:
		for probe in [[255,"6",false],[256,"6",true],[1536,"6",true],[1537,"6",false],[768,"7",false]]:
			boss.reset(row[0])
			advance(7001)
			var s: Dictionary = boss.snapshot()
			expect(s.hp == row[1] and not s.relayOpen,"scaled phase one start")
			expect(s.forecast.dueTick == 7061 and events.back().forecast == s.forecast,"full warning")
			s.forecast.x = 3000
			events.back().forecast.x = 3000
			var moved := ACTOR.duplicate()
			moved.x = 4000
			var target := PLAYER.duplicate()
			target.x = probe[0]
			target.surface = probe[1]
			advance(7060,true,target,moved)
			expect(events.is_empty() and boss.snapshot().forecast.x == 0,"immutable locked center")
			advance(7061,true,target,moved)
			expect(events.has({"kind":"pulse","amount":row[2]}) == probe[2],"closed ring on matching surface")
			expect(events.has({"kind":"resolved","hit":probe[2]}),"resolution reported")
			advance(7180)
			expect(events.is_empty() and boss.snapshot().forecast.is_empty(),"full cooldown")
			advance(7181)
			expect(boss.snapshot().forecast.dueTick == 7241,"attack resumes")
	return true


func relay():
	boss.reset("normal")
	advance(1)
	boss.hit(61,195,events)
	boss.step(61,PLAYER,ACTOR,true,events)
	expect(boss.snapshot().forecast.is_empty(),"transition cancels imminent pulse")
	advance(151,true)
	var s: Dictionary = boss.snapshot()
	expect(s.get("relayOpen",false),"new warning cannot be interrupted unseen")
	if not s.get("relayOpen",false):
		return false
	expect(s.forecast.x == 256 and s.forecast.radius == 1024,"left sector")
	advance(211,true)
	expect(events == [{"kind":"vulnerable","until":332,"reason":"interrupt"}],"relay wins due tick")
	expect(not boss.snapshot().relayOpen and boss.snapshot().forecast.is_empty(),"warning cleared")
	expect(boss.hit(212,7,events) == 11,"bonus starts next tick")
	advance(331)
	expect(boss.hit(331,4,events) == 6,"last bonus tick")
	expect(not boss.snapshot().relayOpen and boss.snapshot().forecast.x == 1280,"right sector without second relay")
	advance(332,true)
	expect(boss.hit(332,7,events) == 7,"bonus expires")
	advance(391,true)
	expect(events.has({"kind":"pulse","amount":16}),"spent relay cannot cancel")
	return true


func combined():
	boss.reset("normal")
	boss.hit(1,195,events)
	advance(91)
	advance(92,true)
	expect(boss.hit(93,180,events) == 228,"boosted hit still stops at boundary")
	advance(183)
	expect(boss.snapshot().phase == 3 and not boss.snapshot().vulnerableUntil,"phase clears vulnerability")
	advance(211)
	expect(events.is_empty(),"retain remaining cooldown across transition")
	advance(212)
	expect(events.has({"kind":"summon","count":2}) and boss.snapshot().relayOpen,"summon on wide warning")
	advance(272)
	expect(events.has({"kind":"vulnerable","until":393,"reason":"recovery"}),"phase three recovery")
	expect(boss.hit(273,9,events) == 14,"recovery boosts damage")
	advance(392)
	expect(events.size() == 1 and boss.snapshot().forecast.x == 256,"combine with left sector")
	advance(393,true)
	expect(events.has({"kind":"vulnerable","until":514,"reason":"interrupt"}),"repeatable disruption")
	advance(513)
	expect(events.has({"kind":"summon","count":2}) and boss.snapshot().relayOpen,"wide ring repeats")
	advance(514,true)
	advance(634)
	expect(boss.snapshot().forecast.x == 1280,"right sector")
	events.clear()
	boss.hit(694,999,events)
	boss.step(694,PLAYER,ACTOR,true,events)
	expect(events.size() == 2 and events.back().kind == "defeat","lethal impact precedes pulse")
	expect(boss.snapshot().forecast.is_empty() and not boss.snapshot().relayOpen,"death clears hazard and relay")
	advance(900)
	expect(events.is_empty(),"no post-defeat attacks")
	return true
