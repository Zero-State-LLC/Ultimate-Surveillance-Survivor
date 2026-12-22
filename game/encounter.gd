extends RefCounted
## Shared practice and extraction kernel. Only complete operations admit Quick and Daily.
const Movement := preload("res://movement.gd")
const Contact := preload("res://contact.gd")
const Pulse := preload("res://pulse.gd")
const Arsenal := preload("res://arsenal.gd")
const Director := preload("res://director.gd")
const Roles := preload("res://roles.gd")
const Choices := preload("res://choices.gd")
const Contracts := preload("res://contracts.gd")
const Extraction := preload("res://extraction.gd")
const Density := preload("res://density.gd")
var _exit: Extraction
var _density := false
var _density_scale := 100
const Tribunal := preload("res://tribunal.gd")
var _court: Tribunal
var _boss: Tribunal
var _contracts: Contracts
var _choices: Choices
var _director: Director
var _roles: Roles
var _arsenal: Arsenal
const STUDY := "residential-trace-002"

const HOME_RADIUS := 512
const TRACE_TICKS := 30

# Free practice has no progression or rewards. Keep all 14 Camera sockets
# reachable without granting a token to the main movement study or campaign.
class NetworkPractice extends Movement:
	var restricted := false
	var layout: Dictionary

	func unlock(key: String):
		if key not in _state.gates:
			_state.gates.append(key)
			_ground = Traversal.new(layout, _state.gates)

	func shorten(ticks: int):
		_state.player.cooldownTicks = mini(_state.player.cooldownTicks,maxi(0,ticks))

	func reset(identity: Variant, recipe: Variant) -> Dictionary:
		var is_density: bool = typeof(identity) == TYPE_DICTIONARY and identity.get("rulesetVersion") == "uss-rules-002"
		var base_id: Variant = identity
		if is_density:
			var w := World.validate(recipe)
			if not w.ok:
				return {"ok":false, "error":"InvalidWorld"}
			if not Density.is_valid_identity(identity, w):
				return {"ok":false, "error":"InvalidIdentity"}
			base_id = Movement.identity_for(w, identity.loadout, identity.difficulty)
		var result := super.reset(base_id, recipe)
		if result.ok and is_density:
			_state.identity = identity.duplicate()
			result.snapshot = snapshot()
		if result.ok and restricted:
			layout = recipe.duplicate(true)
		elif result.ok:
			_state.gates = ["open","restore","daemon","moderate"]
			_ground = Traversal.new(recipe.duplicate(true), _state.gates)
			result.snapshot = snapshot()
		return result


const Nodes := preload("res://nodes.gd")
var _nodes: Nodes
var _movement: Movement = Movement.new()
var _contact := Contact.new()
var _pulse := Pulse.new()
var _state := {}


static func identity_for(world: Dictionary, loadout := "civicPulse", difficulty := "normal", density := false) -> Dictionary:
	return Density.identity_for(world, loadout, difficulty) if density else Movement.identity_for(world, loadout, difficulty)


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func digest() -> String:
	return JSON.stringify(_state).sha256_text()


