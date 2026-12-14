extends SceneTree
## #29 A12 A15. Native Windows Vulkan Forward+ benchmark and sustained soak driver.
## Zero gameplay authority mutation: drives the production encounter scene through
## the same accepted-command seam as mapped controls, verifying exact U-14 digests.
const Departure := preload("res://departure.gd")
const TARGETS := ["phoenixSteps", "serviceGate", "transitExit"]
const INTERVAL_MS := 5000
const CSV_HEADER := "frame,tick,elapsed_ms,wall_us,poll_us,advance_us,present_us,render_cpu_us,render_gpu_us,draws,prims,vram_bytes,static_bytes,nodes,objects"

var game
var rid: RID
var out_dir := ""
var preset := "1440p_high"
var mode := "bench"
var warmup_ms := 60000
var observe_ms := 1800000
var cycles := 1
var max_fps := 0
var vsync_name := "disabled"
var stretch_name := "canvas_items"
var smoke_frames := 0
var smoke_batch := 256

var origin_ms := 0
var origin_unix_ms := 0
var steady_origin_ms := 0
var next_warmup_interval_ms := 0
var next_interval_ms := 0
var steady_intervals := 0
var interval_worst_us := 0
var global_frames := 0
var runs := 0
var active_pad := "warmup"
const ROW_STRIDE := 15
var _frame_buf := PackedInt64Array()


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
		return clock() == tick + 1


func _initialize():
	call_deferred("_run")


func _arg_value(args: PackedStringArray, flag: String, fallback: String) -> String:
	var idx := args.find(flag)
	if idx >= 0 and idx + 1 < args.size():
		return args[idx + 1]
	return fallback


func _parse_args() -> bool:
	var args := OS.get_cmdline_user_args()
	out_dir = _arg_value(args, "--out", "")
	if out_dir == "":
		push_error("native_bench.gd requires --out <directory>")
		return false
	preset = _arg_value(args, "--preset", "1440p_high")
	mode = _arg_value(args, "--mode", "bench")
	warmup_ms = _arg_value(args, "--warmup-ms", "60000").to_int()
	observe_ms = _arg_value(args, "--observe-ms", "1800000").to_int()
	cycles = maxi(1, _arg_value(args, "--cycles", "1").to_int())
	max_fps = maxi(0, _arg_value(args, "--max-fps", "0").to_int())
	vsync_name = _arg_value(args, "--vsync", "disabled")
	stretch_name = _arg_value(args, "--stretch", "canvas_items")
	smoke_frames = maxi(0, _arg_value(args, "--smoke-frames", "0").to_int())
	smoke_batch = maxi(1, _arg_value(args, "--smoke-batch", "256").to_int())
	return true


func _configure_display() -> Vector2i:
	var target := Vector2i(2560, 1440) if preset == "1440p_high" else Vector2i(1920, 1080)
	var win := root
	rid = win.get_viewport_rid()
	if stretch_name == "viewport":
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	else:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_size = Vector2i(1920, 1080)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(target)
	DisplayServer.window_set_position(Vector2i(0, 0))
	var vsync_mode := DisplayServer.VSYNC_DISABLED
	if vsync_name == "enabled":
		vsync_mode = DisplayServer.VSYNC_ENABLED
	elif vsync_name == "adaptive":
		vsync_mode = DisplayServer.VSYNC_ADAPTIVE
	elif vsync_name == "mailbox":
		vsync_mode = DisplayServer.VSYNC_MAILBOX
	DisplayServer.window_set_vsync_mode(vsync_mode)
	Engine.max_fps = max_fps
	RenderingServer.viewport_set_measure_render_time(rid, true)
	return target


func _sample_warmup_interval():
	var elapsed := Time.get_ticks_msec() - origin_ms
	if elapsed < next_warmup_interval_ms:
		return
	print("warmup_interval ", JSON.stringify({
		"ms": elapsed,
		"tick": game.course.clock(),
		"frames": global_frames,
		"static_bytes": OS.get_static_memory_usage(),
		"vram_bytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"nodes": get_node_count(),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"max_wall_us": interval_worst_us,
	}))
	interval_worst_us = 0
	next_warmup_interval_ms += INTERVAL_MS


