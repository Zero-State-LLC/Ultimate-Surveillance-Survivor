extends SceneTree
## #26 #27 A06 A13. Eligibility is supplied by the shell after replay verification.
const Awards := preload("res://awards.gd")
const Receipt := preload("res://receipt.gd")
const Route := preload("res://route.gd")


func win() -> Dictionary:
	var run := Route.new()
	var logbook := Receipt.new()
	var driver := preload("res://departure.gd").new()
	if not run.operation("standard","20261212","chorus","assist") or not logbook.begin(run.state,"2026-12-13"):
		return {}
	while not run.complete() and run.clock() < 12164:
		if not driver.advance(run,"phoenixSteps") or not logbook.observe(run.state,run.events):
			return {}
	if run.kernel.digest() != "4653bc29bf7a3fb7fd3735d868faec84ecd90026b1335e49ecf58239aeeb634c":
		return {}
	return logbook.finish(run.kernel.digest())


func standard(record: Dictionary) -> bool:
	var profile := {"practice":{"intro":true}}
	var original := record.duplicate(true)
	if Awards.has_loom(profile) or Awards.after_verified(profile,record,false) != profile:
		return false
	var earned := Awards.after_verified(profile,record,true)
	if not Awards.has_loom(earned) or Awards.medals(record) != ["City Key","Full Service"]:
		return false
	if Awards.labels(earned) != ["Arc Loom","City Key","Full Service"]:
		return false
	if Awards.after_verified(earned,record,true) != earned or record != original:
		return false
	earned.practice.clear()
	return profile == {"practice":{"intro":true}}


func invalid(record: Dictionary) -> bool:
	var profile := {"awards":{"standard":1,"unknown":"Private"}}
	if Awards.has_loom(profile) or Awards.labels(profile):
		return false
	for key in ["schema","outcome","identity","date","stateDigest","eventsDigest","durationTicks",
			"contracts","counters","cameras","upgrades"]:
		var broken := record.duplicate(true)
		broken.erase(key)
		if Awards.after_verified(profile,broken,true) != profile or Awards.medals(broken):
			return false
	for reason in ["death","abandoned","invalid"]:
		var failed := record.duplicate(true)
		failed.outcome = reason
		if Awards.medals(failed):
			return false
	for mode in ["practice","rehearsal","daily","PRIVATE"]:
		var bad := record.duplicate(true)
		bad.identity.mode = mode
		if Awards.after_verified({},bad,true):
			return false
	var forbidden := record.duplicate(true)
	forbidden.contracts.exit = "serviceGate"
	forbidden.contracts.history.restore = "failed"
	if Awards.medals(forbidden):
		return false
	var stale := record.duplicate(true)
	stale.identity.rulesetVersion = "obsolete"
	if Awards.medals(stale):
		return false
	var bad_content := record.duplicate(true)
	bad_content.identity.contentVersion = "obsolete"
	if Awards.medals(bad_content):
		return false
	var bad_exposure := record.duplicate(true)
	bad_exposure.peakExposure = 100
	bad_exposure.finalExposure = 250
	if Awards.medals(bad_exposure):
		return false
	var incomplete := record.duplicate(true)
	incomplete.contracts.moderate = false
	return Awards.after_verified({},incomplete,true).is_empty()


# Projection fixtures exercise mode and badge combinations independently of replay verification.
func variants(record: Dictionary) -> bool:
	var profile := {}
	for mode in ["quick","daily"]:
		var run := Route.new()
		var seed := Receipt.Calendar.seed(record.date) if mode == "daily" else "20261212"
		if not run.operation(mode,seed,"chorus","normal"):
			return false
		var win_record := record.duplicate(true)
		win_record.identity = run.state.identity
		win_record.contracts.history = {}
		win_record.counters.damageTaken = 0
		win_record.damageCauses = {}
		win_record.cameras.merge({"blackout":true,"destroyed":win_record.cameras.total,"active":0},true)
		if mode == "quick":
			win_record.upgrades.milestones = 1
			win_record.upgrades.perks = ["vitality"]
		var label := "Express" if mode == "quick" else "Daily Dispatch"
		if Awards.medals(win_record) != [label,"Unscathed","Blackout"]:
			return false
		profile = Awards.after_verified(profile,win_record,true)
		if Awards.has_loom(profile) or profile.keys() != ["awards"]:
			return false
	profile = Awards.after_verified(profile,record,true)
	return Awards.has_loom(profile) and Awards.labels(profile) == [
		"Arc Loom","Express","City Key","Daily Dispatch","Full Service","Unscathed","Blackout"]


func _initialize():
	var record := win()
	var ok := not record.is_empty() and standard(record) and invalid(record) and variants(record)
	print("PASS archive awards" if ok else "FAIL archive awards")
	quit(0 if ok else 1)