func reset(identity: Variant, recipe: Variant, network := false, patrol := false, upgrades := false, objectives := false, daemon := false, court := false, exits := false) -> Dictionary:
	if typeof(identity) != TYPE_DICTIONARY or (not exits and identity.get("mode") != "standard") \
			or (exits and not court) or (court and not daemon) or (daemon and not objectives) or (objectives and not upgrades) or (upgrades and not patrol) or (patrol and not network) \
			or (not patrol and (identity.get("difficulty") != "normal" or identity.get("loadout") != "civicPulse" or identity.get("rulesetVersion") == "uss-rules-002")):
		return {"ok":false, "error":"InvalidIdentity"}
	var candidate: Movement = NetworkPractice.new() if network else Movement.new()
	if objectives:
		(candidate as NetworkPractice).restricted = true
	var admission := candidate.reset(identity, recipe)
	if not admission.ok:
		return admission
	var goals := Contracts.new() if objectives else null
	if goals and not goals.reset(recipe):
		return {"ok":false,"error":"InvalidWorld"}
	_exit = Extraction.new(recipe) if exits else null
	_contracts = goals
	_boss = Tribunal.new(recipe,identity.difficulty) if daemon else null
	_court = Tribunal.new(recipe,identity.difficulty,true) if court else null
	_choices = Choices.new() if upgrades else null
	_movement = candidate
	_nodes = Nodes.new() if network else null
	_contact.reset(recipe, network)
	_arsenal = Arsenal.new() if patrol else null
	_pulse = _arsenal if patrol else Pulse.new()
	var arena: Dictionary = recipe
	if patrol:
		arena = recipe.duplicate()
		arena.solids = recipe.solids.filter(func(wall): return wall.until not in admission.snapshot.gates)
	_pulse.reset(arena)
	_director = Director.new() if patrol else null
	_roles = Roles.new() if patrol else null
	_density = identity.get("rulesetVersion", "") == "uss-rules-002"
	_density_scale = {"assist":75, "normal":100, "hard":125}.get(identity.difficulty, 100)
	if patrol:
		_arsenal.configure(identity.loadout)
		var live := _arsenal.live()
		live.nextId = 125
		if _density:
			live.patternProjectiles = []
			live.nextPatternTick = 120
			_director.density_mode = true
		_director.reset(arena,identity.difficulty,live,objectives)
		_roles.reset(arena,identity.difficulty)
	_state = admission.snapshot
	var p: Dictionary = _state.player
	_state.merge({"study":STUDY, "terminal":"", "traceTicks":0,
		"home":{"x":p.x, "y":p.y, "z":p.z, "surface":p.surface},
		"contact":_contact.snapshot(), "pulse":_pulse.snapshot()})
	if network:
		_state.study = "civic-network-002"
		_state.nodes = _nodes.reset(recipe)
		if recipe.has("strips"):
			_state.strips = recipe.strips.duplicate(true)
	if patrol:
		_state.study = "civic-patrol-002"
		_state.director = _director.snapshot()
	if upgrades:
		_choices.reset(identity.seed,identity.mode)
		_state.study = "civic-workshop-001"
		_state.build = _choices.snapshot()
		_nodes.apply_build(_state.build)
		_state.nodes = _nodes.snapshot()
		_state.checkpoint = {"clears":0,"progress":0,"goal":2,"nodes":[]}
		_arsenal.live().maxHp = 100
		_state.pulse = _arsenal.snapshot()
	if objectives:
		_state.study = "civic-contracts-001"
		_state.contracts = _contracts.snapshot()
		_state.checkpoint.queue = []
	if daemon:
		_state.study = "civic-court-001" if court else "civic-daemon-001"
		_arsenal.tribunal = _boss
		_director.reserve_boss(_boss.relay.surface)
		_state.director = _director.snapshot()
	if _exit:
		_state.study = "civic-priority-001" if identity.rulesetVersion == Movement.VERSIONS_CIVIC.rulesetVersion else "civic-extraction-001"
		_state.extraction = _exit.step(_state)
	return {"ok":true, "snapshot":snapshot(), "events":[]}


