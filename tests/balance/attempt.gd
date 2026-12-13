extends SceneTree
## U-21. Standard Normal. Every step, including optional work and picks,
## goes through the public route. Only the steering plan and metrics are local.
const Route := preload("res://route.gd")
const Choices := preload("res://choices.gd")
const MAX_TICKS := 64800 # 18 minutes. Record unfinished attempts separately.
var route := Route.new()
var path := []
var policy: String
var branch: String
var specialization: String
var picks := []
var levels := {}
var trace := HashingContext.new()
var stats := {"damageTaken":0,"damageDealt":0,"peakExposure":0,"lostContact":0,"interruptions":0,
	"dodges":0,"syncSpent":0,"stalls":0,"contacts":0,"holdResets":0}


func cameras(x: int, z: int):
	if policy=="blackout":
		path.append_array([[x,z-14,"walk"],[x-15,z-14,"destroy"],[x+15,z-14,"destroy"],
			[x,z-14,"walk"],[x,z,"walk"]])


func plan():
	path.append([-64,0,"cache"])
	cameras(-64,0)
	path.append([-64,64,"walk"])
	cameras(-64,64)
	path.append([0,64,"walk"])
	cameras(0,64)
	path.append([0,0,"pulse"])
	cameras(0,0)
	if policy=="jobs":
		path.append_array([[-8,0,"rescue"],[0,0,"walk"],[0,64,"walk"],[-8,64,"walk"],
			[0,64,"restore"],[0,57,"walk"],[0,0,"walk"]])
	path.append([64,0,"walk"])
	cameras(64,0)
	path.append_array([[64,6,"disrupt"],[64,0,"walk"],[72,0,"daemon"],[128,0,"moderate"]])
	cameras(128,0)
	if policy=="jobs":
		path.append_array([[0,0,"walk"],[0,64,"walk"],[8,64,"exit"]])
	else:
		# Visit both cameras from north of the Phoenix pad before extracting.
		if policy=="blackout":
			path.append_array([[176,0,"walk"],[176,-14,"walk"],[192,-14,"walk"]])
			cameras(192,0)
		path.append([192,0,"exit"])


func choice(s: Dictionary, cmd: Dictionary) -> bool:
	var offer: Dictionary = s.build
	match offer.pending:
		"branch": cmd.choiceId = branch
		"specialization": cmd.choiceId = specialization
		_:
			for id in ["vitality","heal","kineticCadence","quickRecovery",offer.options.front()]:
				if id in offer.options:
					cmd.choiceId = id
					break
	return cmd.choiceId in offer.options and route.move(cmd)


func evade(s: Dictionary, cmd: Dictionary):
	if s.player.cooldownTicks>1:
		return
	for warning in s.pulse.forecasts:
		if warning.surface==s.player.surface and warning.hitTick-s.tick==5:
			cmd.moveX = 0
			cmd.moveZ = -127 if s.player.z>0 else 127
			cmd.dodge = true
			return


func advance() -> bool:
	var s := route.state
	var p: Dictionary = s.player
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	if s.build.pending:
		return choice(s,cmd)
	var job: Dictionary = s.contracts
	var decision := ""
	if policy=="jobs" and job.sideState=="available":
		if (job.side=="token" and job.core=="pulse") or (job.side==path[0][2] and job.side!=""):
			decision = "accept"
	var goal: Array = path[0]
	var action: String = goal[2]
	var dx: int = goal[0]*256-p.x
	var dz: int = goal[1]*256-p.z
	if absi(dx)>16:
		cmd.moveX = signi(dx)*127
	elif absi(dz)>16:
		cmd.moveZ = signi(dz)*127
	else:
		match action:
			"walk","rescue","restore":
				path.pop_front()
			"cache","pulse","disrupt":
				if job.core!=action:
					path.pop_front()
				elif action=="disrupt":
					cmd.interact = true
			"destroy":
				if s.nodes.targetId:
					cmd.interact = true
					cmd.targetCycle = true
				else:
					path.pop_front()
			"daemon","moderate":
				if action in s.gates:
					path.pop_front()
	# Sidestep forecasts during waves and bosses, keeping the steering
	# waypoint until the encounter resolves.
	if action in ["pulse","daemon","moderate"] and absi(dx)<512:
		evade(s,cmd)
	if action=="daemon" and s.get("daemon",{}).get("relayOpen",false):
		cmd.interact = true
	return route.move(cmd,decision)


func measure(previous: Dictionary):
	var s := route.state
	stats.peakExposure = maxi(stats.peakExposure,s.contact.exposure)
	if s.extraction.hold<previous.extraction.hold:
		stats.holdResets += 1
	if not route.events:
		return
	trace.update(JSON.stringify(route.events).to_utf8_buffer())
	for event in route.events:
		match event.eventType:
			"coreComplete": levels[event.payload.objective] = s.tick
			"courtUnlocked","extractionArmed","networkBlackout": levels[event.eventType] = s.tick
			"choicePicked": picks.append(event.payload.id)
			"damage":
				if event.secondaryId==s.player.id:
					stats.damageTaken += event.payload.amount
				else:
					stats.damageDealt += event.payload.amount
			"cameraContact":
				if event.payload.contact:
					stats.contacts += 1
				else:
					stats.lostContact += 1
			"blocked": stats.stalls += 1
			"interrupted": stats.interruptions += 1
			"daemonVulnerable":
				if event.payload.fact.reason=="interrupt":
					stats.interruptions += 1
			"dodgeStarted": stats.dodges += 1
			"syncSpent": stats.syncSpent += 1


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()!=5:
		quit(1)
		return
	policy = args[4]
	branch = args[2]
	specialization = args[3]
	if policy not in ["quiet","jobs","blackout"] or specialization not in Choices.PATHS.get(branch,[]) or not route.operation("standard",args[0],args[1],"normal"):
		quit(1)
		return
	plan()
	trace.start(HashingContext.HASH_SHA256)
	for _frame in MAX_TICKS+7:
		if route.complete() or route.clock()>=MAX_TICKS:
			break
		var previous := route.state
		if not advance():
			print("Rejected input at ",route.clock()," ",path[0]," ",previous.build.pending)
			quit(1)
			return
		measure(previous)
	var s := route.state
	var result := {"policy":policy,"identity":s.identity,"wanted":[branch,specialization],
		"actual":[s.build.branch,s.build.specialization],"choices":picks,"milestones":levels,
		"outcome":s.terminal if route.complete() else "timeout","ticks":s.tick,"hp":s.pulse.hp,
		"target":path[0],"surface":s.player.surface,"cameraKills":s.nodes.destroyedCameras,
		"cameraTotal":s.nodes.totalCameras,"blackout":s.nodes.blackout,"side":s.contracts.history,
		"exit":s.extraction.active,"exposure":s.contact.exposure,"lastDamage":s.pulse.lastDamage,
		"stateDigest":route.kernel.digest(),"eventDigest":trace.finish().hex_encode()}
	result.merge(stats)
	print("ATTEMPT ",JSON.stringify(result))
	quit()
