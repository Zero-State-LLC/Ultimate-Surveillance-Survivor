extends "attempt.gd"
## #30 A08/A09. Observe the existing driver's pre-command snapshots and accepted events.
const HOLD := 30

func too_late(remaining: int, held: int) -> bool:
	return remaining + held < HOLD

func _initialize():
	# Impact resolves after an eligible final hold tick, including an exact tie.
	if too_late(30,0) or not too_late(29,0) or too_late(1,29) or not too_late(1,28):
		printerr("FAIL relay deadline")
		quit(1)
		return
	stats.relay = {"warnings":0, "open":0, "freshLate":0, "late":0, "inRangeLate":0,
		"holdSaved":0, "overlap":0, "lateOverlap":0, "damageReset":0, "interrupt":0, "windows":0,
		"inRingLate":0, "inRing":0, "lateAfterDamage":0}
	super._initialize()


func measure(previous: Dictionary):
	super.measure(previous)
	if previous.tick == route.state.tick:
		return
	var boss: Dictionary = previous.get("daemon", {})
	if boss.get("status") != "active" or not boss.forecast:
		return
	var report: Dictionary = stats.relay
	report.warnings += 1
	if not boss.relayOpen:
		return
	report.open += 1
	var remaining: int = boss.forecast.dueTick - previous.tick
	if remaining == 60:
		report.windows += 1
	var late := too_late(remaining, boss.hold)
	if too_late(remaining, 0):
		report.freshLate += 1
		if not late:
			report.holdSaved += 1
	if late:
		report.late += 1
		if in_reach(previous.player, boss.relay):
			report.inRangeLate += 1
	var ring: Dictionary = boss.forecast
	var x: int = previous.player.x - ring.x
	var z: int = previous.player.z - ring.z
	var distance := x*x + z*z
	if previous.player.surface == ring.surface and distance >= ring.innerRadius*ring.innerRadius and distance <= ring.radius*ring.radius:
		report.inRing += 1
		if late:
			report.inRingLate += 1
	for f in previous.pulse.forecasts:
		if f.kind != "improperSearchDaemon" and not f.get("spent", false) and f.surface == previous.player.surface:
			report.overlap += 1
			if late:
				report.lateOverlap += 1
			break
	var now := route.state
	if boss.hold > 0 and now.daemon.relayOpen and now.daemon.hold == 0 and in_reach(now.player, boss.relay):
		if now.pulse.lastDamage.get("tick", -1) == now.tick:
			report.damageReset += 1
			if too_late(remaining-1, 0):
				report.lateAfterDamage += 1
	for event in route.events:
		if event.eventType == "daemonVulnerable" and event.payload.fact.reason == "interrupt":
			report.interrupt += 1


func in_reach(player: Dictionary, relay: Dictionary) -> bool:
	var dx: int = player.x - relay.x
	var dz: int = player.z - relay.z
	return player.surface == relay.surface and dx * dx + dz * dz <= 512 * 512