func _sample_steady_interval(run_index: int):
	var now_ms := Time.get_ticks_msec()
	var steady_ms := now_ms - steady_origin_ms
	if steady_ms < next_interval_ms:
		return
	var vram := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	var stat := OS.get_static_memory_usage()
	var nodes := get_node_count()
	var objs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	print("interval ", JSON.stringify({
		"ms": steady_ms,
		"elapsed_ms": now_ms - origin_ms,
		"run": run_index,
		"pad": active_pad,
		"tick": game.course.clock(),
		"frames": global_frames,
		"static_bytes": stat,
		"vram_bytes": vram,
		"nodes": nodes,
		"objects": objs,
		"max_wall_us": interval_worst_us,
	}))
	interval_worst_us = 0
	steady_intervals += 1
	next_interval_ms += INTERVAL_MS


func _store_row(row_idx: int, frame_idx: int, tick: int, elapsed_ms: int,
		wall_us: int, poll_us: int, adv_us: int, pres_us: int,
		cpu_us: int, gpu_us: int, draws: int, prims: int,
		vram: int, stat: int, nodes: int, objs: int):
	var o := row_idx * ROW_STRIDE
	if o + ROW_STRIDE > _frame_buf.size():
		_frame_buf.resize(maxi(_frame_buf.size() * 2, (row_idx + 4096) * ROW_STRIDE))
	_frame_buf[o] = frame_idx
	_frame_buf[o + 1] = tick
	_frame_buf[o + 2] = elapsed_ms
	_frame_buf[o + 3] = wall_us
	_frame_buf[o + 4] = poll_us
	_frame_buf[o + 5] = adv_us
	_frame_buf[o + 6] = pres_us
	_frame_buf[o + 7] = cpu_us
	_frame_buf[o + 8] = gpu_us
	_frame_buf[o + 9] = draws
	_frame_buf[o + 10] = prims
	_frame_buf[o + 11] = vram
	_frame_buf[o + 12] = stat
	_frame_buf[o + 13] = nodes
	_frame_buf[o + 14] = objs


func _write_csv(filename: String, count: int) -> int:
	var start_us := Time.get_ticks_usec()
	var path := out_dir.path_join(filename)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open CSV for write: " + path)
		return -1
	file.store_line(CSV_HEADER)
	var chunk := PackedStringArray()
	for i in count:
		var o := i * ROW_STRIDE
		chunk.append("%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [
			_frame_buf[o], _frame_buf[o + 1], _frame_buf[o + 2], _frame_buf[o + 3], _frame_buf[o + 4],
			_frame_buf[o + 5], _frame_buf[o + 6], _frame_buf[o + 7], _frame_buf[o + 8], _frame_buf[o + 9],
			_frame_buf[o + 10], _frame_buf[o + 11], _frame_buf[o + 12], _frame_buf[o + 13], _frame_buf[o + 14]
		])
		if chunk.size() >= 512:
			file.store_string("\n".join(chunk) + "\n")
			chunk.clear()
	if not chunk.is_empty():
		file.store_string("\n".join(chunk) + "\n")
	file.close()
	return Time.get_ticks_usec() - start_us


func _start_standard_operation():
	game._open_picker("standard")
	game._selection.kit = game.KITS.find("chorus")
	game._selection.difficulty = 0
	game.choosing = false
	game._launch()


