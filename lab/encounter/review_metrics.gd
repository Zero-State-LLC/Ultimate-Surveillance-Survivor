extends RefCounted
## #24 U-15 A15. Baseline on the last warm-up draw. Sample after every subsequent draw.
var _report: Dictionary
var _previous_us: int
var _previous_frame: int

func _frame() -> int:
	# The dummy renderer leaves frames_drawn at zero even for force_draw.
	return Engine.get_process_frames() if DisplayServer.get_name() == "headless" else Engine.get_frames_drawn()

func begin(scene: String, preset: String, seed: String, first_tick: int, width: int, height: int):
	var label := RegEx.create_from_string(r"^[A-Za-z0-9][A-Za-z0-9 ._-]*\z")
	if not label.search(scene) or not label.search(preset) or not RegEx.create_from_string(r"^[0-9]+\z").search(seed):
		_report = {}
		return
	_report = {"scene": scene, "preset": preset, "seed": seed, "first_tick": first_tick,
		"godot": Engine.get_version_info().string, "release": OS.has_feature("release"),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"headless": DisplayServer.get_name() == "headless", "vsync": DisplayServer.window_get_vsync_mode(),
		"max_fps": Engine.max_fps,
		"width": width, "height": height, "frames": []}
	_previous_frame = _frame()
	_previous_us = Time.get_ticks_usec()

func sample(tick: int, idle := false, jobs := -1):
	var now := Time.get_ticks_usec()
	var current := _frame()
	if _report.is_empty() or tick != _report.first_tick + _report.frames.size() \
			or current != _previous_frame + 1 or now <= _previous_us:
		_report = {}
		return
	_previous_frame = current
	_report.frames.append({"stream_idle":idle,"active_jobs":jobs,"tick": tick, "frame": current, "delta_us": now - _previous_us,
		"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"static_bytes": OS.get_static_memory_usage(), "rss_bytes": _rss_bytes()})
	_previous_us = now

func end() -> Dictionary:
	if _report.is_empty() or _report.frames.is_empty():
		_report = {}
		return {}
	var times: Array[int] = []
	for frame in _report.frames:
		times.append(frame.delta_us)
	times.sort()
	_report.wall_us = {"p50": times[ceili(times.size() * 0.50) - 1],
		"p95": times[ceili(times.size() * 0.95) - 1],
		"p99": times[ceili(times.size() * 0.99) - 1],
		"p99_9": times[ceili(times.size() * 0.999) - 1], "max": times.back()}
	var result := _report
	_report = {}
	return result

# Emit only the numeric VmRSS field. Null means unavailable.
func _rss_bytes() -> Variant:
	if OS.get_name() != "Linux":
		return null
	var status := FileAccess.open("/proc/self/status", FileAccess.READ)
	if not status:
		return null
	for i in 64:
		if status.eof_reached():
			break
		var line := status.get_line()
		if line.begins_with("VmRSS:"):
			var fields := line.trim_prefix("VmRSS:").strip_edges().split(" ", false)
			if fields.size() == 2 and fields[1] == "kB" and fields[0].is_valid_int() and fields[0].to_int() > 0:
				return fields[0].to_int() * 1024
			break
	return null
