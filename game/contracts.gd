extends RefCounted
## Phase 9, after node updates and death checks. One step per active movement tick.
const World := preload("res://world_recipe.gd")
const RADIUS := 2 * preload("res://world_source.gd").TUNING.unit
const CACHE_TICKS := 240
const WAVE_COUNT := 3
const WAVE_INTERVAL := 180
const RELAY_TICKS := 120
const SIDE_TICKS := 1200
const SIDES := ["token", "rescue", "restore"]
var _slots := {}
var _state := {}


func reset(recipe: Dictionary) -> bool:
	var world := World.validate(recipe)
	if not world.ok:
		return false
	_slots.clear()
	for slot in world.recipe.slots:
		_slots[slot.kind] = slot
	_state = {"core":"cache", "target":_slots.cache, "hold":0, "cleared":[],
		"waves":0, "waveActive":false, "nextWaveTick":0, "history":{},
		"side":"token", "sideTarget":_slots.token, "sideState":"available", "remaining":0}
	return true


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func _inside(player: Dictionary, target: Dictionary) -> bool:
	var dx: int = player.x - target.x
	var dz: int = player.z - target.z
	return player.surface == target.surface and dx * dx + dz * dz <= RADIUS * RADIUS


func _advance(next: String, facts: Array):
	facts.append({"kind":"coreComplete", "objective":_state.core})
	_state.cleared.append(_state.core)
	_state.core = next
	_state.target = _slots.get(next, {})
	_state.hold = 0


func step(tick: int, player: Dictionary, nodes: Array, wave_clear: bool, decision: String) -> Array:
	var facts := []
	if _state.core == "cache":
		_state.hold = _state.hold + 1 if _inside(player, _state.target) else 0
		if _state.hold == CACHE_TICKS:
			_advance("pulse", facts)
	elif _state.core == "pulse":
		_pulse(tick, player, wave_clear, facts)
	elif _state.core == "disrupt":
		_disrupt(nodes, facts)
	_side(player, decision, facts)
	return facts


func _pulse(tick: int, player: Dictionary, wave_clear: bool, facts: Array):
	if _state.waves == 0 and not _inside(player, _state.target):
		return
	if wave_clear:
		_state.waveActive = false
	if _state.waveActive:
		return
	if _state.waves == WAVE_COUNT:
		_advance("disrupt", facts)
	elif tick >= _state.nextWaveTick and player.surface == _state.target.surface:
		_state.waves += 1
		_state.waveActive = true
		_state.nextWaveTick = tick + WAVE_INTERVAL if _state.waves < WAVE_COUNT else 0
		facts.append({"kind":"waveRequested", "objective":"pulse", "wave":_state.waves})


func _disrupt(nodes: Array, facts: Array):
	for node in nodes:
		if node.id != _state.target.target:
			continue
		_state.hold = _state.hold + 1 if node.status == "suppressed" else 0
		if node.status == "destroyed" or _state.hold == RELAY_TICKS:
			_advance("done", facts)
		return
	_state.hold = 0


func _finish_side(outcome: String, event: String, facts: Array):
	_state.history[_state.side] = outcome
	_state.sideState = outcome
	_state.remaining = 0
	facts.append({"kind":event, "objective":_state.side})


func _side(player: Dictionary, decision: String, facts: Array):
	if _state.side == "":
		return
	# Leave each outcome visible for one tick before advertising the next side.
	if _state.side in _state.history:
		var index: int = _state.history.size()
		_state.side = SIDES[index] if index < SIDES.size() else ""
		_state.sideTarget = _slots.get(_state.side, {})
		if _state.side:
			_state.sideState = "available"
		return
	if _state.sideState == "available":
		if decision == "decline":
			_finish_side("declined", "sideDeclined", facts)
			return
		if decision != "accept":
			return
		_state.sideState = "active"
		_state.remaining = SIDE_TICKS
		facts.append({"kind":"sideAccepted", "objective":_state.side})
	_state.remaining -= 1
	if _inside(player, _state.sideTarget):
		if _state.sideTarget.kind != "rescue":
			_finish_side("complete", "sideComplete", facts)
			return
		_state.sideTarget = _slots.refuge
		facts.append({"kind":"rescueStarted", "objective":"rescue"})
	if _state.remaining == 0:
		_finish_side("failed", "sideFailed", facts)
