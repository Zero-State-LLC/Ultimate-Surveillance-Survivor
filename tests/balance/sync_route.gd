extends "attempt.gd"
## R4-Tactics A06/A12. Count opportunities in one public Standard attempt.
## Supply seed, kit, branch, specialization and policy, as in balance.py.
## The recorded events and state are checked independently against archived rows.
var shots := {}
var results := {"roots":0,"miss":0,"spentMiss":0,"spent":0,"granted":0,"full":0,
	"lockout":0,"terminal":0,"superseded":0,"crits":0,"groups":0,"eligibleGroups":0,
	"sources":{},"examples":{},"denials":[],"windows":[],"launchContext":{},
	"expired":0,"unspentAtEnd":0}
var ok := true
var net := preload("res://signals.gd").new()
var active := {}
var expired := []
const Director := preload("res://director.gd")


# Neighbor proxy at the preceding settled snapshot, before movement and AI.
# Separate from actual hits. Use the same group radius for all four weapons,
# recording both the 3 m and 4 m neighborhoods without predicting a bounce.
func launch_context(s: Dictionary, id: String):
	var actors: Array = s.pulse.enemies
	var origin := {}
	for e in actors:
		if e.id==id:
			origin = e
			break
	var counts: Dictionary = results.launchContext
	if not origin:
		counts.newTarget = counts.get("newTarget",0)+1
		return
	for radius in [3,4]:
		var n := 0
		for e in actors:
			if e.id==id or not e.aware or e.surface!=origin.surface:
				continue
			var dx: int = e.x-origin.x
			var dz: int = e.z-origin.z
			if dx*dx+dz*dz<=radius*radius*65536 and Director.visible(origin,e,route.world.recipe.solids):
				n += 1
		var key := "%dm_%d"%[radius,mini(2,n)]
		counts[key] = counts.get(key,0)+1


func observe_slot(previous: Dictionary):
	var s := route.state
	var ended := {}
	if active and s.tick>active.expires:
		active.result = "expired"
		results.expired += 1
		ended = active
		expired.append(active)
		active = {}
	if active:
		if s.pulse.targetId:
			active.targetTicks += 1
		if previous.pulse.ready<=s.tick:
			active.readyTicks += 1
	if route.events or ended:
		inspect_events(previous)
	if ended and not s.pulse.sync:
		ended.notice = net.captions().payoff
		ok = ok and ended.notice=="Sync expired"
	if s.terminal and active:
		active.result = "end"
		results.unspentAtEnd += 1
		active = {}


func inspect_events(previous: Dictionary):
	var s := route.state
	var kit: String = s.identity.loadout
	var counter := ""
	var context := ""
	var feat := ""
	var credited := ""
	var spent := false
	var landed := {}
	net.present(s,route.events,false,false)
	for e in route.events:
		var a: Dictionary = e.payload
		match e.eventType:
			"launch":
				if e.primaryId==s.player.id:
					shots[a.id] = a.sync
					results.roots += 1
					launch_context(previous,e.secondaryId)
					for window in expired:
						window.nextLaunch = s.tick
					expired.clear()
			"syncGranted":
				credited = a.kind
				ok = ok and not active
				active = {"source":credited,"grant":s.tick,"expires":s.pulse.syncUntil,
					"targetTicks":0,"readyTicks":0}
				active.cue = net.captions().payoff
				ok = ok and "3.0 s" in active.cue and "Sync" in active.cue
				results.windows.append(active)
				results.granted += 1
				results.sources[credited] = results.sources.get(credited,0)+1
				if not results.examples.has(credited):
					results.examples[credited] = {"tick":s.tick,"notice":net.captions().payoff}
					ok = ok and "Sync" in results.examples[credited].notice
			"syncSpent":
				spent = true
				results.spent += 1
				ok = ok and not active.is_empty()
				active.result = "spent"
				active.shotAt = s.tick
				active.notice = net.captions().payoff
				ok = ok and ("spent" in active.notice or "missed" in active.notice)
				active = {}
			"miss":
				if e.primaryId==s.player.id and shots.has(a.id):
					results.miss += 1
					results.spentMiss += int(shots[a.id])
			"damage":
				if e.primaryId==s.player.id and shots.has(a.id) and a.amount>0:
					if not landed.has(a.id):
						landed[a.id] = {}
					landed[a.id][e.secondaryId] = true
					if a.focus:
						results.crits += 1
						if not a.sync:
							feat = "focus"
			"primed":
				if a.kind=="contactBreak" or s.pulse.evaded:
					context = "contactBreak" if a.kind=="contactBreak" else "evasion"
			"nodeSuppressed":
				if kit=="arcLoom" and a.kind=="relay":
					context = "relayDisable"
			"nodeHit":
				if s.build.branch=="ricochetPulse":
					counter = "ricochetPulse"
			"countermeasureFeat":
				if not counter:
					counter = a.kind
	for id in landed:
		if landed[id].size()>=3:
			results.groups += 1
			if not shots[id] and kit in ["chorus","arcLoom"]:
				results.eligibleGroups += 1
				feat = "distinctHits"
	# Classify only evidence reaching settlement. A held slot takes precedence
	# when the cooldown is also active. Earlier eligibility filters are separate.
	var candidates := [counter,context,feat].filter(func(x): return x!="")
	if not candidates:
		ok = ok and not credited
		return
	results.superseded += candidates.size()-1
	var cause := ""
	if s.terminal:
		cause = "terminal"
	elif previous.pulse.sync and not spent and s.tick<=previous.pulse.syncUntil:
		cause = "full"
	elif s.tick<previous.pulse.grantReady:
		cause = "lockout"
	if cause:
		results[cause] += 1
		results.denials.append([s.tick,candidates[0],cause])
		ok = ok and not credited
	elif credited!=candidates[0]:
		print("FAIL trigger reconstruction ",s.tick," ",candidates," ",credited)
		ok = false


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()!=5:
		quit(1)
		return
	civic = true
	policy = args[4]
	branch = args[2]
	specialization = args[3]
	if specialization not in Choices.PATHS.get(branch,[]) or not route.operation("standard",args[0],args[1],"normal",false,true):
		quit(1)
		return
	net.compact = true
	net.present(route.state,[],false,false)
	plan()
	trace.start(HashingContext.HASH_SHA256)
	for _frame in MAX_TICKS+7:
		if route.complete() or route.clock()>=MAX_TICKS:
			break
		var before := route.state
		if not advance():
			ok = false
			break
		measure(before)
		if before.tick!=route.clock():
			observe_slot(before)
	net.free()
	var s := route.state
	results.merge({"kit":args[1],"seed":args[0],"wanted":[branch,specialization],
		"actual":[s.build.branch,s.build.specialization],"policy":policy,"outcome":s.terminal,"ticks":s.tick,
		"milestones":levels,
		"stateDigest":route.kernel.digest(),"eventDigest":trace.finish().hex_encode()})
	ok = ok and route.complete() and results.spent==stats.syncSpent
	ok = ok and results.granted==results.spent+results.expired+results.unspentAtEnd
	print("SYNC " if ok else "FAIL R4 Sync route ",JSON.stringify(results))
	quit(0 if ok else 1)
