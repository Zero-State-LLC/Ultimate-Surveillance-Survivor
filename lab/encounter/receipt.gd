extends RefCounted
## U-18. One observer per operation. The kernel alone decides the terminal outcome.
const Calendar := preload("res://calendar.gd")
const Movement := preload("res://movement.gd")
const CIVIC := Movement.VERSIONS_CIVIC
const SCHEMA := "uss-receipt-001"
const CIVIC_SCHEMA := "uss-receipt-002"
const DETECTION := ["hidden","observed","tracked","hunted","lockdown"]
var _next_ordinal := -1
var _record := {}
var _trace := HashingContext.new()
var _warnings := {}


static func is_civic(id: Dictionary) -> bool:
	return id.get("rulesetVersion") == CIVIC.rulesetVersion


static func _valid_civic(id: Dictionary, date: String) -> bool:
	if id.size() != 12:
		return false
	for key in CIVIC:
		if not id.get(key) is String or id[key] != CIVIC[key]:
			return false
	if id.get("mode") not in ["quick","standard","daily"] or id.get("difficulty") not in ["assist","normal","hard"]:
		return false
	if id.get("loadout") not in preload("res://arsenal.gd").LOADOUTS or not preload("res://world_rng.gd").valid_seed(id.get("seed")):
		return false
	var digest: Variant = id.get("recipeDigest")
	if not digest is String or digest.length() != 64 or digest[0] in ["+","-"] \
			or not digest.is_valid_hex_number(false) or digest != digest.to_lower():
		return false
	var seed := Calendar.seed(date,true)
	return seed != "" and (id.mode != "daily" or (id.difficulty == "normal" and id.seed == seed))


static func civic_record(record: Dictionary) -> bool:
	return record.get("schema") is String and record.schema == CIVIC_SCHEMA \
		and record.get("identity") is Dictionary and record.get("date") is String \
		and _valid_civic(record.identity,record.date)


func begin(state: Dictionary, date: String) -> bool:
	if _record or state.get("tick") != 0 or not state.has("extraction"):
		return false
	var id: Variant = state.get("identity")
	if not id is Dictionary or not id.get("mode") is String or not id.get("seed") is String:
		return false
	var civic := is_civic(id)
	if civic:
		if not _valid_civic(id,date):
			return false
	else:
		var seed := Calendar.seed(date,false)
		if not seed or (id.mode == "daily" and id.seed != seed):
			return false
	_trace.start(HashingContext.HASH_SHA256)
	_record = {"schema":CIVIC_SCHEMA if civic else SCHEMA, "identity":id.duplicate(true), "date":date,
		"highestDetection":"hidden", "peakExposure":0, "damageCauses":{},
		"counters":{"shots":0,"dodges":0,"syncSpent":0,"defeated":0,"damageTaken":0,"damageDealt":0}}
	if civic:
		_record["incident"] = {"sent":0,"delivered":0,"cut":0,"report":{},"drop":{},
			"priority":{},"hit":{},"resets":0,"hold":0}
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
		if _record.has("incident"):
			_track(_record.incident,event,state.player.id)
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


# Keep one delivered report across hops. A later cut has a separate slot.
# Only a warning with the damage event's own attack ID can explain a hit.
func _track(facts: Dictionary, event: Dictionary, player: String):
	var data: Dictionary = event.payload
	match event.eventType:
		"alertEmitted":
			facts.sent += 1
		"alertDelivered","alertDropped":
			var packet := {"source":int(data.source),"sequence":data.sequence,"sent":data.emittedTick,
				"via":int(event.primaryId),"to":int(event.secondaryId),"tick":event.tick}
			if event.eventType == "alertDelivered":
				facts.delivered += 1
				if not facts.report or (facts.report.source == packet.source and facts.report.sequence == packet.sequence):
					facts.report = packet
			else:
				facts.cut += 1
				facts.drop = packet
		"transitPriority":
			facts.priority = {"source":int(event.primaryId),"reader":int(event.secondaryId),
				"tick":event.tick,"until":data.until,"restored":0}
		"nodeRestored":
			if facts.priority and facts.priority.reader == int(event.primaryId) and facts.priority.until == event.tick:
				facts.priority.restored = event.tick
		"warning":
			# At most three active role warnings and a boss forecast.
			if _warnings.size() >= 8:
				_warnings.erase(_warnings.keys().front())
			_warnings[data.id] = event.tick
		"damage":
			if event.secondaryId == player:
				facts.hit = {"kind":data.kind,"amount":data.amount,"tick":event.tick,
					"source":int(event.primaryId),"warned":_warnings.get(data.id,0)}
		"exitReset":
			facts.resets += 1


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
	if _record.has("incident"):
		_record.incident.hold = state.extraction.hold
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


