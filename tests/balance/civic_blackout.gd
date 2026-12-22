extends "attempt.gd"
## C3 / U-21 (A06, A08–A10, A12). Supplemental Standard Normal routes.
## The public command stream changes only at Phoenix. Keep these six selected
## witnesses separate from the archived 7,200-attempt grid.
var transit := false
var half_leg := 0
var destroyed := {}
var awards := 0
var endings := 0


func plan():
	super.plan()
	if transit:
		# Replace the Phoenix approach and hold. Stay north of the pad, then
		# double back through Plaza and Service before taking the token job.
		path.pop_back()
		path.pop_back()
		path.append_array([[176,-14,"walk"],[176,0,"walk"],[0,0,"walk"],[0,64,"walk"],
			[-64,64,"walk"],[-64,57,"walk"],[-64,64,"walk"],[-56,64,"exit"]])


func advance() -> bool:
	var s := route.state
	var p: Dictionary = s.player
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
	if transit and s.nodes.blackout and path.front()==[-64,64,"walk"] \
			and s.contracts.side=="token" and s.contracts.sideState=="available":
		return route.move(cmd,"accept")
	if p.surface!="27" or s.build.pending:
		return super.advance()
	# At 4.5 m/s, the north approach reaches the centre on hold tick 27.
	# Strafe 23 or 25 ticks to either side (1.725 or 1.875 m) within the 2 m pad.
	if s.extraction.hold and absi(p.z)<=18:
		var leg := posmod(s.extraction.hold-27+half_leg,4*half_leg)
		cmd.moveX = 127 if leg<2*half_leg else -127
		return route.move(cmd)
	# Dodge down the north lane just before a disk lands, with room to stop.
	var dx: int = path.front()[0]*256-p.x
	if p.cooldownTicks<=1 and absi(dx)>1100 and absi(p.z+14*256)<=18:
		for warning in s.pulse.forecasts:
			if warning.surface==p.surface and warning.hitTick-s.tick==5 and warning.shape=="disk":
				cmd.moveX = signi(dx)*127
				cmd.dodge = true
				return route.move(cmd)
	return super.advance()


func measure(previous: Dictionary):
	super.measure(previous)
	for event in route.events:
		match event.eventType:
			"nodeDestroyed":
				if event.payload.kind=="camera":
					destroyed[event.primaryId] = true
			"networkBlackout":
				awards += 1
			"studyEnded":
				endings += 1


func trial(row: Dictionary) -> bool:
	civic = true
	policy = "blackout"
	branch = row.branch
	specialization = row.specialization
	transit = row.exit=="transitExit"
	half_leg = int(row.strafeTicks)
	if not route.operation("standard",row.seed,row.kit,"normal",false,civic):
		return false
	plan()
	trace.start(HashingContext.HASH_SHA256)
	for _frame in MAX_TICKS+7:
		if route.complete() or route.clock()>=MAX_TICKS:
			break
		var previous := route.state
		if not advance():
			return false
		measure(previous)
	var s := route.state
	var events := trace.finish().hex_encode()
	var state := route.kernel.digest()
	print("Observed ",s.terminal," ",s.tick," ",s.pulse.hp," ",s.nodes.destroyedCameras,
		" ",s.extraction.active," ",s.extraction.hold," ",events," ",state)
	return s.identity.rulesetVersion=="uss-rules-003" and s.identity.loadout==row.kit \
		and s.identity.seed==row.seed and s.identity.mode=="standard" and s.identity.difficulty=="normal" \
		and s.build.branch==branch and s.build.specialization==specialization \
		and destroyed.size()==14 and s.nodes.totalCameras==14 and s.nodes.destroyedCameras==14 \
		and s.nodes.blackout and awards==1 and s.contracts.core=="done" \
		and "daemon" in s.gates and "moderate" in s.gates \
		and s.contracts.history==({"token":"complete"} if transit else {}) \
		and s.extraction.active==row.exit and s.extraction.hold==(420 if transit else 300) \
		and s.extraction.won and stats.holdResets==0 and endings==1 and s.terminal=="extracted" \
		and s.tick==row.ticks and s.pulse.hp>0 and s.pulse.hp==row.hp \
		and events==row.events and state==row.state


func _initialize():
	var args := OS.get_cmdline_user_args()
	var file: String = get_script().resource_path.get_basename()+".json"
	var cases = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not cases is Dictionary or args.size()!=2 or args[0]!="--civic-seam" or args[1] not in cases:
		print("FAIL Civic Blackout requires --civic-seam and a recorded case number")
		quit(1)
		return
	var row: Dictionary = cases[args[1]]
	if not trial(row):
		print("FAIL Civic Blackout ",args[1]," tick ",route.state.get("tick"))
		quit(1)
		return
	print("PASS Civic Blackout ",args[1]," ",route.clock()," ",route.state.pulse.hp,
		" ",row.events," ",row.state)
	quit()
