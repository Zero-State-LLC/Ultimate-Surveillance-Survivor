extends SceneTree
const Kit := preload("res://sdk_kit.gd")
const Library := preload("res://sdk_library.gd")
const Run := preload("res://sdk_run.gd")
const Route := preload("res://route.gd")

func _initialize():
	var db := Library.new()
	var run := Run.new()
	var route := Route.new()
	if not db.refresh() or not db.install(Kit.template("harbor")).ok:
		return fail("install")
	var h := Kit.sha(Kit.template("harbor"))
	if not db.enable(h).ok or not run.start(db,db.selection(),route,"quick","20261212","chorus","assist","2026-12-16"):
		return fail("start")
	if db.remove(h).ok:
		return fail("mid-run mutation")
	var pilot := preload("res://world_pilot.gd").new()
	while not route.complete() and route.clock()<16000:
		if not pilot.advance(route):
			return fail("move")
	if route.state.terminal!="extracted" or db.data.history.size()!=1:
		return fail("terminal "+run.message)
	var original: Dictionary = db.data.history[0].duplicate(true)
	run.leave(route)
	if not db.remove(h).ok or Run.prepare(db,original).ok or db.data.history.size()!=1:
		return fail("missing")
	if not db.install(Kit.template("harbor")).ok:
		return fail("restore")
	var retried := Library.new()
	if not retried.refresh():
		return fail("refresh")
	var check := Run.prepare(retried,retried.data.history[0])
	if not check.ok or not run.replay(retried,check,route):
		return fail("replay start")
	while run.watching:
		if not run.step(route):
			return fail(run.message)
	if not run.verified or retried.data.history.size()!=1 or DirAccess.dir_exists_absolute("user://ultimate-v3"):
		return fail("isolation")
	print("PASS SDK replay ",original.lock.set," ",original.receipt.stateDigest," ",original.receipt.eventsDigest," ",original.receipt.durationTicks)
	var out := FileAccess.open("user://verified.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(original))
	out.close()
	run.leave(route)
	quit()

func fail(what: String):
	print("FAIL ",what)
	quit(1)
