extends SceneTree
const Run := preload("res://sdk_run.gd")
const Library := preload("res://sdk_library.gd")
const Route := preload("res://route.gd")
const Pilot := preload("res://world_pilot.gd")

func _initialize():
	var db := Library.new()
	var route := Route.new()
	var run := Run.new()
	var pilot := Pilot.new()
	if not db.refresh() or not run.start(db,db.selection(),route,"quick","20261212","chorus","assist","2026-12-13"):
		quit(1)
		return
	for i in 13000:
		var choice: bool = route.state.build.pending!=""
		if not pilot.advance(route):
			quit(1)
			return
		if choice:
			break
	run.leave(route)
	var playback := Run.prepare(db,db.data.history[0])
	if not playback.ok or not run.replay(db,playback,route):
		print("FAIL recording ends on a choice")
		quit(1)
		return
	while run.watching:
		if not run.step(route):
			print("FAIL post-choice playback")
			quit(1)
			return
	print("PASS SDK choice followed by immediate exit ",route.clock())
	run.leave(route)
	quit()
