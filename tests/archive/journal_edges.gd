extends SceneTree
## #27 A11 A13. Behavioral regression tests at the Journal public seam:
## atomic in-memory state on failed commits, stale ghost isolation on begin(),
## profile-changed during background verification, interrupted verification &
## repeated retry, 50-run history cap, eligible vs unranked awards separation,
## and per-loadout best/ghost isolation.
const Archive := preload("res://archive.gd")
const Awards := preload("res://awards.gd")
const Journal := preload("res://journal.gd")
const Receipt := preload("res://receipt.gd")
const Route := preload("res://route.gd")
const Tape := preload("res://tape.gd")
const DATE := "2026-12-13"
const STEP := {"moveX": 127, "moveZ": 0, "dodge": false, "interact": false, "targetCycle": false, "choiceId": null}


class TapeOverflowAdapter extends RefCounted:
	signal accepted(command: Dictionary, decision: String)
	var inner: Route
	var state: Dictionary:
		get: return inner.state
	var events: Array:
		get: return inner.events
	var kernel: Variant:
		get: return inner.kernel

	func _init(route: Route) -> void:
		inner = route

	func clock() -> int:
		return inner.clock()

	func complete() -> bool:
		return inner.complete()

	func step_with_overflow(cmd: Dictionary) -> bool:
		if not inner.move(cmd):
			return false
		var over := cmd.duplicate()
		over["tick"] = Tape.MAX_TICKS + 1
		accepted.emit(over, "")
		return true


func _initialize() -> void:
	call_deferred("_run")


