extends RefCounted
## Contextual interaction at admitted Civic Seam 001 sockets.
const TUNING := preload("res://world_source.gd").CIVIC_TUNING
const RADIUS := 2 * preload("res://world_source.gd").TUNING.unit
const HOLD_TICKS := 60
const JAMMER_TICKS := 180
const CADENCE := preload("res://pulse.gd").CADENCE
const BASE_TICKS := 120
var _duration := BASE_TICKS
var _state := {}


func reset(recipe: Dictionary, jammer := false) -> Dictionary:
	_duration = JAMMER_TICKS if jammer else BASE_TICKS
	_state = {"nodes":[], "targetId":"", "holdTicks":0, "ready":1,
		"activeCameras":0, "totalCameras":0, "destroyedCameras":0, "blackout":false}
	for socket in recipe.sockets:
		var node: Dictionary = socket.duplicate()
		node.maxIntegrity = 3 if node.kind == "camera" else 4
		node.integrity = node.maxIntegrity
		node.status = "active"
		node.until = 0
		_state.nodes.append(node)
		if node.kind == "camera":
			_state.totalCameras += 1
	_state.activeCameras = _state.totalCameras
	return snapshot()


func apply_build(build: Dictionary):
	if build.branch == "signalJammer":
		_duration = JAMMER_TICKS + (60 if build.specialization == "deadAir" else 0)
	_state.suppressionTicks = _duration


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func _emit(events: Array, tick: int, kind: String, node: Dictionary, player: Dictionary):
	var index := events.size()
	events.append({"phase":5, "tick":tick, "ordinal":index, "insertionSeq":index,
		"eventType":kind, "primaryId":node.id, "secondaryId":player.id,
		"payload":{"kind":node.kind, "until":node.until, "integrity":node.integrity}})


func in_range(player: Dictionary) -> bool:
	return not _nearest(player).is_empty()


func _nearest(player: Dictionary) -> Dictionary:
	var best := {}
	var limit := RADIUS * RADIUS + 1
	for node in _state.nodes:
		if node.status == "destroyed" or node.surface != player.surface:
			continue
		var dx: int = player.x - node.x
		var dz: int = player.z - node.z
		var squared := dx * dx + dz * dz
		if squared < limit:
			limit = squared
			best = node
	return best


func _hit(tick: int, player: Dictionary, target: Dictionary, events: Array):
	_state.ready = tick + CADENCE
	target.integrity -= 1
	_emit(events, tick, "nodeHit", target, player)
	if target.integrity == 0:
		target.status = "destroyed"
		target.until = 0
		_state.targetId = ""
		if target.kind == "camera":
			_state.destroyedCameras += 1
		_emit(events, tick, "nodeDestroyed", target, player)
		if target.kind == "camera" and _state.destroyedCameras == _state.totalCameras:
			_state.blackout = true
			_emit(events, tick, "networkBlackout", target, player)


func step(tick: int, player: Dictionary, command: Dictionary, hurt: bool, weapon_deadline := 0, crossings := []) -> Dictionary:
	# The composed game uses Pulse's launch deadline. Standalone fixtures
	# carry the same deadline locally in the absence of a weapon module.
	if weapon_deadline > 0:
		_state.ready = weapon_deadline
	var events := []
	for node in _state.nodes:
		if node.status == "suppressed" and tick >= node.until:
			node.status = "active"
			node.until = 0
			_emit(events, tick, "nodeRestored", node, player)
	var target := _nearest(player)
	if _state.targetId != target.get("id", ""):
		_state.targetId = target.get("id", "")
		_state.holdTicks = 0
	if not target or not command.interact or hurt:
		_state.holdTicks = 0
	elif command.targetCycle:
		_state.holdTicks = 0
		if tick >= _state.ready:
			_hit(tick, player, target, events)
	elif target.status == "active":
		_state.holdTicks += 1
		if _state.holdTicks == HOLD_TICKS:
			_state.holdTicks = 0
			target.status = "suppressed"
			target.until = tick + _duration
			_emit(events, tick, "nodeSuppressed", target, player)
	else:
		_state.holdTicks = 0
	# Restoration and the player's legal input both precede priority.
	# No credit for work already done by the vehicle.
	if crossings:
		crossings.sort_custom(func(a,b): return int(a.charger) < int(b.charger))
		for trip in crossings:
			for node in _state.nodes:
				if node.id != trip.strip.reader or node.status != "active" or node.surface != trip.strip.surface or node.kind != "camera":
					continue
				node.status = "suppressed"
				node.until = tick + TUNING.priorityTicks
				if node.id == _state.targetId:
					_state.holdTicks = 0
				events.append({"phase":5,"tick":tick,"ordinal":events.size(),"insertionSeq":events.size(),
					"eventType":"transitPriority","primaryId":trip.charger,"secondaryId":node.id,
					"payload":{"until":node.until,"stripId":trip.strip.id}})
	var disabled := {}
	_state.activeCameras = 0
	for node in _state.nodes:
		if node.status != "active":
			disabled[node.id] = node.status
		elif node.kind == "camera":
			_state.activeCameras += 1
	return {"events":events, "snapshot":snapshot(), "disabled":disabled}