func _run_warmup() -> bool:
	active_pad = "warmup"
	if _frame_buf.size() < 28000 * ROW_STRIDE:
		_frame_buf.resize(28000 * ROW_STRIDE)
	var warm_start_ms := Time.get_ticks_msec()
	var warm_frame := 0
	while Time.get_ticks_msec() - warm_start_ms < warmup_ms:
		_start_standard_operation()
		var driver := Driver.new()
		driver.game = game
		driver.state = game.course.state
		var tape := Departure.new()
		var prev_us := Time.get_ticks_usec()
		while not driver.complete() and driver.clock() < 15000 and Time.get_ticks_msec() - warm_start_ms < warmup_ms:
			await process_frame
			var now_us := Time.get_ticks_usec()
			var wall_us := now_us - prev_us
			prev_us = now_us
			game.journal.poll()
			var t1 := Time.get_ticks_usec()
			if not tape.advance(driver, "phoenixSteps"):
				return false
			var t2 := Time.get_ticks_usec()
			game._show_state()
			var t3 := Time.get_ticks_usec()
			var cpu_us := int(round(RenderingServer.viewport_get_measured_render_time_cpu(rid) * 1000.0))
			var gpu_us := int(round(RenderingServer.viewport_get_measured_render_time_gpu(rid) * 1000.0))
			var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			var vram := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
			var stat := OS.get_static_memory_usage()
			var nodes := get_node_count()
			var objs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
			var elapsed := Time.get_ticks_msec() - origin_ms
			interval_worst_us = maxi(interval_worst_us, wall_us)
			_store_row(warm_frame, warm_frame, driver.clock(), elapsed, wall_us,
				t1 - now_us, t2 - t1, t3 - t2, cpu_us, gpu_us,
				draws, prims, vram, stat, nodes, objs)
			warm_frame += 1
			global_frames += 1
			_sample_warmup_interval()
	var actual_warm_ms := Time.get_ticks_msec() - warm_start_ms
	var write_us := _write_csv("warmup.csv", warm_frame)
	if write_us < 0:
		return false
	# Establish a crisp post-warmup steady-state clock so zero warmup samples bleed into live buckets.
	steady_origin_ms = Time.get_ticks_msec()
	var steady_offset_ms := steady_origin_ms - origin_ms
	next_interval_ms = 0
	steady_intervals = 0
	interval_worst_us = 0
	print("warmup ", JSON.stringify({
		"warmup_ms": actual_warm_ms,
		"steady_offset_ms": steady_offset_ms,
		"frames": warm_frame,
		"csv": "warmup.csv",
		"csv_write_us": write_us,
	}))
	return true


func _play_run(run_index: int, pad: String) -> bool:
	active_pad = pad
	var reset_start := Time.get_ticks_usec()
	_start_standard_operation()
	var reset_us := Time.get_ticks_usec() - reset_start
	var driver := Driver.new()
	driver.game = game
	driver.state = game.course.state
	var tape := Departure.new()
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var run_frames := 0
	var prev_us := Time.get_ticks_usec()

	while not driver.complete() and driver.clock() < 15000:
		await process_frame
		var now_us := Time.get_ticks_usec()
		var wall_us := now_us - prev_us
		prev_us = now_us
		game.journal.poll()
		var t1 := Time.get_ticks_usec()
		if not tape.advance(driver, pad):
			return false
		var t2 := Time.get_ticks_usec()
		game._show_state()
		var t3 := Time.get_ticks_usec()
		trace.update(JSON.stringify(game.course.events).to_utf8_buffer())
		var cpu_us := int(round(RenderingServer.viewport_get_measured_render_time_cpu(rid) * 1000.0))
		var gpu_us := int(round(RenderingServer.viewport_get_measured_render_time_gpu(rid) * 1000.0))
		var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var vram := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		var stat := OS.get_static_memory_usage()
		var nodes := get_node_count()
		var objs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var elapsed := Time.get_ticks_msec() - origin_ms
		interval_worst_us = maxi(interval_worst_us, wall_us)
		_store_row(run_frames, global_frames, driver.clock(), elapsed, wall_us,
			t1 - now_us, t2 - t1, t3 - t2, cpu_us, gpu_us,
			draws, prims, vram, stat, nodes, objs)
		run_frames += 1
		global_frames += 1
		_sample_steady_interval(run_index)

		# Smoke mode only: after recording `smoke_frames` true 1:1 rendered frames,
		# finish the remainder of the tape in fast batches to verify full U-14 digests.
		if smoke_frames > 0 and run_frames >= smoke_frames:
			while not driver.complete() and driver.clock() < 15000:
				for _b in smoke_batch:
					if driver.complete() or driver.clock() >= 15000:
						break
					game.journal.poll()
					if not tape.advance(driver, pad):
						return false
					trace.update(JSON.stringify(game.course.events).to_utf8_buffer())
				game._show_state()
				await process_frame
				_sample_steady_interval(run_index)
			break

	if driver.state.terminal != "extracted" or driver.state.extraction.active != pad:
		return false
	while game.journal.busy():
		await process_frame
		game.journal.poll()
		game._show_state()
		_sample_steady_interval(run_index)
	var digest: String = game.course.kernel.digest()
	var ordered := trace.finish().hex_encode()
	if game.journal.last.get("stateDigest") != digest or game.journal.last.get("eventsDigest") != ordered:
		push_error("Journal digest mismatch on " + pad)
		return false
	var csv_name := "run_%02d_%s.csv" % [run_index, pad]
	var write_us := _write_csv(csv_name, run_frames)
	if write_us < 0:
		return false
	print("win ", JSON.stringify({
		"run": run_index,
		"pad": pad,
		"ticks": driver.clock(),
		"frames": run_frames,
		"digest": digest,
		"events": ordered,
		"ms": Time.get_ticks_msec() - origin_ms,
		"reset_us": reset_us,
		"csv": csv_name,
		"csv_write_us": write_us,
	}))
	return true


