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


static func can_practice(receipt: Dictionary) -> bool:
	return receipt.get("outcome") == "death" and Receipt.civic_record(receipt) \
		and receipt.identity.mode in ["standard","quick"]


static func resume_missed(receipt: Dictionary, tape: String, cancel: Callable = Callable()) -> Variant:
	if not can_practice(receipt):
		return null
	return _play(receipt,tape,-1,cancel,true).get("route")


# Only an independently replayed Standard/Quick defeat can supply the prefix.
# Prefer a calm frame 6–10 s back. Fall back to the verified approach if busy.
static func resume_warning(receipt: Dictionary, tape: String, cancel: Callable = Callable()) -> Variant:
	if not can_practice(receipt):return null
	return _play(receipt,tape,-1,cancel,true,true).get("route")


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
	if not route.operation(identity.mode,identity.seed,identity.loadout,identity.difficulty,density_mode,Receipt.is_civic(identity)):
		return null
	return route if _matches(route.state.identity,identity) else null


static func _cancelled(cancel: Callable) -> bool:
	return not cancel.is_null() and (not cancel.is_valid() or cancel.call())


static func _play(record: Dictionary, tape: String, target: int, cancel: Callable, missed := false, short_run := false) -> Dictionary:
	# Start a fresh, disposable rehearsal concurrently only for a requested
	# practice. It can never substitute for complete receipt verification.
	var pending:Dictionary={}
	var result:=_checked(record,tape,target,cancel,missed,short_run,pending)
	if pending:
		pending.stop.post()
		pending.job.wait_to_finish()
	return result

static func _prefix(identity:Dictionary, frames:Array, end:int, stop:Semaphore) -> Variant:
	var trial:=_start(identity)
	if not trial:return null
	for frame in frames:
		if trial.clock()%32==0 and stop.try_wait():return null
		if not trial.move(frame.command,frame.decision):return null
		if trial.clock()==end:return trial
	return null

static func _checked(record:Dictionary,tape:String,target:int,cancel:Callable,missed:bool,short_run:bool,pending:Dictionary) -> Dictionary:
	if _cancelled(cancel) or not record.get("identity") is Dictionary or not record.get("date") is String:
		return {}
	var civic := Receipt.is_civic(record.identity)
	if civic:
		if not Receipt.civic_record(record):
			return {}
	elif not record.get("schema") is String or record.schema != Receipt.SCHEMA:
		return {}
	var outcome := "death" if missed else "extracted"
	if not record.get("outcome") is String or record.outcome != outcome:
		return {}
	if not record.get("durationTicks") is int or record.durationTicks < 1 or record.durationTicks > Tape.MAX_TICKS:
		return {}
	var route := _start(record.identity)
	var observer := Receipt.new()
	if not route or not observer.begin(route.state,record.date):
		return {}
	var frames := Tape.decode(tape,civic)
	if not frames or frames.back().command.tick != record.durationTicks or _cancelled(cancel):
		return {}
	if missed and short_run and record.durationTicks>600 and OS.get_processor_count()>=4:
		# The short route often lands on the first eligible tick. A different
		# target falls back to serial replay from the same verified commands.
		var job:=Thread.new()
		var stop:=Semaphore.new()
		var end:int=record.durationTicks-600
		if job.start(_prefix.bind(record.identity.duplicate(true),frames,end,stop))==OK:
			pending.merge({"job":job,"stop":stop,"end":end})
	var surface := ""
	for slot in route.world.recipe.slots:
		if slot.kind == "moderate":
			surface = slot.surface
	var positions := PackedVector3Array([_position(route.state.player)])
	var court := -1
	var prefix := ""
	var bridges := {}
	if missed:
		for link in route.world.recipe.links:
			bridges[link.id] = true
	var previous: String = route.state.player.surface
	var approach := false
	var warning_start := -1
	var warning_pin := ""
	for frame in frames:
		if not route.move(frame.command,frame.decision) or not observer.observe(route.state,route.events):
			return {}
		if frame.command.choiceId == null:
			if route.clock()%120 == 0 and _cancelled(cancel):
				return {}
			if missed:
				# Prefer the last approach with six seconds to react. In the first
				# district, rewind ten seconds to a playable, unfrozen frame.
				var tick := route.clock()
				var player: Dictionary = route.state.player
				# The first bridge frame may be inside a dodge or an offer.
				# Keep this approach eligible until the first controllable step.
				if player.surface != previous:
					approach = bridges.has(player.surface)
					previous = player.surface
				if short_run and warning_start<0 and tick>=record.durationTicks-600 and tick<=record.durationTicks-360 \
						and not route.state.build.pending and not player.dodgeTicks and not route.complete() \
						and not route.state.pulse.forecasts and route.state.pulse.lastDamage.get("tick",-60)<=tick-30:
					warning_start = tick
					warning_pin = route.kernel.digest()
				var fallback := target < 0 and tick >= maxi(1,record.durationTicks-600)
				if tick <= maxi(1,record.durationTicks-360) and (approach or fallback) \
						and not route.state.build.pending and not player.dodgeTicks \
						and route.state.pulse.lastDamage.get("tick") != tick and not route.complete():
					target = tick
					prefix = route.kernel.digest()
					approach = false
				continue
			positions.append(_position(route.state.player))
			if court == -1 and route.state.player.surface == surface:
				court = route.clock()
				if target > 0:
					if target != court:
						return {}
					prefix = route.kernel.digest()
	if route.state.terminal != outcome or not _matches(observer.finish(route.kernel.digest()),record):
		return {}
	if _cancelled(cancel):
		return {}
	if short_run and warning_start>0:
		target = warning_start
		prefix = warning_pin
	if target < 0 and not missed:
		return {"positions":positions,"court":court}
	# The checkpoint must belong to this verified run. Replay instead of
	# loading a caller-supplied snapshot, then compare full authority digests.
	if not prefix or (not missed and target != court):
		return {}
	if pending:
		if pending.end!=target:pending.stop.post()
		var prepared:Variant=pending.job.wait_to_finish()
		pending.clear()
		if _cancelled(cancel):return {}
		if prepared and prepared.clock()==target:
			if not _matches(prepared.state.identity,record.identity) or prepared.kernel.digest()!=prefix:return {}
			return {"route":prepared}
	var rehearsal := _start(record.identity)
	if not rehearsal:
		return {}
	for frame in frames:
		if not rehearsal.move(frame.command,frame.decision):
			return {}
		if rehearsal.clock()%120 == 0 and _cancelled(cancel):
			return {}
		if rehearsal.clock() == target:
			if rehearsal.kernel.digest() != prefix or _cancelled(cancel):
				return {}
			return {"route":rehearsal}
	return {}
