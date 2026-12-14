extends SceneTree
## #29 A12 A15. Timed headless Linux presentation, one process and private profile.
const Departure := preload("res://departure.gd")
const TARGETS := ["phoenixSteps","serviceGate","transitExit"]
const WARM := 60000
const OBSERVE := 1800000
var game
var origin := 0
var deadline := 0
var runs := 0
var frames := 0
var worst := 0


# Feed the same gameplay and feedback path as mapped controls.
class Driver extends RefCounted:
	var game
	var state: Dictionary

	func clock() -> int:
		return game.course.clock()

	func complete() -> bool:
		return game.course.complete()

	func move(command: Dictionary, decision := "") -> bool:
		var tick := clock()
		game.decision = decision
		game._advance(command)
		game.decision = ""
		state = game.course.state
		if command.choiceId != null:
			return clock() == tick and game.course.events.any(func(e): return e.eventType == "choicePicked")
		return clock() == tick+1


func _initialize():
	call_deferred("_run")


func sample():
	var elapsed := Time.get_ticks_msec()-origin
	if elapsed < deadline:
		return
	var rss := FileAccess.open("/proc/self/statm",FileAccess.READ).get_line().split(" ")[1].to_int()
	print("sample ",JSON.stringify({"ms":elapsed,"rss_pages":rss,"static":OS.get_static_memory_usage(),
		"nodes":get_node_count(),"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"run":runs,"tick":game.course.clock(),"frames":frames,"max_us":worst}))
	worst = 0
	deadline += 5000


func play(pad: String) -> bool:
	game._open_picker("standard")
	game._selection.kit = game.KITS.find("chorus")
	game._selection.difficulty = 0
	game.choosing = false
	game._launch()
	var driver := Driver.new()
	driver.game = game
	driver.state = game.course.state
	var tape := Departure.new()
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	while not driver.complete() and driver.clock() < 15000:
		await process_frame
		var start := Time.get_ticks_usec()
		game.journal.poll()
		if not tape.advance(driver,pad):
			return false
		game._show_state()
		worst = maxi(worst,Time.get_ticks_usec()-start)
		trace.update(JSON.stringify(game.course.events).to_utf8_buffer())
		frames += 1
		sample()
	if driver.state.terminal != "extracted" or driver.state.extraction.active != pad:
		return false
	while game.journal.busy():
		await process_frame
		game.journal.poll()
		game._show_state()
		sample()
	var digest: String = game.course.kernel.digest()
	var ordered := trace.finish().hex_encode()
	if game.journal.last.get("stateDigest") != digest or game.journal.last.get("eventsDigest") != ordered:
		return false
	print("win ",JSON.stringify({"pad":pad,"ticks":driver.clock(),"digest":digest,"events":ordered,
		"ms":Time.get_ticks_msec()-origin,"frames":frames}))
	return true


func _run():
	if DirAccess.dir_exists_absolute("user://ultimate-v3"):
		quit(2)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.utc = func(): return "2026-12-13"
	game.home.hide()
	origin = Time.get_ticks_msec()
	print("start ",game.quality," ",Engine.max_fps)
	while Time.get_ticks_msec()-origin < WARM+OBSERVE or runs < TARGETS.size():
		if not await play(TARGETS[runs%TARGETS.size()]):
			print("FAIL soak ",runs," ",game.course.clock())
			await game.silence()
			quit(1)
			return
		runs += 1
	await game.silence()
	print("PASS soak ",runs)
	quit()