func step(command: Variant, decision := "") -> Dictionary:
	if _state.is_empty():
		return {"ok":false, "error":"InvalidCommand"}
	if _state.terminal != "":
		return {"ok":false, "error":"Terminal"}
	if decision and (not _contracts or _state.build.pending or decision not in ["accept","decline"] or _state.contracts.sideState != "available" or not _state.contracts.side):
		return {"ok":false,"error":"InvalidCommand"}
	if _choices and _state.build.pending:
		return _pick(command)
	var previous_surface: String = _state.player.surface
	var move := _movement.step(command)
	if not move.ok:
		return move
	_state.merge(move.snapshot, true)
	var events: Array = move.events
	if _choices:
		for event in events:
			if event.eventType == "dodgeStarted":
				event.payload.surface = previous_surface
				if "quickRecovery" in _state.build.perks:
					_shorten(maxi(42,Movement.COOLDOWN-12))
	if _boss and _state.contracts.core == "done":
		_boss.begin(_state.tick,_state.player,_arsenal.live(),_director,events)
	# A shot later this tick may close this policy. Movement and sensing
	# both use the policy committed at the beginning of the tick.
	var liberties: bool = _boss != null and _boss.second and _boss.actor.get("fast",false)
	var action: bool = _nodes != null and command.interact and _nodes.in_range(_state.player)
	if _director:
		_director.coordinate(_state.tick,_state.player,_state.contact,_arsenal.live())
	var pre_enemies: Array = _arsenal.live().enemies.duplicate() if (_density and _arsenal) else []
	var combat := _pulse.resolve(_state.tick, _state.player, command, events, action)
	if _density and _arsenal and not combat.dead:
		Density.apply_hit_evolutions(_state.tick, _state.player, _state.contact, _state.get("nodes", {}), _state.get("build", {}), _arsenal, events, pre_enemies)
	var crossings := []
	var fog := 0
	if _roles:
		var live := _arsenal.live()
		_roles.step(_state.tick,_state.player,live,events,crossings)
		if _density and live.hp > 0:
			Density.step_patterns(_state.tick, _state.player, _state.contact, live, _roles._solids, _density_scale, events)
		if _boss:
			_boss.resolve(_state.tick,_state.player,live,command,_roles,_director,events)
		if _density and live.hp <= 0 and live.has("patternProjectiles"):
			live.patternProjectiles.clear()
		combat.dead = live.hp == 0
		combat.hurt = live.lastDamage.get("tick",0) == _state.tick
		fog = live.fogPulse
	var disabled := {}
	if _nodes:
		var result := _nodes.step(_state.tick, _state.player, command, combat.hurt, combat.ready, crossings)
		_state.nodes = result.snapshot
		disabled = result.disabled
		for event in result.events:
			events.append(event)
			if event.eventType == "nodeHit":
				_pulse.commit_node_shot()
				if _arsenal:
					_state.nodes.ready = _arsenal.live().ready
				if _choices:
					for node in _state.nodes.nodes:
						if node.id == event.primaryId:
							_arsenal.node_hook(node,events)
							break
	var build := {}
	if _choices:
		build = _state.build.duplicate()
		var active := _arsenal.live()
		build.syncEligible = not active.sync and _state.tick >= active.grantReady
	if _boss and _boss.facts:
		_boss.flush(_state.tick,_state.player,_arsenal.live(),_roles,_director,events)
	var release: bool = _boss != null and _boss.status == "defeated" and "daemon" not in _state.gates and not combat.dead
	if _boss and _boss.second:
		build.liberties = liberties
	var sensing := _contact.step(_state.tick, _state.player, disabled, fog, build, events, release)
	_state.contact = sensing.snapshot
	if _nodes:
		var integrity := {}
		for node in _state.nodes.nodes:
			integrity[node.id] = node.integrity
		for camera in _state.contact.cameras:
			camera.integrity = integrity[camera.id]
	events.append_array(sensing.events)
	var visible: bool = _state.contact.cameras.any(func(camera): return camera.contact)
	if combat.dead:
		_state.terminal = "death"
	elif _nodes:
		pass # Practice continues under Lockdown and after Blackout.
	elif _state.contact.detection == "lockdown":
		_state.terminal = "lockdown"
	elif _state.traceTicks < TRACE_TICKS:
		_state.traceTicks = _state.traceTicks + 1 if visible else 0
		if _state.traceTicks == TRACE_TICKS:
			_fact(events, "traceAcquired")
	elif not visible and _state.contact.detection == "hidden" and combat.cleared:
		var dx: int = _state.player.x - _state.home.x
		var dz: int = _state.player.z - _state.home.z
		if _state.player.surface == _state.home.surface and dx*dx + dz*dz <= HOME_RADIUS*HOME_RADIUS:
			_state.terminal = "clear"
	if _choices and not combat.dead:
		for event in sensing.events:
			if event.eventType == "countermeasureFeat":
				_arsenal.counter_feat(event.payload.kind)
			if event.eventType == "slipstream":
				var recharge := 42 if "quickRecovery" in _state.build.perks else 54
				_shorten(recharge-(_state.tick-event.payload.startedTick))
		if _contracts:
			_progress(events,decision)
			if _exit:
				_extract(events)
		else:
			_checkpoint(events)
	if _arsenal:
		if _state.terminal != "extracted":
			_director.settle(_state.tick,_state.player,_state.contact,_arsenal.live(),events)
		_state.director = _director.snapshot()
		_arsenal.sense(_state.player,_state.contact,events)
		if _density and _state.terminal == "":
			Density.queue_prime_evolutions(_state.tick, _state.player, _state.contact, _state.get("build", {}), _arsenal.live(), events)
	_pulse.settle(combat.focusGrant, _state.terminal != "", events)
	_state.pulse = _pulse.snapshot()
	if _boss and _state.contracts.core=="done":
		_state["moderate" if _boss.second else "daemon"] = _boss.snapshot()
		if _boss.warning:
			_state.pulse.forecasts.append(_boss.warning.duplicate())
	if _state.terminal != "":
		_fact(events, "studyEnded", 10, {"result":_state.terminal})
	# Preserve local order inside each phase. Keys must also be unique across modules.
	for i in events.size():
		events[i].insertionSeq = i
	events.sort_custom(func(a, b):
		return a.phase < b.phase if a.phase != b.phase else a.insertionSeq < b.insertionSeq)
	for i in events.size():
		events[i].ordinal = i
	if _choices and _state.build.pending:
		_state.checkpoint.nextOrdinal = events.size()
	return {"ok":true, "snapshot":snapshot(), "events":events}


