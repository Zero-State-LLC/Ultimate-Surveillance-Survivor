extends SceneTree
## U-13 / A05 A09 A12. Seed the Court, then observe only accepted steps.
const Route := preload("res://route.gd")
var failures := 0


func expect(ok: bool, why: String):
	if not ok:
		printerr("FAIL ",why)
		failures += 1


func command(tick: int) -> Dictionary:
	return {"tick":tick,"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}


func court(mutated := false):
	var route := Route.new()
	if not route.has_method("moderate") or not route.call("moderate","20261212","civicPulse","normal"):
		return null
	var k := route.kernel
	if mutated:
		for wall in route.world.recipe.solids:
			if wall.id == "56":
				wall.merge({"x0":32700,"x1":32740,"z0":-100,"z1":100},true)
	k._contracts._state.core = "done"
	k._state.contracts = k._contracts.snapshot()
	k._movement.unlock("daemon")
	k._state.gates = k._movement.snapshot().gates
	k._boss = k._court
	k._arsenal.tribunal = k._court
	k._director.reserve_boss(k._court.relay.surface)
	k._arsenal.live().enemies.clear()
	var p: Dictionary = k._movement._state.player
	var slot: Dictionary = k._court.relay
	p.surface = slot.surface
	p.y = slot.y
	p.x = slot.x - 80
	p.z = slot.z
	return k


func fight(tie: bool) -> bool:
	var k = court()
	if not k:
		return false
	k._court.model._state.merge({"phase":3,"hp":1},true)
	k._director._state.ready = 1
	k._contact._state.merge({"exposure":900,"detection":"lockdown","clearTicks":60},true)
	var live: Dictionary = k._arsenal.live()
	live.hp = 1
	# One summoned Informant commits a real arc at 1, due at 25.
	var point: Dictionary = k._movement._state.player.duplicate()
	point.x -= 400
	k._director._post(live,point,"autonomousInformant",1)
	var add: Dictionary = live.enemies.back()
	add.summoned = true
	k._director._accept(add,k._movement._state.player,0,0)
	var fire := 25 if tie else 24
	live.ready = fire
	var result: Dictionary
	for tick in range(1,fire):
		result = k.step(command(tick))
		if not result.ok:
			return false
	var before: Dictionary = result.snapshot
	expect(before.pulse.forecasts.any(func(f): return f.kind == "autonomousInformant" and f.hitTick == 25),"pending arc")
	expect(before.moderate.forecast.size() > 0,"pending Court warning")
	expect(before.director.pending.get("summoned",false),"pending Court arrival")
	result = k.step(command(fire))
	if not result.ok:
		return false
	var s: Dictionary = result.snapshot
	var kinds: Array = result.events.map(func(e): return e.eventType)
	expect(s.moderate.hp == 0 and kinds.count("defeated") == 1,"lethal Moderate hit")
	expect(s.contact.detection == "lockdown" and s.contact.exposure == before.contact.exposure-3,"Court latch survives recovery")
	expect("detectionChanged" not in kinds and "courtUnlocked" not in kinds and "choiceOffered" not in kinds,"no second Daemon release or perk")
	if tie:
		expect(s.terminal == "death" and s.pulse.hp == 0 and s.pulse.lastDamage.tick == fire,"simultaneous death")
		expect(kinds.count("death") == 1 and kinds.count("studyEnded") == 1,"one terminal")
		expect("moderate" not in s.gates and "extractionArmed" not in kinds,"death blocks Extraction")
		var digest: String = k.digest()
		expect(k.step(command(fire+1)) == {"ok":false,"error":"Terminal"} and k.digest() == digest,"terminal frozen")
		return true
	expect(not s.terminal and s.pulse.hp == 1 and s.moderate.status == "defeated","surviving victory")
	expect("moderate" in s.gates and kinds.count("extractionArmed") == 1,"Extraction armed once")
	expect(s.pulse.enemies.is_empty() and kinds.count("withdrawn") == 1,"summoned Informant withdrawn")
	expect(s.pulse.forecasts.is_empty() and not s.moderate.forecast,"both hazards cleared")
	expect(kinds.count("arrivalCancelled") == 1,"pending arrival cancelled")
	expect(not s.director.pending and s.director.respiteUntil == fire+120,"protected respite")
	result = k.step(command(fire+1))
	if not result.ok:
		return false
	expect(not result.snapshot.terminal and result.snapshot.pulse.hp == 1,"withdrawn arc cannot strike")
	expect(result.snapshot.contact.detection == "lockdown","Lockdown persists after victory")
	expect(not result.events.any(func(e): return e.eventType == "extractionArmed"),"no repeat victory")
	return true


func policy() -> bool:
	var k = court()
	if not k:
		return false
	k._court.model._state.merge({"phase":2,"hp":600,"policy":"safety","changeTick":61},true)
	k._arsenal.live().ready = 100
	var result: Dictionary
	for tick in range(1,60):
		result = k.step(command(tick))
		if not result.ok:
			return false
		if tick == 1:
			expect(result.snapshot.moderate.nextPolicy == "liberties" and result.events.any(
				func(e): return e.eventType == "moderatePolicyWarning" and e.payload.fact.changeTick == 61),"policy warning at T-60")
	# Put the player in a single Camera field with open ground for pursuit.
	var p: Dictionary = k._movement._state.player
	var origin: int = result.snapshot.pulse.enemies.front().x
	p.x = origin + 12*256
	p.z -= 4*256
	result = k.step(command(60))
	if not result.ok:
		return false
	var safety: Dictionary = result.snapshot
	expect(safety.moderate.policy == "safety" and safety.contact.exposure == 2,"safety sensing until T-1")
	var x: int = safety.pulse.enemies.front().x
	expect(x-origin == 7,"safety pursuit until T-1")
	result = k.step(command(61))
	if not result.ok:
		return false
	var liberties: Dictionary = result.snapshot
	expect(liberties.moderate.policy == "liberties" and result.events.any(
		func(e): return e.eventType == "moderatePolicy" and e.payload.fact.policy == "liberties"),"policy takes effect at T")
	expect(liberties.contact.exposure == 3,"liberties halves direct Exposure gain at T")
	expect(liberties.pulse.enemies.front().x-x == 14,"faster pursuit at T with carried distance")
	return true


func _initialize():
	var original = court()
	var changed = court(true)
	expect(original.step(command(1)) == changed.step(command(1)),"renderer cannot move Court walls")
	for hp in [351,370]:
		var k=court()
		k._court.model._state.merge({"phase":2,"hp":hp,"policy":"safety","changeTick":61},true)
		k._arsenal.live().ready=61
		for tick in range(1,61):
			k.step(command(tick))
		var p=k._movement._state.player
		p.x+=12*256
		p.z-=4*256
		k._court.actor.x=p.x+96
		k._court.actor.z=p.z
		var result=k.step(command(61))
		expect(result.snapshot.contact.exposure == 1,"Liberties applies even on a simultaneous phase break")

	expect(policy() == true,"Court policy completed")
	expect(fight(true) == true,"Court death tie completed")
	expect(fight(false) == true,"Court cleanup completed")
	if not failures:
		print("MODERATE_TIES_OK")
	quit(int(failures > 0))
