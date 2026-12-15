extends RefCounted
## U-18. One observer per operation. The kernel alone decides the terminal outcome.
const Calendar := preload("res://calendar.gd")
const SCHEMA := "uss-receipt-001"
const DETECTION := ["hidden","observed","tracked","hunted","lockdown"]
var _next_ordinal := -1
var _record := {}
var _trace := HashingContext.new()


func begin(state: Dictionary, date: String) -> bool:
	if _record or state.get("tick") != 0 or not state.has("extraction"):
		return false
	var id: Variant = state.get("identity")
	if not id is Dictionary or not id.get("mode") is String or not id.get("seed") is String:
		return false
	var seed := Calendar.seed(date)
	if not seed or (id.mode == "daily" and id.seed != seed):
		return false
	_trace.start(HashingContext.HASH_SHA256)
	_record = {"schema":SCHEMA, "identity":id.duplicate(true), "date":date,
		"highestDetection":"hidden", "peakExposure":0, "damageCauses":{},
		"counters":{"shots":0,"dodges":0,"syncSpent":0,"defeated":0,"damageTaken":0,"damageDealt":0}}
	if id.get("rulesetVersion", "") == "uss-rules-002":
		_record["density"] = {
			"peakEnemies": 0, "peakProjectiles": 0, "patternVolleys": 0, "patternsEvaded": 0,
			"evolutions": {"evolutionBeam": 0, "evolutionEcho": 0, "decoyField": 0, "subgraphDisable": 0},
		}
	_sample(state)
	return true


# Accepted choices continue the preceding tick's ordinal sequence.
func observe(state: Dictionary, events: Array) -> bool:
	if not _record or _record.outcome or state.get("identity") != _record.identity:
		return false
	var choosing := _next_ordinal >= 0
	if state.tick != _record.durationTicks + (0 if choosing else 1):
		return false
	if choosing and (not events or events[0].eventType != "choicePicked"):
		return false
	if events and events[0].ordinal != maxi(0,_next_ordinal):
		return false
	_next_ordinal = state.checkpoint.get("nextOrdinal",-1)
	_trace.update(JSON.stringify(events).to_utf8_buffer())
	var counters: Dictionary = _record.counters
	for event in events:
		match event.eventType:
			"launch": counters.shots += 1
			"syncSpent": counters.syncSpent += 1
			"defeated": counters.defeated += 1
			"dodgeStarted": counters.dodges += 1
			"patternVolley":
				if _record.has("density"):
					_record.density.patternVolleys += 1
			"evaded":
				if _record.has("density") and event.payload.has("pattern"):
					_record.density.patternsEvaded += 1
			"evolutionBeam", "evolutionEcho", "decoyField", "subgraphDisable":
				if _record.has("density"):
					_record.density.evolutions[event.eventType] += 1
			"damage":
				if event.secondaryId == state.player.id:
					var causes: Dictionary = _record.damageCauses
					var kind: String = event.payload.kind
					causes[kind] = causes.get(kind,0) + event.payload.amount
					counters.damageTaken += event.payload.amount
				else:
					counters.damageDealt += event.payload.amount
	_sample(state)
	return true


func _sample(state: Dictionary):
	_record["durationTicks"] = state.tick
	_record["outcome"] = state.terminal
	_record["finalExposure"] = state.contact.exposure
	_record["peakExposure"] = maxi(_record.peakExposure,state.contact.exposure)
	if DETECTION.find(state.contact.detection) > DETECTION.find(_record.highestDetection):
		_record["highestDetection"] = state.contact.detection
	var nodes: Dictionary = state.nodes
	_record["cameras"] = {"active":nodes.activeCameras, "total":nodes.totalCameras,
		"destroyed":nodes.destroyedCameras, "blackout":nodes.blackout,
		"suppressed":nodes.totalCameras - nodes.activeCameras - nodes.destroyedCameras}
	var jobs: Dictionary = state.contracts
	_record["contracts"] = {"core":jobs.core, "cleared":jobs.cleared.duplicate(),
		"history":jobs.history.duplicate(), "side":jobs.side, "sideState":jobs.sideState,
		"daemon":"daemon" in state.gates, "moderate":"moderate" in state.gates,
		"exit":state.extraction.active}
	var build: Dictionary = state.build
	_record["upgrades"] = {"branch":build.branch, "specialization":build.specialization,
		"perks":build.perks.duplicate(), "milestones":build.milestones}
	if _record.has("density"):
		var pulse: Dictionary = state.get("pulse", {})
		_record.density.peakEnemies = maxi(_record.density.peakEnemies, pulse.get("enemies", []).size())
		var pcount: int = pulse.get("projectiles", []).size() + pulse.get("patternProjectiles", []).size()
		_record.density.peakProjectiles = maxi(_record.density.peakProjectiles, pcount)


func finish(state_digest: String, abandoned := false) -> Dictionary:
	if not _record or _record.has("stateDigest") or abandoned != (_record.outcome == ""):
		return {}
	if state_digest.length() != 64 or state_digest != state_digest.to_lower():
		return {}
	for digit in state_digest:
		if digit not in "0123456789abcdef":
			return {}
	if abandoned:
		_record["outcome"] = "abandoned"
	_record["eventsDigest"] = _trace.finish().hex_encode()
	_record["stateDigest"] = state_digest
	return _record.duplicate(true)


# No user strings or award labels. This projection is not a verification result.
static func share(record: Dictionary) -> String:
	if typeof(record.get("schema")) != TYPE_STRING or record.schema != SCHEMA or typeof(record.get("identity")) != TYPE_DICTIONARY:
		return ""
	var mode: Variant = record.identity.get("mode")
	var outcome: Variant = record.get("outcome")
	var peak: Variant = record.get("highestDetection")
	var date: Variant = record.get("date")
	var ticks: Variant = record.get("durationTicks")
	for label in [mode,outcome,peak,date]:
		if typeof(label) != TYPE_STRING:
			return ""
	if mode not in ["quick","standard","daily"] or outcome not in ["extracted","death","abandoned","invalid"]:
		return ""
	if peak not in DETECTION or not Calendar.seed(date) or typeof(ticks) != TYPE_INT or ticks < 0:
		return ""
	@warning_ignore("integer_division")
	var seconds: int = ticks / 60
	@warning_ignore("integer_division")
	return "%s · %s · %s · %d:%02d · Peak %s" % [
		mode.capitalize(),outcome.capitalize(),date,seconds / 60,seconds % 60,peak.capitalize()]