func _run():
	if not _parse_args():
		quit(2)
		return
	if DirAccess.dir_exists_absolute("user://ultimate-v3"):
		push_error("Profile directory must be fresh before native benchmark")
		quit(2)
		return
	var target_res := _configure_display()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.utc = func(): return "2026-12-13"
	game.quality = "high" if preset == "1440p_high" else "performance"
	game.home.hide()
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var fb := root.get_texture().get_image().get_size()
	var win_sz := DisplayServer.window_get_size()
	var ver := Engine.get_version_info()
	origin_ms = Time.get_ticks_msec()
	origin_unix_ms = int(round(Time.get_unix_time_from_system() * 1000.0))
	next_warmup_interval_ms = 0
	print("meta ", JSON.stringify({
		"preset": preset,
		"mode": mode,
		"smoke": smoke_frames > 0,
		"quality": game.quality,
		"os": OS.get_name(),
		"adapter_name": RenderingServer.get_video_adapter_name(),
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(),
		"adapter_api": RenderingServer.get_video_adapter_api_version(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"rendering_method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"target_size": [target_res.x, target_res.y],
		"window_size": [win_sz.x, win_sz.y],
		"fb_size": [fb.x, fb.y],
		"content_scale_mode": root.content_scale_mode,
		"scaling_3d_scale": root.scaling_3d_scale,
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
		"max_fps": Engine.max_fps,
		"engine": "Godot Engine v" + str(ver.string),
		"recipe_digest": game.course.world.recipeDigest,
		"origin_ticks_ms": origin_ms,
		"origin_unix_ms": origin_unix_ms,
	}))
	if not await _run_warmup():
		print("FAIL native_bench warmup")
		await game.silence()
		quit(1)
		return

	if smoke_frames > 0:
		if not await _play_run(0, "phoenixSteps"):
			print("FAIL native_bench smoke")
			await game.silence()
			quit(1)
			return
		runs = 1
	elif mode == "soak":
		var required_intervals := ceili(float(observe_ms) / float(INTERVAL_MS))
		while (Time.get_ticks_msec() - steady_origin_ms < observe_ms) or (steady_intervals < required_intervals) or (runs < TARGETS.size()):
			var pad: String = TARGETS[runs % TARGETS.size()]
			if not await _play_run(runs, pad):
				print("FAIL native_bench soak ", runs)
				await game.silence()
				quit(1)
				return
			runs += 1
	else:
		var total_runs := cycles * TARGETS.size()
		while runs < total_runs:
			var pad: String = TARGETS[runs % TARGETS.size()]
			if not await _play_run(runs, pad):
				print("FAIL native_bench run ", runs)
				await game.silence()
				quit(1)
				return
			runs += 1

	await game.silence()
	print("PASS native_bench ", runs)
	quit(0)
