extends RefCounted
## Fictional Relay graph for the admitted WorldRecipe.
const THRESHOLDS := [400, 700, 900]
const MAX_HOPS := 4
const MAX_FANOUT := 4
const DELIVERY_GAIN := 12
const DELAY := 12
const TTL := 180
var state := {"pending":[], "delivered":[], "sequences":{}, "seen":{}, "destroyed":{}, "blocked":{}}
var _edges := {}
var _sectors := {}


func _init(recipe: Dictionary):
	for surface in recipe.surfaces:
		_sectors[surface.id] = surface.sector
	for edge in recipe.edges:
		if not _edges.has(edge.from):
			_edges[edge.from] = []
		if not _edges[edge.from].has(edge.to):
			_edges[edge.from].append(edge.to)
	for targets in _edges.values():
		targets.sort_custom(func(a, b): return int(a) < int(b))


static func _event(events: Array, tick: int, kind: String, packet: Dictionary):
	events.append({"phase":6, "tick":tick, "ordinal":events.size(), "eventType":kind,
		"primaryId":packet.from, "secondaryId":packet.to, "insertionSeq":events.size(),
		"payload":packet.duplicate()})


func _cut(packet: Dictionary, tick: int, events: Array) -> bool:
	if state.blocked.has(packet.from) or state.blocked.has(packet.to):
		_event(events, tick, "alertDropped", packet)
		return true
	return false


func _route(packet: Dictionary, tick: int, events: Array):
	var fanout := 0
	for target in _edges.get(packet.to, []):
		if fanout >= MAX_FANOUT:
			break
		var next := packet.duplicate()
		next.from = packet.to
		next.to = target
		next.hop += 1
		next.dueTick += DELAY
		if not _cut(next, tick, events):
			state.pending.append(next)
			fanout += 1


func emit(tick: int, camera: Dictionary, player: Dictionary, gain: int, events: Array):
	for threshold in THRESHOLDS:
		if camera.confidence < threshold or camera.confidence - gain >= threshold:
			continue
		var id: String = camera.id
		state.sequences[id] = state.sequences.get(id, 0) + 1
		var packet := {"from":id, "to":id, "source":id, "sequence":state.sequences[id],
			"threshold":threshold, "confidence":camera.confidence, "sector":_sectors[camera.surface],
			"x":player.x, "y":player.y, "z":player.z, "emittedTick":tick, "expiresTick":tick+TTL,
			"dueTick":tick, "hop":0}
		_event(events, tick, "alertEmitted", packet)
		_route(packet, tick, events)


func advance(tick: int, disabled: Dictionary, events: Array) -> int:
	state.blocked = state.destroyed.duplicate()
	for id in disabled:
		if disabled[id] == "destroyed":
			state.destroyed[id] = true
		if disabled[id] in ["suppressed", "destroyed"]:
			state.blocked[id] = true
	state.delivered = []
	for key in state.seen.keys():
		if state.seen[key] <= tick:
			state.seen.erase(key)
	var waiting: Array = state.pending
	state.pending = []
	for packet in waiting:
		if tick >= packet.expiresTick or _cut(packet, tick, events):
			continue
		if tick < packet.dueTick:
			state.pending.append(packet)
			continue
		var key := "%s/%d/%s" % [packet.source, packet.sequence, packet.to]
		if state.seen.has(key):
			continue
		state.seen[key] = packet.expiresTick
		state.delivered.append(packet)
		_event(events, tick, "alertDelivered", packet)
		if packet.hop < MAX_HOPS:
			_route(packet, tick, events)
	return state.delivered.size() * DELIVERY_GAIN
