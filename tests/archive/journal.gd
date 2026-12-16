extends SceneTree
const Route := preload("res://route.gd")
const Archive := preload("res://archive.gd")
const DATE := "2026-12-13"

var game

func check() -> bool:
	if DirAccess.dir_exists_absolute("user://ultimate-v3"):
		return false
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var journal = game.journal
	var route: Route = game.course
	if not route.operation("standard","20261212","chorus","assist"):
		return false
	journal.begin(route,DATE)
	var cmd := {"moveX":127,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
	if not route.move(cmd):
		return false
	journal.leave(route)
	var records: Dictionary = Archive.new().load()
	if records.receipts.size()!=1 or records.receipts[0].outcome!="abandoned" or records.best_tapes:
		return false
	game.utc = func(): return DATE
	game._open_picker("standard")
	game._selection.kit = game.KITS.find("chorus")
	game._selection.difficulty = 0
	game.choosing = false
	game._launch()
	var drive := preload("res://departure.gd").new()
	while not route.complete() and route.clock()<13000:
		if not drive.advance(route,"phoenixSteps"):
			return false
	if route.state.terminal!="extracted" or not journal.busy():
		return false
	while journal.busy():
		journal.poll()
		await process_frame
	records = Archive.new().load()
	if records.receipts.size()!=2 or records.best_tapes.size()!=1 or journal.positions.size()!=12165 or journal.court<1:
		return false
	if not preload("res://awards.gd").has_loom(records.unlocks):
		return false
	if records.receipts[1].stateDigest!=route.kernel.digest():
		return false
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_LEFT_STICK
	game._input(button)
	if not journal.busy():
		return false
	while journal.busy():
		game._physics_process(1.0/60)
		await process_frame
	if not game.rehearsal or not game.gate.paused or game.course.clock()<=0:
		return false
	var rehearsal := preload("res://departure.gd").new()
	while not game.course.complete() and game.course.clock()<13000:
		if not rehearsal.advance(game.course,"phoenixSteps"):
			return false
	if game.course.state.terminal!="extracted" or journal.busy() or Archive.new().load()!=records:
		return false
	journal.leave(game.course)
	# Start a cold playback, then change kit before it can publish.
	var fresh = load("res://journal.gd").new()
	route.operation("standard","20261212","chorus","assist")
	fresh.begin(route,DATE)
	var started: bool = fresh.busy()
	fresh.leave(route)
	route.operation("standard","20261212","civicPulse","assist")
	fresh.begin(route,DATE)
	fresh.poll()
	fresh.leave(route)
	return started and not fresh.busy() and fresh.positions.is_empty() and Archive.new().load().receipts.size()==2

func _initialize():
	call_deferred("_run")

func _run():
	var ok: bool = await check()
	if game:
		await game.silence()
	print("PASS archive journal" if ok else "FAIL archive journal")
	quit(0 if ok else 1)
