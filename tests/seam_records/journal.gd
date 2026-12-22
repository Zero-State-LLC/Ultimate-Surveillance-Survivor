extends SceneTree
## #27 A11–13. Real accepted commands and a cold verification in a fresh profile.
const Archive := preload("res://archive.gd")
const Journal := preload("res://journal.gd")
const Route := preload("res://route.gd")
const Driver := preload("res://departure.gd")
const Awards := preload("res://awards.gd")
const Playback := preload("res://playback.gd")
const DATE := "2026-12-13"

func _initialize():
	check.call_deferred()

func settle(journal: Journal) -> Variant:
	var result: Variant = null
	while journal.busy():
		result = journal.poll()
		await process_frame
	return result

func run() -> bool:
	var store := Archive.new()
	if not OS.get_cmdline_user_args().has("--civic-seam") or not store.load() or store.status != "fresh":
		return false
	var route := Route.new()
	if not route.operation("standard","20261212","chorus","assist",false,true):
		return false
	var journal := Journal.new()
	journal.begin(route,DATE,true)
	var drive := Driver.new()
	while not route.complete() and route.clock()<14000:
		if not drive.sidestep(route):
			return false
	print("terminal ",route.state.terminal," at ",route.clock()," ticks, ",journal.message)
	if route.state.terminal != "extracted" or not journal.busy():
		return false
	await settle(journal)
	var data := store.load()
	if data.receipts.size()!=1 or data.best_tapes.size()!=1 or not Awards.has_loom(data.unlocks):
		print("no verified Civic best ",journal.message)
		return false
	var record: Dictionary = data.receipts.front()
	var entry: Dictionary = data.best_tapes.values().front()
	if entry.receipt != record or record.schema != "uss-receipt-002" or not entry.tape.begins_with("UT2:"):
		return false
	if journal.positions.size()!=route.clock()+1 or journal.court<1 or record.stateDigest!=route.kernel.digest():
		return false
	print("verified ",record.stateDigest," ",record.eventsDigest," ",record.incident)
	var legacy_wire: String = "UT1:" + entry.tape.substr(69).sha256_text() + ":" + entry.tape.substr(69)
	if Playback.verify(record,legacy_wire) or Playback.resume_court(record,legacy_wire,journal.court) != null:
		return false
	for field in ["rulesetVersion","contentVersion","arenaVersion","generatorVersion","profileVersion","replayVersion","commandVersion"]:
		var bad := record.duplicate(true)
		bad.identity[field] = "stale"
		if Playback.verify(bad,entry.tape):
			return false
	var collision := record.duplicate(true)
	collision.incident.cut += 1
	if Playback.verify(collision,entry.tape):
		return false
	journal.leave(route)
	var next := Route.new()
	if not next.operation("standard","20261212","civicPulse","assist",false,true):
		return false
	journal.begin(next,DATE,true)
	if journal.busy() or journal.positions or journal.court != -1:
		return false
	if not next.operation("standard","20261212","chorus","assist",false,true):
		return false
	journal.begin(next,DATE,true)
	if not journal.busy():
		return false
	journal.leave(next)
	if journal.busy() or journal.positions:
		return false
	journal.begin(next,DATE,true)
	await settle(journal)
	if journal.positions.size()!=entry.ticks+1 or journal.court<1:
		return false
	journal.rehearse()
	var prefix: Variant = await settle(journal)
	if not prefix or prefix.clock()!=journal.court or prefix.state.identity!=record.identity:
		return false
	journal.leave(next)
	if not Driver.new().advance(prefix,"phoenixSteps") or store.load()!=data:
		return false
	return true

func check():
	var ok := await run()
	print("PASS Civic journal" if ok else "FAIL Civic journal")
	quit(0 if ok else 1)
