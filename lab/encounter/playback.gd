extends RefCounted
## U-18. Each playback owns a fresh kernel. No device, profile or scene state.
const Route := preload("res://route.gd")
const Receipt := preload("res://receipt.gd")
const Tape := preload("res://tape.gd")


static func verify(receipt: Dictionary, tape: String, cancel: Callable = Callable()) -> Dictionary:
	return _play(receipt,tape,-1,cancel)


static func resume_court(receipt: Dictionary, tape: String, court: int, cancel: Callable = Callable()) -> Variant:
	if court <= 0 or court > Tape.MAX_TICKS:
		return null
	return _play(receipt,tape,court,cancel).get("route")


static func _position(player: Dictionary) -> Vector3:
	return Vector3(player.x,player.y,player.z) / Route.Source.TUNING.unit


# Godot compares 1 and 1.0 equal. Walk only the rebuilt receipt's bounded shape.
static func _matches(expected: Variant, actual: Variant) -> bool:
	if typeof(expected) != typeof(actual):
		return false
	if expected is Dictionary or expected is Array:
		if expected.size() != actual.size():
			return false
		for key in (expected.keys() if expected is Dictionary else range(expected.size())):
			if actual is Dictionary and not actual.has(key):
				return false
			if not _matches(expected[key],actual[key]):
				return false
		return true
	return expected == actual


static func _start(identity: Dictionary) -> Route:
	for key in ["mode","seed","loadout","difficulty"]:
		if not identity.get(key) is String:
			return null
	var route := Route.new()
	var density_mode: bool = identity.get("rulesetVersion", "") == "uss-rules-002"
	if not route.operation(identity.mode,identity.seed,identity.loadout,identity.difficulty,density_mode):
		return null
	return route if _matches(route.state.identity,identity) else null


static func _cancelled(cancel: Callable) -> bool:
	return not cancel.is_null() and (not cancel.is_valid() or cancel.call())


static func _play(record: Dictionary, tape: String, target: int, cancel: Callable) -> Dictionary:
	if _cancelled(cancel) or not record.get("identity") is Dictionary or not record.get("date") is String:
		return {}
	if not record.get("schema") is String or record.schema != Receipt.SCHEMA:
		return {}
	if not record.get("outcome") is String or record.outcome != "extracted":
		return {}
	if not record.get("durationTicks") is int or record.durationTicks < 1 or record.durationTicks > Tape.MAX_TICKS:
		return {}
	var route := _start(record.identity)
	var observer := Receipt.new()
	if not route or not observer.begin(route.state,record.date):
		return {}
	var frames := Tape.decode(tape)
	if not frames or frames.back().command.tick != record.durationTicks or _cancelled(cancel):
		return {}
	var surface := ""
	for slot in route.world.recipe.slots:
		if slot.kind == "moderate":
			surface = slot.surface
	var positions := PackedVector3Array([_position(route.state.player)])
	var court := -1
	var prefix := ""
	for frame in frames:
		if not route.move(frame.command,frame.decision) or not observer.observe(route.state,route.events):
			return {}
		if frame.command.choiceId == null:
			if route.clock()%120 == 0 and _cancelled(cancel):
				return {}
			positions.append(_position(route.state.player))
			if court == -1 and route.state.player.surface == surface:
				court = route.clock()
				if target > 0:
					if target != court:
						return {}
					prefix = route.kernel.digest()
	if route.state.terminal != "extracted" or not _matches(observer.finish(route.kernel.digest()),record):
		return {}
	if _cancelled(cancel):
		return {}
	if target < 0:
		return {"positions":positions,"court":court}
	# The checkpoint must belong to this verified win. Replay instead of
	# loading a caller-supplied snapshot, then compare full authority digests.
	if target != court:
		return {}
	var rehearsal := _start(record.identity)
	if not rehearsal:
		return {}
	for frame in frames:
		if not rehearsal.move(frame.command,frame.decision):
			return {}
		if rehearsal.clock()%120 == 0 and _cancelled(cancel):
			return {}
		if rehearsal.clock() == court:
			if rehearsal.kernel.digest() != prefix or _cancelled(cancel):
				return {}
			return {"route":rehearsal}
	return {}
