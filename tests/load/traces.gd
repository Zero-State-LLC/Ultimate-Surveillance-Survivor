extends SceneTree
## U-20 / A12 A15. One process, real accepted commands including frozen picks.
const Route := preload("res://route.gd")
const Departure := preload("res://departure.gd")
const TARGETS := ["phoenixSteps","serviceGate","transitExit"]


func cpu() -> int:
	# /proc/self/stat, fields 14 and 15 after the parenthesized command.
	var fields := FileAccess.open("/proc/self/stat",FileAccess.READ).get_line().rsplit(") ",true,1)[1].split(" ")
	return fields[11].to_int() + fields[12].to_int()


func resident() -> int:
	return FileAccess.open("/proc/self/statm",FileAccess.READ).get_line().split(" ")[1].to_int()


func _initialize():
	var folder := OS.get_cmdline_user_args()[0]
	var warm := Time.get_ticks_usec()
	while Time.get_ticks_usec()-warm < 60000000:
		if not play("phoenixSteps",""):
			quit(1)
			return
	print("warm_us ",Time.get_ticks_usec()-warm)
	for pad in TARGETS:
		if not play(pad,folder):
			quit(1)
			return
	print("PASS load traces")
	quit()


func play(pad: String, folder: String) -> bool:
	var route := Route.new()
	var driver := Departure.new()
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var start := Time.get_ticks_usec()
	if not route.operation("standard","20261212","chorus","assist"):
		return false
	var reset := Time.get_ticks_usec()-start
	var file: FileAccess
	if folder:
		file = FileAccess.open(folder.path_join(pad+".csv"),FileAccess.WRITE)
		if not file:
			return false
		file.store_line("tick,us,surface,enemies,warnings,events,rss_pages,static_bytes")
	start = Time.get_ticks_usec()
	var before := cpu()
	for i in 15000:
		var now := Time.get_ticks_usec()
		if not driver.advance(route,pad):
			return false
		var elapsed := Time.get_ticks_usec()-now
		if file:
			trace.update(JSON.stringify(route.events).to_utf8_buffer())
			var s := route.state
			var sample: bool = i%120 == 0 or route.complete()
			file.store_line("%d,%d,%s,%d,%d,%d,%d,%d" % [s.tick,elapsed,s.player.surface,
				s.pulse.enemies.size(),s.pulse.forecasts.size(),route.events.size(),
				resident() if sample else 0,OS.get_static_memory_usage() if sample else 0])
		if route.complete():
			break
	if route.state.terminal != "extracted" or route.state.extraction.active != pad:
		return false
	if file:
		file.close()
		print("trace ", JSON.stringify({"pad":pad,"ticks":route.clock(),"events":trace.finish().hex_encode(),
			"cpu":cpu()-before,"elapsed_us":Time.get_ticks_usec()-start,"reset_us":reset,
			"digest":route.kernel.digest(),"recipe":route.state.identity.recipeDigest}))
	return true
