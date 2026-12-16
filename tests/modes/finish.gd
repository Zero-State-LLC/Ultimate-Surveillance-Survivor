extends SceneTree
## U-17. Play twice through the public route, on a single instance across retry.
const Calendar := preload("res://calendar.gd")
const Departure := preload("res://departure.gd")
const SHORTCUT := [[106,1,0],[346,0,0],[1199,1,0],[2199,0,0],[3052,1,0],
	[3132,0,1],[3392,0,0],[3472,0,-1],[3579,1,0]]
const GRAPH := ["cache","pulse","disrupt","daemonEngaged","daemonPhase2","daemonPhase3",
	"courtUnlocked","moderateEngaged","moderatePhase2","moderatePhase3","extractionArmed","studyEnded"]
var route := preload("res://route.gd").new()


func advance(tape,mode: String) -> bool:
	var s := route.state
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	if s.build.pending:
		for pick in ["signalJammer","deadAir","vitality","heal","kineticCadence","quickRecovery",s.build.options.front()]:
			if pick in s.build.options:
				cmd.choiceId = pick
				return route.move(cmd)
	if mode!="quick":
		return tape.advance(route,"phoenixSteps")
	if "moderate" in s.gates:
		if absi(s.player.z)>18:
			cmd.moveZ = -signi(s.player.z)*127
		elif s.player.x<192*256-20:
			cmd.moveX = 127
	elif "daemon" in s.gates:
		return tape.journey.appeal.advance(route)
	else:
		# Use Residential's direct link to Civic Plaza. Skip all optional jobs.
		var tick := route.clock()+1
		for leg in SHORTCUT:
			if tick<=leg[0]:
				cmd.moveX = leg[1]*127
				cmd.moveZ = leg[2]*127
				break
		cmd.interact = (tick>3052 and tick<=3392) or s.get("daemon",{}).get("relayOpen",false)
	return route.move(cmd)


func play(mode: String) -> Dictionary:
	var seed := Calendar.seed("2026-12-13") if mode=="daily" else "20261212"
	var difficulty := "normal" if mode=="daily" else "assist"
	if not route.operation(mode,seed,"chorus",difficulty):
		return {}
	var id: Dictionary = route.state.identity
	if id.mode!=mode or id.loadout!="chorus" or id.seed!=seed or id.difficulty!=difficulty or route.clock()!=0:
		return {}
	var tape := Departure.new()
	var graph := []
	var choices := []
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	# A pick consumes an input but no simulation tick. Bound both.
	for _frame in 15000:
		if route.complete():
			break
		if not advance(tape,mode):
			return {}
		if not route.events:
			continue
		trace.update(JSON.stringify(route.events).to_utf8_buffer())
		for event in route.events:
			match event.eventType:
				"coreComplete":
					graph.append(event.payload.objective)
				"daemonPhase","moderatePhase":
					graph.append(event.eventType+str(event.payload.fact.phase))
				"daemonEngaged","moderateEngaged","courtUnlocked","extractionArmed","studyEnded":
					graph.append(event.eventType)
				"choicePicked":
					choices.append(event.payload.id)
	var s := route.state
	print(mode," ",seed," ",route.clock()," hp ",s.pulse.hp," ",s.terminal," ",graph," ",choices)
	if graph!=GRAPH:
		return {}
	var history := {} if mode=="quick" else {"token":"complete","rescue":"complete","restore":"complete"}
	if s.contracts.history!=history or s.extraction.routes.size()!=(1 if mode=="quick" else 3):
		return {}
	if s.terminal!="extracted" or not s.extraction.won or s.extraction.active!="phoenixSteps" or s.pulse.hp<=0:
		return {}
	if s.daemon.status!="defeated" or s.moderate.status!="defeated" or s.checkpoint.queue or s.build.pending:
		return {}
	if s.build.branch!="signalJammer" or s.build.specialization!="deadAir" or s.build.milestones!=(1 if mode=="quick" else 2):
		return {}
	return {"tick":s.tick,"hp":s.pulse.hp,"choices":choices,"digest":route.kernel.digest(),
		"events":trace.finish().hex_encode()}


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or args[0] not in ["quick","standard","daily"]:
		quit(1)
		return
	var mode := args[0]
	var first := play(mode)
	if not first or play(mode)!=first:
		print("FAIL mode finish ",mode," ",route.state.get("tick")," ",route.state.get("player")," ",route.state.get("build"))
		quit(1)
		return
	print("PASS mode finish ",mode," ",first)
	quit()
