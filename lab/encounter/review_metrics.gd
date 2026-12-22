extends RefCounted
## #24 U-15 A15. Baseline on the last warm-up draw. Sample after every subsequent draw.
var _report: Dictionary
var _previous_us: int
var _previous_frame: int
var _win_rss_bytes: Variant = null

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
	_win_rss_bytes = _windows_rss_bytes() if OS.get_name() == "Windows" else null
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
		_win_rss_bytes = null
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
	if OS.get_name() == "Windows":
		result["rss_end_bytes"] = _windows_rss_bytes()
		result["working_set"] = "unavailable" if _win_rss_bytes == null or result.rss_end_bytes == null else "begin_end"
	_report = {}
	_win_rss_bytes = null
	return result

# Emit only the numeric VmRSS / WorkingSet field in bytes. Null means unavailable.
func _rss_bytes() -> Variant:
	if OS.get_name() == "Windows":
		return _win_rss_bytes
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

# Sample Windows process WorkingSet outside frame timing (called only in begin/end).
# The desktop utility can block indefinitely in a restricted session.
# Bound a single local read of this process, outside the timed interval. No
# user input, profile scripts or PATH lookup. No guessed RSS on failure.
static func _windows_rss_bytes() -> Variant:
	# The isolated Windows harness cannot launch child processes. When it opts in,
	# the parent samples GetProcessMemoryInfo on its own child handle. No kernel
	# access or timing input.
	if OS.get_environment("USS_RSS_MONITOR")=="process-handle-001":
		var path := OS.get_environment("TMP").path_join("working-set-%d.txt" % OS.get_process_id())
		if not FileAccess.file_exists(path) or absf(Time.get_unix_time_from_system()-FileAccess.get_modified_time(path))>3.0:
			return null
		var file := FileAccess.open(path,FileAccess.READ)
		if not file or file.get_length()>18:
			return null
		var sample := file.get_as_text()
		if not sample.is_valid_int() or sample.to_int()<=0 or sample.to_int()%1024:
			return null
		return sample.to_int()
	var root := OS.get_environment("SystemRoot")
	var exe := root.path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not root.is_absolute_path() or not FileAccess.file_exists(exe):
		return null
	var query := "[Console]::Write([Diagnostics.Process]::GetProcessById(%d).WorkingSet64)" % OS.get_process_id()
	var child := OS.execute_with_pipe(exe, ["-NoLogo","-NonInteractive","-NoProfile","-Command",query],false)
	if child.is_empty():
		return null
	var deadline := Time.get_ticks_msec() + 2500
	while OS.is_process_running(child.pid):
		if Time.get_ticks_msec() >= deadline:
			OS.kill(child.pid)
			return null
		OS.delay_msec(10)
	var value: String = child.stdio.get_buffer(64).get_string_from_ascii().strip_edges()
	return value.to_int() if value.is_valid_int() and value.to_int() > 0 else null


static func parse_windows_tasklist_rss(output: String) -> Variant:
	for raw_line in output.split("\n", false):
		var line := raw_line.strip_edges()
		if not line.begins_with("\"") or not line.ends_with("\""):
			continue
		var cols := line.substr(1, line.length() - 2).split("\",\"")
		if cols.size() < 5:
			continue
		var mem := cols[cols.size() - 1].strip_edges().to_upper()
		var num_part := ""
		if mem.ends_with(" KB"):
			num_part = mem.substr(0, mem.length() - 3).strip_edges()
		elif mem.ends_with(" K"):
			num_part = mem.substr(0, mem.length() - 2).strip_edges()
		else:
			continue
		var digits := ""
		var valid := true
		for ch in num_part:
			if ch >= "0" and ch <= "9":
				digits += ch
			elif ch in [",", ".", " ", "\u00a0"]:
				continue
			else:
				valid = false
				break
		if valid and digits.is_valid_int():
			var kb := digits.to_int()
			if kb > 0 and kb <= 1073741824:
				return kb * 1024
	return null