func _write(path: String, body: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(body)
	file.flush()
	file.close()


func _groot() -> String:
	return ProjectSettings.globalize_path(Archive.ROOT)


func _run_win(route: Route) -> bool:
	var drive := preload("res://departure.gd").new()
	while not route.complete() and route.clock() < 13000:
		if not drive.advance(route, "phoenixSteps"):
			return false
	return route.state.terminal == "extracted"


func _wait_poll(journal: Journal) -> Variant:
	var out: Variant = null
	while journal.busy():
		out = journal.poll()
		await process_frame
	return out


func _check() -> bool:
	if DirAccess.dir_exists_absolute(Archive.ROOT):
		push_error("Journal edge test requires an unused user profile")
		return false

	# 1. Failed save_preference() during an active run must NOT poison subsequent commits.
	var route := Route.new()
	if not route.operation("standard", "20261212", "chorus", "assist"):
		push_error("Could not start route 1")
		return false
	var journal := Journal.new()
	journal.begin(route, DATE, false)
	if journal.save_preference("settings", {"bad_float": 0.5}):
		push_error("Invalid float preference must be rejected")
		return false
	if not route.move(STEP):
		push_error("Step 1 failed")
		return false
	journal.leave(route)
	var after_poison := Archive.new().load()
	if after_poison.receipts.size() != 1 or after_poison.receipts[0].outcome != "abandoned":
		push_error("Failed save_preference poisoned in-memory profile and broke receipt commit")
		return false
	if not after_poison.preferences.is_empty():
		push_error("Failed preference leaked into committed profile")
		return false

	# 2. External concurrent update must cause save_preference() to fail closed (stale)
	#    without overwriting the external generation.
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	journal.begin(route, DATE, false)
	var ext := Archive.new()
	var ext_data := ext.load()
	ext_data.preferences["settings"] = {"enlarged": true}
	if not ext.commit(ext_data):
		push_error("External commit failed")
		return false
	if journal.save_preference("controls", {"dodge": 90}):
		push_error("Stale journal must not overwrite external profile generation")
		return false
	var reloaded := Archive.new().load()
	if reloaded.preferences != {"settings": {"enlarged": true}}:
		push_error("External generation preferences were altered by stale save_preference")
		return false
	journal.leave(route)

	# 3. Unranked (eligible=false) win saves receipt & best tape, but grants NO awards or Arc Loom.
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	journal.begin(route, DATE, false)
	if not _run_win(route) or not journal.busy():
		push_error("Unranked extraction did not trigger verification")
		return false
	await _wait_poll(journal)
	var unranked := Archive.new().load()
	if unranked.best_tapes.size() != 1 or journal.positions.size() != 12165 or journal.court < 1:
		push_error("Unranked verified win should publish local best & ghost")
		return false
	if Awards.has_loom(unranked.unlocks) or not Awards.labels(unranked.unlocks).is_empty():
		push_error("Unranked win must NOT grant awards or unlock Arc Loom")
		return false

	# 4. Calling begin() without prior leave() (both invalid date and different loadout)
	#    must immediately clear prior ghost positions & court (no stale ghost leak!).
	var other := Route.new()
	if not other.operation("standard", "20261212", "civicPulse", "assist"):
		return false
	journal.begin(other, "2026-02-29", true)
	if not journal.positions.is_empty() or journal.court != -1 or journal.message != "Invalid run date":
		push_error("Failed begin() leaked stale ghost positions/court from prior run")
		return false
	# Reload chorus ghost first, then switch directly to civicPulse without leave().
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	journal.begin(route, DATE, true)
	await _wait_poll(journal)
	if journal.positions.size() != 12165 or journal.court < 1:
		push_error("Expected chorus ghost to load")
		return false
	journal.begin(other, DATE, true)
	if journal.busy() or not journal.positions.is_empty() or journal.court != -1:
		push_error("Switching loadout via begin() without leave() leaked prior loadout ghost")
		return false
	journal.leave(other)

	# 5. Interrupted background verification + repeated retry (3x interrupt then clean verify).
	for attempt in 3:
		if not route.operation("standard", "20261212", "chorus", "assist"):
			return false
		journal.begin(route, DATE, true)
		if not journal.busy():
			push_error("Expected cold background verification on attempt " + str(attempt))
			return false
		journal.leave(route)
		if journal.busy() or not journal.positions.is_empty() or journal.court != -1:
			push_error("Interrupted verification left busy worker or stale ghost")
			return false
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	journal.begin(route, DATE, true)
	await _wait_poll(journal)
	if journal.positions.size() != 12165 or journal.court < 1:
		push_error("Repeated retry after interrupted verification failed to publish valid ghost")
		return false
	journal.leave(route)

	# 6. Profile changed externally during background verification must reject publishing stale ghost.
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	journal.begin(route, DATE, true)
	if not journal.busy():
		push_error("Expected busy worker for stale-profile test")
		return false
	var ext2 := Archive.new()
	var d2 := ext2.load()
	d2.preferences["external"] = 7
	if not ext2.commit(d2):
		push_error("External commit during background verify failed")
		return false
	await _wait_poll(journal)
	if not journal.positions.is_empty() or journal.court != -1 or journal.message != "Profile changed":
		push_error("Stale verification published ghost after external profile change: msg=" + journal.message)
		return false
	journal.leave(route)

	# 7. Eligible win with equal ticks (not beating existing best) MUST still unlock Arc Loom & awards!
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	journal.begin(route, DATE, true)
	await _wait_poll(journal)
	if not _run_win(route) or not journal.busy():
		push_error("Eligible win did not trigger verification")
		return false
	await _wait_poll(journal)
	var eligible_after := Archive.new().load()
	if not Awards.has_loom(eligible_after.unlocks) or Awards.labels(eligible_after.unlocks) != ["Arc Loom", "City Key", "Full Service"]:
		push_error("Eligible verified win failed to unlock Arc Loom / awards: " + str(Awards.labels(eligible_after.unlocks)))
		return false
	journal.leave(route)

	# 8. 50-run history cap: pre-populate 50 receipts, add 1 abandoned run -> capped at 50, oldest dropped.
	var cap_store := Archive.new()
	var cap_data := cap_store.load()
	cap_data.receipts.clear()
	for n in 50:
		cap_data.receipts.append({"marker": n + 1})
	if not cap_store.commit(cap_data):
		push_error("Could not seed 50 receipts")
		return false
	if not other.operation("standard", "20261212", "civicPulse", "assist"):
		return false
	journal.begin(other, DATE, false)
	if not other.move(STEP):
		return false
	journal.leave(other)
	var capped := Archive.new().load()
	if capped.receipts.size() != 50 or capped.receipts[0].get("marker") != 2 or capped.receipts[49].get("outcome") != "abandoned":
		push_error("50-run history cap failed: size=" + str(capped.receipts.size()) + " first=" + str(capped.receipts[0]))
		return false

	# 9. Corrupted best_tape entry on disk is rejected during load without crashing or publishing.
	var corrupt_store := Archive.new()
	var corrupt_data := corrupt_store.load()
	var key := JSON.stringify(route.state.identity).sha256_text()
	corrupt_data.best_tapes[key]["tape"] = "UT1:" + "0".repeat(64) + ":fe0000"
	if not corrupt_store.commit(corrupt_data):
		push_error("Could not write tampered tape for rejection test")
		return false
	if not route.operation("standard", "20261212", "chorus", "assist"):
		return false
	journal.begin(route, DATE, true)
	await _wait_poll(journal)
	if not journal.positions.is_empty() or journal.court != -1 or journal.message != "Replay rejected":
		push_error("Tampered best tape was not rejected cleanly: msg=" + journal.message)
		return false
	journal.leave(route)

	# 10. Over-cap (>216,000 tick tape limit) must become session-only: no receipt, best, or unlock saved.
	var before_overcap := Archive.new().load()
	var raw_route := Route.new()
	if not raw_route.operation("standard", "20261212", "civicPulse", "assist"):
		return false
	var adapter := TapeOverflowAdapter.new(raw_route)
	journal.begin(adapter, DATE, true)
	if not adapter.step_with_overflow(STEP):
		push_error("Overflow adapter step failed")
		return false
	journal.leave(adapter)
	if journal.last.is_empty() or Receipt.share(journal.last).is_empty():
		push_error("Over-cap session-only run should still compute shareable session summary")
		return false
	if Archive.new().load() != before_overcap:
		push_error("Over-cap run mutated persistent archive instead of staying session-only")
		return false

	# 11. Field training (tutorial) separation: running tutorial never mutates receipts, bests, or unlocks.
	var before_tutorial := Archive.new().load()
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game._open_picker("tutorial")
	game.choosing = false
	game._launch()
	for _t in 30:
		game._advance(STEP)
	await game.silence()
	game.queue_free()
	await process_frame
	if Archive.new().load() != before_tutorial:
		push_error("Field training (tutorial) mutated persistent archive")
		return false

	return true


func _run() -> void:
	var ok := await _check()
	print("PASS archive journal edges" if ok else "FAIL archive journal edges")
	quit(0 if ok else 1)
