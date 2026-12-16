extends RefCounted
## U-09. The kernel schedules protected offers and applies committed effects.
const Stream := preload("res://director.gd").Stream
const PERKS := ["vitality", "quickRecovery", "fieldDiscipline", "kineticCadence",
	"breachGuard", "tacticalReserve"]
const PATHS := {
	"signalJammer":["deadAir", "shortMemory"],
	"ricochetPulse":["longWire", "closedCircuit"],
	"ghostStep":["longFade", "slipstream"]
}

var _rng: Stream
var _state := {}


func reset(seed: String, mode: String) -> void:
	if mode not in ["quick", "standard", "daily"] or not Stream.valid_seed(seed):
		return
	_rng = Stream.new(seed, 2)
	_state = {"mode":mode, "perks":[], "milestones":0,
		"branch":"", "specialization":"", "options":[], "pending":""}


func snapshot() -> Dictionary:
	var result := _state.duplicate(true)
	if _rng:
		result.rng = _rng.snapshot()
	return result


func _draw(count: int, future_core: bool) -> Array:
	var pool := PERKS.duplicate()
	if not future_core:
		pool.erase("breachGuard")
		pool.erase("tacticalReserve")
	for owned in _state.perks:
		pool.erase(owned)
	var options := []
	for i in mini(count, pool.size()):
		options.append(pool.pop_at(_rng.bounded(pool.size())))
	return options


func _milestone_limit() -> int:
	return 1 if _state.mode == "quick" else 2


func has_milestone() -> bool:
	return not _state.is_empty() and _state.milestones < _milestone_limit()


func offer(kind: String, reserve_milestones := false, future_core := true) -> bool:
	if _state.is_empty() or _state.pending != "":
		return false
	var capped: bool = _state.perks.size() >= _milestone_limit() + 2
	match kind:
		"branch":
			if _state.branch != "":
				return false
			_state.options = PATHS.keys()
		"specialization":
			if _state.branch == "" or _state.specialization != "":
				return false
			_state.options = PATHS[_state.branch].duplicate()
		"perk":
			if capped or _state.specialization == "" or not has_milestone():
				return false
			_state.options = _draw(3,future_core)
		"optional":
			var reserved: bool = reserve_milestones and _state.perks.size()-_state.milestones >= 2
			_state.options = ["heal"] if capped or reserved else ["heal"] + _draw(1,future_core)
		_:
			return false
	_state.pending = kind
	return true


func pick(id: String) -> bool:
	if _state.is_empty() or id not in _state.options:
		return false
	if _state.pending == "perk":
		_state.milestones += 1
	if id in PERKS:
		_state.perks.append(id)
	elif id != "heal":
		_state[_state.pending] = id
	_state.pending = ""
	_state.options = []
	return true


static func title(id: String) -> String:
	return id.capitalize() if description(id) != "" else ""


static func description(id: String) -> String:
	match id:
		"signalJammer":
			return "Exposure from contact −35%, pulses −25%. Suppress for 180 ticks. Block 12 Exposure to earn Sync."
		"ricochetPulse":
			return "A kill or Camera hit bounces once for 5 damage within 5 m. Damage node integrity for Sync."
		"ghostStep":
			return "Dodge hides you from Cameras for 30 ticks. Cross a field cleanly or evade a shot unharmed to earn Sync."
		"deadAir":
			return "Cancel one pulse in the first 36 ticks of each dodge. Suppression lasts 60 ticks longer."
		"shortMemory":
			return "After 30 clear ticks, recover 4 Exposure per tick."
		"longWire":
			return "Increase bounce range from 5 m to 8 m."
		"closedCircuit":
			return "A direct hit can also bounce when the enemy survives."
		"longFade":
			return "Hide from Cameras for 48 ticks. Leave a decoy at your dodge start for 60 ticks."
		"slipstream":
			return "A clean field crossing cuts dodge cooldown to 54 ticks."
		"vitality":
			return "+20 max HP. Heal 20 HP now."
		"quickRecovery":
			return "Dodge cooldown drops by 12 ticks, down to 42."
		"fieldDiscipline":
			return "Exposure recovery starts 12 ticks sooner, after at least 18 clear ticks."
		"kineticCadence":
			return "Fire 3 ticks sooner, down to 18 ticks between shots."
		"breachGuard":
			return "After each future core clear, block one hit within 180 ticks."
		"tacticalReserve":
			return "Heal 12 HP after each future core clear, up to max HP."
		"heal":
			return "Heal 20 HP now, up to max HP."
	return ""
