extends "./attempt.gd"
## R4-Tactics A05/08/09. Observe accepted inputs during the final Warden disk.
## Supply the normal attempt arguments and the archived terminal tick and disk ID.
## Never select a route, target, input or active policy from the measurements.
const ROLES := preload("res://roles.gd")
var final_tick := 0
var forecast := ""
var frames := []
var commands := HashingContext.new()
var accepted := {}


func capture(input: Dictionary, decision: String):
	commands.update(JSON.stringify([input,decision]).to_utf8_buffer())
	accepted = input


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()!=7 or args[4]!="blackout":
		quit(1)
		return
	branch = args[2]
	specialization = args[3]
	policy = args[4]
	final_tick = args[5].to_int()
	forecast = args[6]
	civic = true
	if not route.operation("standard",args[0],args[1],"normal",false,true):
		quit(1)
		return
	plan()
	trace.start(HashingContext.HASH_SHA256)
	commands.start(HashingContext.HASH_SHA256)
	route.accepted.connect(capture)
	var first: int = final_tick-ROLES.PROFILES.relayWarden.windup
	for _step in MAX_TICKS+7:
		if route.complete() or route.clock()>=final_tick:
			break
		var prev := route.state
		var leg: String = path[0][2]
		if not advance():
			quit(1)
			return
		if route.events:
			trace.update(JSON.stringify(route.events).to_utf8_buffer())
		var s := route.state
		if s.tick<first or s.tick==prev.tick:
			continue
		var simultaneous := []
		var witnessed := false
		for f in s.pulse.forecasts:
			if f.id==forecast and f.kind=="relayWarden" and f.hitTick==final_tick:
				witnessed = true
			elif not f.get("spent",false) and f.surface==s.player.surface:
				simultaneous.append(f.kind)
		var node_actions := []
		for e in route.events:
			if e.eventType in ["nodeHit","nodeSuppressed","nodeDestroyed"]:
				node_actions.append([e.eventType,e.primaryId])
		frames.append({"tick":s.tick,"leg":leg,"warned":witnessed,
			"other":simultaneous,"hp":s.pulse.hp,"surface":s.player.surface,
			"x":s.player.x,"z":s.player.z,"dodgeCooldown":s.player.cooldownTicks,
			"targetBefore":prev.nodes.targetId,"targetAfter":s.nodes.targetId,
			"interact":accepted.interact,"cycle":accepted.targetCycle,"dodge":accepted.dodge,
			"nodeActions":node_actions,"hold":s.nodes.holdTicks,
			"boss":s.get("daemon",{}).get("status","")=="active" or s.get("moderate",{}).get("status","")=="active",
			"exitOpen":not s.extraction.routes.is_empty()})
	var state := route.state
	if state.terminal!="death" or state.tick!=final_tick or state.pulse.lastDamage.id!=forecast or state.pulse.lastDamage.kind!="relayWarden":
		quit(1)
		return
	if frames.size()!=final_tick-first+1 or not frames.slice(0,-1).all(func(row): return row.warned):
		quit(1)
		return
	var record := {"eventDigest":trace.finish().hex_encode(),"stateDigest":route.kernel.digest(),
		"commandDigest":commands.finish().hex_encode(),"lastDamage":state.pulse.lastDamage,"target":path[0],
		"surface":state.player.surface,"ticks":state.tick,"frames":frames}
	print("WARDEN ",JSON.stringify(record))
	quit()