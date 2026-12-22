extends RefCounted
## A06 A13. Local progression only, never an input to the encounter kernel.
const Receipt := preload("res://receipt.gd")
const Movement := preload("res://movement.gd")
const Seed := preload("res://world_rng.gd")
const Tape := preload("res://tape.gd")
const BADGES := {"quick":"Express","standard":"City Key","daily":"Daily Dispatch",
	"allJobs":"Full Service","noDamage":"Unscathed","blackout":"Blackout"}


# Verification owns the replay. Validate the envelope and facts consumed here.
static func _valid(record: Dictionary) -> bool:
	var civic := Receipt.civic_record(record)
	if civic:
		if record.size() != 16 or not record.get("incident") is Dictionary:
			return false
	elif record.size() != 15 or typeof(record.get("schema")) != TYPE_STRING or record.schema != Receipt.SCHEMA:
		return false
	if typeof(record.get("outcome")) != TYPE_STRING or record.outcome != "extracted":
		return false
	if not record.get("durationTicks") is int or record.durationTicks < 1 or record.durationTicks > Tape.MAX_TICKS:
		return false
	if typeof(record.get("highestDetection")) != TYPE_STRING or record.highestDetection not in Receipt.DETECTION:
		return false
	for exposure in ["peakExposure","finalExposure"]:
		if not record.get(exposure) is int or record[exposure] < 0 or record[exposure] > 1000:
			return false
	if record.finalExposure > record.peakExposure:
		return false
	for field in ["identity","contracts","upgrades","cameras","counters","damageCauses"]:
		if not record.get(field) is Dictionary:
			return false
	var id: Dictionary = record.identity
	if id.size() != 12 or not record.get("date") is String:
		return false
	if not civic:
		for key in Movement.VERSIONS:
			if id.get(key) != Movement.VERSIONS[key]:
				return false
	for digest in [id.get("recipeDigest"),record.get("stateDigest"),record.get("eventsDigest")]:
		if not digest is String or digest.length() != 64 or not digest.is_valid_hex_number(false) \
				or digest != digest.to_lower() or digest[0] in ["+","-"]:
			return false
	if id.get("mode") not in ["standard","quick","daily"] or not Seed.valid_seed(id.get("seed")):
		return false
	if id.get("loadout") not in ["civicPulse","chorus","afterimage","arcLoom"] or id.get("difficulty") not in ["assist","normal","hard"]:
		return false
	var seed := Receipt.Calendar.seed(record.date,civic)
	if not seed or (id.mode == "daily" and (id.seed != seed or id.difficulty != "normal")):
		return false
	var jobs: Dictionary = record.contracts
	if jobs.get("core") != "done" or jobs.get("cleared") != ["cache","pulse","disrupt"] or not jobs.get("history") is Dictionary:
		return false
	if not is_same(jobs.get("daemon"),true) or not is_same(jobs.get("moderate"),true):
		return false
	if jobs.get("exit") == "serviceGate" and jobs.history.get("restore") != "complete":
		return false
	if jobs.get("exit") == "transitExit" and jobs.history.get("token") != "complete":
		return false
	if jobs.get("exit") not in ["serviceGate","transitExit","phoenixSteps"]:
		return false
	var damage: Variant = record.counters.get("damageTaken")
	if not damage is int or damage < 0 or (damage == 0 and record.damageCauses):
		return false
	var cameras: Dictionary = record.cameras
	for key in ["total","destroyed","active","suppressed"]:
		if not cameras.get(key) is int or cameras[key] < 0:
			return false
	return cameras.total > 0 and cameras.total == cameras.active + cameras.suppressed + cameras.destroyed \
		and is_same(cameras.get("blackout"),cameras.destroyed == cameras.total)


static func _earned(record: Dictionary) -> Array:
	if not _valid(record):
		return []
	var earned := [record.identity.mode]
	if record.contracts.history == {"token":"complete","restore":"complete","rescue":"complete"}:
		earned.append("allJobs")
	if record.counters.damageTaken == 0:
		earned.append("noDamage")
	if record.cameras.blackout:
		earned.append("blackout")
	return earned


static func _owned(unlocks: Dictionary) -> Dictionary:
	var flags := {}
	var saved: Variant = unlocks.get("awards")
	if saved is Dictionary:
		for key in BADGES:
			if saved.get(key) is bool and saved[key]:
				flags[key] = true
	return flags


static func after_verified(unlocks: Dictionary, record: Dictionary, eligible: bool) -> Dictionary:
	var next := unlocks.duplicate(true)
	if eligible:
		var earned := _earned(record)
		if earned:
			var flags := _owned(unlocks)
			for key in earned:
				flags[key] = true
			next["awards"] = flags
	return next


static func has_loom(unlocks: Dictionary) -> bool:
	return _owned(unlocks).has("standard")


static func labels(unlocks: Dictionary) -> Array[String]:
	var owned := _owned(unlocks)
	var result: Array[String] = []
	if owned.has("standard"):
		result.append("Arc Loom")
	for key in owned:
		result.append(BADGES[key])
	return result


# Caller supplies only eligible, verified wins. No player-provided label is exposed.
static func medals(record: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for key in _earned(record):
		result.append(BADGES[key])
	return result
