extends RefCounted
## Isolated Residential trace exercise. No Daily, persistence or campaign rewards.
const Movement := preload("res://movement.gd")
const Contact := preload("res://contact.gd")
const Pulse := preload("res://pulse.gd")
const Arsenal := preload("res://arsenal.gd")
const Director := preload("res://director.gd")
const Roles := preload("res://roles.gd")
var _director: Director
var _roles: Roles
var _arsenal: Arsenal
const STUDY := "residential-trace-002"

const HOME_RADIUS := 512
const TRACE_TICKS := 30

# Free practice has no progression or rewards. Keep all 14 Camera sockets
# reachable without granting a token to the main movement study or campaign.
class NetworkPractice extends Movement:
	func reset(identity: Variant, recipe: Variant) -> Dictionary:
		var result := super.reset(identity, recipe)
		if result.ok:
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


static func identity_for(world: Dictionary) -> Dictionary:
	return Movement.identity_for(world)


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func digest() -> String:
	return JSON.stringify(_state).sha256_text()


func reset(identity: Variant, recipe: Variant, network := false, patrol := false) -> Dictionary:
	if typeof(identity) != TYPE_DICTIONARY or identity.get("mode") != "standard" \
			or (patrol and not network) \
			or (not patrol and (identity.get("difficulty") != "normal" or identity.get("loadout") != "civicPulse")):
		return {"ok":false, "error":"InvalidIdentity"}
	var candidate: Movement = NetworkPractice.new() if network else Movement.new()
	var admission := candidate.reset(identity, recipe)
	if not admission.ok:
		return admission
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
	if patrol:
		_arsenal.configure(identity.loadout)
		var live := _arsenal.live()
		live.nextId = 125
		_director.reset(arena,identity.difficulty,live)
		_roles.reset(arena,identity.difficulty)
	_state = admission.snapshot
	var p: Dictionary = _state.player
	_state.merge({"study":STUDY, "terminal":"", "traceTicks":0,
		"home":{"x":p.x, "y":p.y, "z":p.z, "surface":p.surface},
		"contact":_contact.snapshot(), "pulse":_pulse.snapshot()})
	if network:
		_state.study = "civic-network-002"
		_state.nodes = _nodes.reset(recipe)
	if patrol:
		_state.study = "civic-patrol-002"
		_state.director = _director.snapshot()
	return {"ok":true, "snapshot":snapshot(), "events":[]}


func step(command: Variant) -> Dictionary:
	if _state.is_empty():
		return {"ok":false, "error":"InvalidCommand"}
	if _state.terminal != "":
		return {"ok":false, "error":"Terminal"}
	var move := _movement.step(command)
	if not move.ok:
		return move
	_state.merge(move.snapshot, true)
	var events: Array = move.events
	var action: bool = _nodes != null and command.interact and _nodes.in_range(_state.player)
	if _director:
		_director.coordinate(_state.tick,_state.player,_state.contact,_arsenal.live())
	var combat := _pulse.resolve(_state.tick, _state.player, command, events, action)
	var fog := 0
	if _roles:
		var live := _arsenal.live()
		_roles.step(_state.tick,_state.player,live,events)
		combat.dead = live.hp == 0
		combat.hurt = live.lastDamage.get("tick",0) == _state.tick
		fog = live.fogPulse
	var disabled := {}
	if _nodes:
		var result := _nodes.step(_state.tick, _state.player, command, combat.hurt, combat.ready)
		_state.nodes = result.snapshot
		disabled = result.disabled
		for event in result.events:
			if event.eventType == "nodeHit":
				_pulse.commit_node_shot()
				if _arsenal:
					_state.nodes.ready = _arsenal.live().ready
			events.append(event)
	var sensing := _contact.step(_state.tick, _state.player, disabled, fog)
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
	if _arsenal:
		_director.settle(_state.tick,_state.player,_state.contact,_arsenal.live(),events)
		_state.director = _director.snapshot()
		_arsenal.sense(_state.player,_state.contact,events)
	_pulse.settle(combat.focusGrant, _state.terminal != "", events)
	_state.pulse = _pulse.snapshot()
	if _state.terminal != "":
		_fact(events, "studyEnded", 10, {"result":_state.terminal})
	# Preserve local order inside each phase. Keys must also be unique across modules.
	for i in events.size():
		events[i].insertionSeq = i
	events.sort_custom(func(a, b):
		return a.phase < b.phase if a.phase != b.phase else a.insertionSeq < b.insertionSeq)
	for i in events.size():
		events[i].ordinal = i
	return {"ok":true, "snapshot":snapshot(), "events":events}


func _fact(events: Array, kind: String, phase := 9, data := {}):
	events.append({"phase":phase, "tick":_state.tick, "eventType":kind,
		"primaryId":_state.player.id, "secondaryId":_state.player.id, "payload":data})
