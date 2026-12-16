extends SceneTree
## #24 U-15 A15. Exercise post-draw timing, never qualify hardware here.

func _initialize():
	_check.call_deferred()

func _draw():
	if DisplayServer.get_name() == "headless":
		await process_frame
		RenderingServer.force_draw()
	else:
		await RenderingServer.frame_post_draw

func _check():
	if not ResourceLoader.exists("res://review_metrics.gd"):
		print("FAIL missing review profiler")
		quit(1)
		return
	var metrics = load("res://review_metrics.gd").new()
	await _draw()
	metrics.begin("grid", "high", "20261212", 31, 1920, 1080)
	await _draw()
	metrics.sample(31)
	OS.delay_msec(5)
	await _draw()
	metrics.sample(32)
	var report: Dictionary = metrics.end()
	if report.get("frames", []).size() != 2 or report.scene != "grid" or report.seed != "20261212" \
			or report.first_tick != 31 or report.width != 1920 or report.height != 1080 or report.preset != "high":
		print("FAIL capture identity or interval count")
		quit(1)
		return
	var first: Dictionary = report.frames[0]
	var second: Dictionary = report.frames[1]
	if first.tick != 31 or first.delta_us <= 0 or second.tick != 32 or second.delta_us < 5000 \
			or report.wall_us.p50 != mini(first.delta_us, second.delta_us) \
			or report.wall_us.max != maxi(first.delta_us, second.delta_us):
		print("FAIL post-draw wall times")
		quit(1)
		return
	for percentile in ["p95", "p99", "p99_9"]:
		if report.wall_us.get(percentile) != report.wall_us.max:
			print("FAIL nearest rank ", percentile)
			quit(1)
			return
	if not report.has_all(["godot", "renderer", "driver", "release", "headless"]) \
			or not first.has_all(["draw_calls", "objects", "primitives", "video_bytes", "static_bytes", "rss_bytes"]):
		print("FAIL missing configuration or counters")
		quit(1)
		return
	if OS.get_name() == "Linux" and FileAccess.file_exists("/proc/self/status"):
		if typeof(first.rss_bytes) != TYPE_INT or first.rss_bytes <= 0 or first.rss_bytes % 1024 != 0:
			print("FAIL expected numeric Linux RSS in bytes")
			quit(1)
			return
	if OS.get_name() == "Windows":
		if typeof(first.rss_bytes) != TYPE_INT or first.rss_bytes <= 0 or first.rss_bytes % 1024 != 0:
			print("FAIL expected numeric Windows RSS in bytes")
			quit(1)
			return
		if typeof(report.get("rss_end_bytes")) != TYPE_INT or report.rss_end_bytes <= 0 or report.rss_end_bytes % 1024 != 0:
			print("FAIL expected numeric Windows rss_end_bytes")
			quit(1)
			return
	var MetricsScript = load("res://review_metrics.gd")
	if MetricsScript.parse_windows_tasklist_rss('"CivicPulse.exe","4242","Console","1","1,324,560 K"') != 1324560 * 1024:
		print("FAIL Windows tasklist US comma RSS parse")
		quit(1)
		return
	if MetricsScript.parse_windows_tasklist_rss('"CivicPulse.exe","4242","Console","1","845.120 KB"') != 845120 * 1024:
		print("FAIL Windows tasklist dot-grouped RSS parse")
		quit(1)
		return
	if MetricsScript.parse_windows_tasklist_rss('"CivicPulse.exe","4242","Console","1","1\u00a0024 K"') != 1024 * 1024:
		print("FAIL Windows tasklist NBSP-grouped RSS parse")
		quit(1)
		return
	if MetricsScript.parse_windows_tasklist_rss('"CivicPulse.exe","4242","Console","1","foo123 K"') != null:
		print("FAIL non-numeric Windows tasklist value accepted")
		quit(1)
		return
	if MetricsScript.parse_windows_tasklist_rss("INFO: No tasks are running") != null:
		print("FAIL invalid Windows tasklist line accepted")
		quit(1)
		return
	for gap in ["tick", "draw", "duplicate", "empty"]:
		metrics.begin("grid", "high", "20261212", 31, 1920, 1080)
		if gap != "empty":
			await _draw()
			metrics.sample(31)
			if gap == "draw":
				await _draw()
			await _draw()
			metrics.sample({"tick": 33, "draw": 32, "duplicate": 31}[gap])
		if not metrics.end().is_empty():
			print("FAIL invalid interval admitted ", gap)
			quit(1)
			return
	metrics.begin("/tmp/private", "high", "20261212", 31, 1920, 1080)
	await _draw()
	metrics.sample(31)
	if not metrics.end().is_empty():
		print("FAIL path admitted as scene label")
		quit(1)
		return
	print("PASS metrics")
	quit()
