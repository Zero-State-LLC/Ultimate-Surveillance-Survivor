extends SceneTree
## U-12 / A03 A05 A09. Controlled combat setup, assertions on step results.
## Full contract travel and build acquisition are covered separately in run.gd.
const Route := preload("res://route.gd")
const IDLE := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
var failures := 0


func expect(ok: bool, why: String):
	if not ok:
		printerr("FAIL ",why)
		failures += 1


func command(tick: int) -> Dictionary:
	var frame := IDLE.duplicate()
	frame["tick"] = tick
	return frame


func fight(tie: bool, crossing := false) -> bool:
	var route := Route.new()
	if not route.daemon("20261212","civicPulse","normal"):
		return false
	var k := route.kernel
	# Start at Grid Junction with a partially damaged Camera and one perk remaining.
	k._contracts._state.core = "done"
	k._state.contracts = k._contracts.snapshot()
	k._choices._state.merge({"branch":"ghostStep","specialization":"longFade",
		"perks":["quickRecovery"],"milestones":1},true)
	k._state.build = k._choices.snapshot()
	k._nodes._state.nodes[0].integrity = 2
	var live := k._arsenal.live()
	live.enemies.clear()
	# An Informant warns at 183, strikes at 207. Fire one tick earlier for cleanup.
	live.ready = 207 if tie else 206
	live.hp = 1
	var p: Dictionary = k._movement._state.player
	var relay: Dictionary = k._boss.relay
	p.surface = relay.surface
	p.y = relay.y
	p.x = relay.x + 1024
	p.z = relay.z - 1024
	k._contact._state.merge({"exposure":830 if crossing else 898,"detection":"hunted"},true)
	var result := k.step(command(1))
	if not result.ok:
		return false
	if not crossing:
		expect(result.snapshot.contact.detection == "lockdown","Camera contact latched Lockdown")
	p.x = relay.x - 80
	p.z = relay.z
	k._boss.model._state.merge({"phase":3,"hp":1},true)
	for tick in range(2,live.ready):
		if tick == 183:
			# Move the actual summoned Informant into range of its arc.
			var add: Dictionary = live.enemies.back()
			if not add.get("summoned",false):
				return false
			add.x = p.x - 400
			add.z = p.z
		result = k.step(command(tick))
		if not result.ok:
			return false
	var before: Dictionary = result.snapshot
	expect(before.daemon.relayOpen and not before.daemon.forecast.is_empty(),"active Daemon warning")
	expect(before.pulse.forecasts.any(func(f): return f.kind == "autonomousInformant" and f.hitTick == 207),"pending arc")
	expect(before.contact.detection == ("tracked" if crossing else "lockdown"),"starting detection")
	if crossing:
		expect(before.contact.exposure == 400,"next clear tick would cross into Observed")
	result = k.step(command(before.tick+1))
	if not result.ok:
		return false
	var s: Dictionary = result.snapshot
	var kinds: Array = result.events.map(func(e): return e.eventType)
	expect(s.daemon.hp == 0 and kinds.count("defeated") == 1,"lethal Daemon impact")
	if tie:
		expect(s.terminal == "death" and s.pulse.hp == 0 and s.pulse.lastDamage.tick == s.tick,"simultaneous death")
		expect(kinds.count("death") == 1 and kinds.count("studyEnded") == 1,"single terminal")
		expect("daemon" not in s.gates and s.contact.detection == "lockdown","death retains gate and latch")
		expect(not s.build.pending and not s.checkpoint.queue,"no reward")
		expect("courtUnlocked" not in kinds and "choiceOffered" not in kinds,"no victory events")
		var digest := k.digest()
		expect(k.step(command(s.tick+1)) == {"ok":false,"error":"Terminal"} and k.digest() == digest,"terminal frozen")
		return true
	expect(not s.terminal and s.pulse.hp == 1 and s.daemon.status == "defeated","surviving victory")
	expect("daemon" in s.gates and kinds.count("courtUnlocked") == 1,"Court opens once")
	expect(s.build.pending == "perk" and kinds.count("choiceOffered") == 1,"one perk offer")
	expect(s.pulse.enemies.is_empty() and kinds.count("withdrawn") == 1,"summoned Informant withdrawn")
	expect(s.pulse.forecasts.is_empty() and not s.daemon.forecast and not s.daemon.relayOpen,"both hazards cleared")
	expect(not s.director.pending and s.director.respiteUntil == s.tick+120,"protected respite")
	expect(s.contact.detection == "hunted" and s.contact.exposure == 700,"release to 700")
	expect(s.nodes.nodes[0].integrity == 2 and s.contact.cameras[0].integrity == 2,"Camera integrity retained")
	var changes: Array = result.events.filter(func(e): return e.eventType == "detectionChanged")
	expect(changes.size() == 1 and changes[0].payload == {
		"from":"tracked" if crossing else "lockdown","to":"hunted","exposure":700},"single final detection change")
	var pick := command(s.tick+1)
	pick.choiceId = s.build.options.front()
	result = k.step(pick)
	if not result.ok or result.snapshot.tick != s.tick:
		return false
	result = k.step(command(s.tick+1))
	if not result.ok:
		return false
	expect(not result.snapshot.terminal and result.snapshot.pulse.hp == 1,"withdrawn arc cannot strike after choice")
	expect(result.snapshot.contact.detection == "hunted","release persists after choice")
	expect(not result.events.any(func(e): return e.eventType in ["courtUnlocked","choiceOffered"]),"no duplicate victory")
	return true


func _initialize():
	expect(fight(true) == true,"death tie completed")
	expect(fight(false) == true,"cleanup completed")
	expect(fight(false,true) == true,"threshold crossing completed")
	if not failures:
		print("DAEMON_TIES_OK")
	quit(int(failures > 0))