func _extract(events: Array):
	var previous: String = _state.extraction.active
	var status := _exit.step(_state)
	_state.extraction = status
	if previous != status.active:
		if previous:
			_fact(events,"exitReset",10,{"kind":previous})
		var selected := {}
		for route in status.routes:
			if route.kind == status.active:
				selected = route
				_fact(events,"exitEntered",10,route.duplicate())
		_director.exit_pressure(selected,_state.tick,events)
	if status.won:
		_state.terminal = "extracted"


func _fact(events: Array, kind: String, phase := 9, data := {}):
	events.append({"phase":phase, "tick":_state.tick, "eventType":kind,
		"primaryId":_state.player.id, "secondaryId":_state.player.id, "payload":data})


func _shorten(ticks: int):
	(_movement as NetworkPractice).shorten(ticks)
	_state.player.cooldownTicks = _movement.snapshot().player.cooldownTicks


func _progress(events: Array, decision: String):
	var live := _arsenal.live()
	var c: Dictionary = _state.checkpoint
	var facts := _contracts.step(_state.tick,_state.player,_state.nodes.nodes,_director.wave_clear(live),decision)
	_state.contracts = _contracts.snapshot()
	for fact in facts:
		_fact(events,fact.kind,9,fact)
		match fact.kind:
			"waveRequested":
				_director.request_wave(_state.tick,_state.player,live,events,fact.wave)
			"coreComplete":
				c.clears += 1
				_benefits(events)
				c.queue.append(["branch","specialization","perk"][c.clears-1])
			"sideComplete":
				if fact.objective == "restore":
					(_movement as NetworkPractice).unlock("restore")
					_state.gates = _movement.snapshot().gates
				c.queue.append("optional")
	if _boss and _boss.status == "defeated":
		var key := "moderate" if _boss.second else "daemon"
		if key not in _state.gates:
			(_movement as NetworkPractice).unlock(key)
			_state.gates = _movement.snapshot().gates
			_roles._solids = _roles._solids.filter(func(wall): return wall.until != key)
			_arsenal._solids = _arsenal._solids.filter(func(wall): return wall.until != key)
			if _boss.second:
				_fact(events,"extractionArmed")
			else:
				_fact(events,"courtUnlocked",9,{"exposure":700})
				_state.checkpoint.clears += 1
				if _choices.has_milestone():
					c.queue.push_front("perk")
				if _court:
					_state.daemon = _boss.snapshot()
					_boss = _court
					_arsenal.tribunal = _boss
					_director.reserve_boss(_boss.relay.surface)
	_offer_next(events)