static func _counts(data: Dictionary, fields: Array) -> bool:
	for key in fields:
		if not data.get(key) is int or data[key] < 0 or data[key] > 9999999:
			return false
	return true


# Private projection, separate from the clipboard allowlist. Use only fixed
# text and bounded numbers even when displaying a damaged local history.
static func incident(record: Dictionary) -> Dictionary:
	const Info := preload("res://overlay.gd")
	const EXITS := {"phoenixSteps":"Phoenix Steps","serviceGate":"Service Gate","transitExit":"Transit Exit"}
	if not civic_record(record) or not record.get("incident") is Dictionary:
		return {}
	var facts: Dictionary = record.incident
	if not _counts(facts,["sent","delivered","cut","resets","hold"]):
		return {}
	for key in ["report","drop","priority","hit"]:
		if not facts.get(key) is Dictionary:
			return {}
	var network := "%d reports  ·  %d delivered hops  ·  %d cut" % [facts.sent,facts.delivered,facts.cut]
	if facts.report:
		var report: Dictionary = facts.report
		if not _counts(report,["source","sequence","to","via","sent","tick"]):
			return {}
		network += "  /  Example  %d #%d → %d" % [report.source,report.sequence,report.to]
	var priority := ""
	if facts.priority:
		var trip: Dictionary = facts.priority
		if not _counts(trip,["source","reader","tick","until","restored"]) or trip.until <= trip.tick:
			return {}
		priority = "Car %d shut reader %d" % [trip.source,trip.reader]
		if trip.restored:
			if trip.restored != trip.until:
				return {}
			priority += "  ·  restored in %.1f s" % ((trip.restored-trip.tick)/60.0)
	var verdict := "Route withdrawn"
	var chain := "The route ended before extraction."
	var tip := "Break sight before the lens sends a report."
	match record.get("outcome"):
		"death":
			var hit: Dictionary = facts.hit
			if not _counts(hit,["source","tick","amount","warned"]) or hit.get("kind") not in Info.TYPES \
					or hit.tick != record.get("durationTicks") or hit.warned > hit.tick:
				return {}
			verdict = "Courier down  ·  Claim denied"
			chain = "%s %d" % [Info.TYPES[hit.kind],hit.source]
			if hit.warned:
				chain += " warned  →  %.2f s" % ((hit.tick-hit.warned)/60.0)
			chain += "  →  −%d HP" % hit.amount
			tip = Info.retry_hint(hit.kind)
		"extracted":
			if not record.get("contracts") is Dictionary or record.contracts.get("exit") not in EXITS:
				return {}
			verdict = "Extracted  ·  Permit granted"
			chain = "Moderate down  →  %s held %.1f s" % [EXITS[record.contracts.exit],facts.hold/60.0]
			var recent: Dictionary = facts.hit
			var finish: int = record.get("durationTicks",0) if record.get("durationTicks") is int else 0
			if recent.get("kind")=="sutroSignalWitch" and _counts(recent,["tick","amount","source","warned"]) \
					and finish-facts.hold < recent.tick and recent.tick<=finish and recent.warned<=recent.tick:
				tip = "Stay inside the ring. Step aside until the Witch shot passes."
			elif facts.resets:
				tip = "Step sideways inside the hold to keep your time."
			elif facts.priority:
				tip = "Cross while the reader shutter is down."
			elif facts.delivered:
				tip = "Suppress early. Sent reports can travel onward."
			else:
				tip = "Use cover again to keep reports from reaching town."
	return {"verdict":verdict,"chain":chain,"tip":tip,"network":network,"priority":priority}


# No user strings or award labels. This projection is not a verification result.
static func share(record: Dictionary) -> String:
	if not record.get("schema") is String or not record.get("identity") is Dictionary:
		return ""
	if is_civic(record.identity):
		if not civic_record(record):
			return ""
	elif record.schema != SCHEMA:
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
	if peak not in DETECTION or not Calendar.seed(date,is_civic(record.identity)) or typeof(ticks) != TYPE_INT or ticks < 0:
		return ""
	@warning_ignore("integer_division")
	var seconds: int = ticks / 60
	@warning_ignore("integer_division")
	return "%s · %s · %s · %d:%02d · Peak %s" % [
		mode.capitalize(),outcome.capitalize(),date,seconds / 60,seconds % 60,peak.capitalize()]