func _offer_next(events: Array):
	var queue: Array = _state.checkpoint.queue
	if queue.is_empty():
		return
	var kind: String = queue.front()
	if _choices.offer(kind,true,_state.contracts.core != "done"):
		queue.pop_front()
		_state.build = _choices.snapshot()
		_fact(events,"choiceOffered",9,{"kind":kind,"options":_state.build.options.duplicate()})


# Practice uses cumulative field trials until the campaign supplies contracts.
func _checkpoint(events: Array):
	var c: Dictionary = _state.checkpoint
	for event in events:
		if event.eventType == "defeated":
			c.progress += 1
		elif event.eventType in ["nodeDestroyed","nodeSuppressed"] and event.primaryId not in c.nodes:
			c.nodes.append(event.primaryId)
			c.progress += 2
	if c.progress < c.goal:
		return
	c.progress -= c.goal
	c.clears += 1
	c.goal = 2 if c.clears < 2 else 3
	_benefits(events)
	if c.clears <= 4:
		var kind: String = ["branch","specialization","perk","perk"][c.clears-1]
		if _choices.offer(kind):
			_state.build = _choices.snapshot()
			_fact(events,"choiceOffered",9,{"kind":kind,"options":_state.build.options.duplicate()})


func _benefits(events: Array):
	var c: Dictionary = _state.checkpoint
	var live := _arsenal.live()
	if "breachGuard" in _state.build.perks:
		live.guardedUntil = _state.tick + 181
	if "tacticalReserve" in _state.build.perks:
		live.hp = mini(live.maxHp,live.hp+12)
	_director.respite(_state.tick)
	_fact(events,"checkpointClear",9,{"number":c.clears})


func _pick(command: Variant) -> Dictionary:
	var error := {"ok":false,"error":"InvalidCommand"}
	if typeof(command) != TYPE_DICTIONARY or typeof(command.get("choiceId")) != TYPE_STRING:
		return error
	var frame: Dictionary = command.duplicate()
	frame.choiceId = null
	if not _movement._admitted(frame) or frame.moveX or frame.moveZ or frame.targetCycle or frame.dodge or frame.interact:
		return error
	if not _choices.pick(command.choiceId):
		return error
	_state.build = _choices.snapshot()
	_arsenal.apply_build(_state.build)
	_nodes.apply_build(_state.build)
	_state.nodes.suppressionTicks = _nodes.snapshot().suppressionTicks
	var live := _arsenal.live()
	if command.choiceId == "vitality":
		live.maxHp += 20
	if command.choiceId in ["vitality","heal"]:
		live.hp = mini(live.maxHp,live.hp+20)
	_state.pulse = _arsenal.snapshot()
	var events := []
	_fact(events,"choicePicked",10,{"id":command.choiceId})
	if _contracts:
		_offer_next(events)
	for event in events:
		event.phase = 10
		event.insertionSeq = _state.checkpoint.nextOrdinal
		event.ordinal = _state.checkpoint.nextOrdinal
		_state.checkpoint.nextOrdinal += 1
	if not _state.build.pending:
		_state.checkpoint.erase("nextOrdinal")
	return {"ok":true,"snapshot":snapshot(),"events":events}
