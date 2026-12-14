extends SceneTree
## DENSITY-1 / DENSITY-2 / DENSITY-5 Native Hardware Qualification & Soak Benchmark.
## Runs 1,000 static MultiMesh instances AND 1,000 VAT-animated instances + 250
## MultiMesh projectiles on real hardware (RTX 5060 Ti 1440p High & 1080p Performance),
## or a continuous timed soak (--soak-seconds 1800) with zero-allocation histogram tracking,
## periodic 60s bucket telemetry, steady-state hitch (>100 ms) detection, Windows RSS/VRAM,
## and optional PNG + JSON artifact outputs.
## All horde placements are grounded on walkable recipe.surfaces outside recipe.solids.

const Metrics := preload("res://review_metrics.gd")
const HIST_BINS := 50000
const HIST_STEP_US := 10
const HITCH_US := 100000
const PROJ_WRAP_SQ := 12845056 # (14 * 256)^2 Q8

func _initialize():
	call_deferred("_run")

func _arg(args: PackedStringArray, flag: String, fallback: String) -> String:
	var idx := args.find(flag)
	return args[idx + 1] if idx >= 0 and idx + 1 < args.size() else fallback

static func _record_hist(hist: PackedInt32Array, overflow: Array[int], delta_us: int) -> void:
	var bin := int(delta_us / HIST_STEP_US)
	if bin < 0:
		bin = 0
	if bin < HIST_BINS:
		hist[bin] += 1
	else:
		overflow.append(delta_us)

static func _percentile_us(hist: PackedInt32Array, overflow: Array[int], total: int, q: float) -> int:
	if total <= 0:
		return 0
	var target := maxi(1, ceili(float(total) * q))
	var acc := 0
	for i in HIST_BINS:
		acc += hist[i]
		if acc >= target:
			return (i + 1) * HIST_STEP_US
	if overflow.is_empty():
		return HIST_BINS * HIST_STEP_US
	var sorted := overflow.duplicate()
	sorted.sort()
	var idx := clampi(target - acc - 1, 0, sorted.size() - 1)
	return sorted[idx]

func _write_json(path: String, data: Dictionary) -> void:
	if path.is_empty():
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  ") + "\n")
		f.close()

func _advance_projectiles(pshots: Array, px: int, pz: int) -> void:
	for ps in pshots:
		ps.x += int(ps.vx / 8)
		ps.z += int(ps.vz / 8)
		var dx: int = ps.x - px
		var dz: int = ps.z - pz
		if dx * dx + dz * dz > PROJ_WRAP_SQ:
			ps.x = ps.ox
			ps.z = ps.oz

func _cycle_horde(horde_ents: Array, base_x: PackedInt32Array, base_z: PackedInt32Array, frame_idx: int) -> void:
	# Continuously animate the closest 192 street units (visible active combat zone) so
	# GPU buffer uploads stay exercised every frame without dirtying far off-screen chunks.
	var active_count := mini(192, horde_ents.size())
	if active_count == 0:
		return
	var batch := mini(32, active_count)
	var offset := (frame_idx * batch) % active_count
	for k in batch:
		var idx := (offset + k) % active_count
		var ent: Dictionary = horde_ents[idx]
		var phase := (frame_idx + idx) % 24
		ent.x = base_x[idx] + (phase - 12) * 2
		ent.z = base_z[idx] + (((frame_idx * 3 + idx) % 24) - 12) * 2
		ent.aware = ((idx % 3) != 0)
		ent.casting = ((frame_idx + idx * 7) % 23) == 0
		ent.hit = 0.70 if ((frame_idx + idx * 17) % 53) == 0 else 0.0

static func _blocked_by_solid(x: int, z: int, solids: Array, pad: int) -> bool:
	for solid in solids:
		if x >= int(solid.x0) - pad and x <= int(solid.x1) + pad and z >= int(solid.z0) - pad and z <= int(solid.z1) + pad:
			return true
	return false

# Sample clean walkable street/plaza positions on recipe.surfaces outside recipe.solids.
func _build_street_horde(recipe: Dictionary, px: int, py: int, pz: int, count: int) -> Dictionary:
	var kinds := ["victorianVendor", "interceptorDrone", "fogAnalyticsCloud", "relayWarden", "autonomousInformant", "sutroSignalWitch"]
	var solids: Array = recipe.get("solids", [])
	var surfaces: Array = recipe.get("surfaces", [])
	var candidates := []
	var margin := 384 # 1.5 m inset from curb edge
	var solid_pad := 256 # 1.0 m clearance from walls/cover
	var step := 560 # ~2.19 m minimum spacing between adjacent units
	var clear_sq := 1152 * 1152 # 4.5 m clean tactical ring around courier

	for s in surfaces:
		var sx0: int = int(s.x0) + margin
		var sx1: int = int(s.x1) - margin
		var sz0: int = int(s.z0) + margin
		var sz1: int = int(s.z1) - margin
		var sy: int = int(s.y)
		if sx1 <= sx0 or sz1 <= sz0:
			continue
		var z := sz0
		var row := 0
		while z <= sz1:
			var x := sx0 + (step >> 1 if (row & 1) == 1 else 0)
			while x <= sx1:
				var dx := x - px
				var dz := z - pz
				var dsq := dx * dx + dz * dz
				if dsq >= clear_sq and not _blocked_by_solid(x, z, solids, solid_pad):
					candidates.append({"x": x, "y": sy, "z": dz + pz, "dsq": dsq})
				x += step
			z += step
			row += 1

	candidates.sort_custom(func(a, b): return a.dsq < b.dsq)

	var horde_ents := []
	var base_x := PackedInt32Array()
	var base_z := PackedInt32Array()
	base_x.resize(count)
	base_z.resize(count)

	for i in count:
		var ex: int
		var ey: int
		var ez: int
		if i < candidates.size():
			var pt: Dictionary = candidates[i]
			ex = pt.x
			ey = pt.y
			ez = pt.z
		else:
			# Overflow beyond open street grid falls back to far outer perimeter (>55 m).
			var extra := i - candidates.size()
			var ang := TAU * float(extra % 64) / 64.0
			var rad := (58.0 + float(int(extra / 64)) * 2.5) * 256.0
			ex = px + int(round(cos(ang) * rad))
			ey = py
			ez = pz + int(round(sin(ang) * rad))
		base_x[i] = ex
		base_z[i] = ez
		horde_ents.append({
			"id": str(2000 + i),
			"kind": kinds[i % kinds.size()],
			"x": ex,
			"y": ey,
			"z": ez,
			"hp": 40,
			"aware": (i % 3) != 0,
			"casting": (i % 19) == 0,
			"hit": 0.65 if (i % 47) == 0 else 0.0,
		})
	return {"ents": horde_ents, "base_x": base_x, "base_z": base_z, "grounded": mini(count, candidates.size())}

func _build_showcase_horde(px: int, py: int, pz: int) -> Array:
	var kinds := ["victorianVendor", "interceptorDrone", "fogAnalyticsCloud", "relayWarden", "autonomousInformant", "sutroSignalWitch"]
	var ents := []
	for i in kinds.size():
		var frac := float(i) / float(kinds.size() - 1) - 0.5
		var ex := px + int(round(frac * 12.0 * 256.0))
		var ez := pz - int(round(4.0 * 256.0)) + int(round(absf(frac) * 2.2 * 256.0))
		ents.append({
			"id": str(3000 + i),
			"kind": kinds[i],
			"x": ex,
			"y": py,
			"z": ez,
			"hp": 40,
			"aware": true,
			"casting": (i == 5),
			"hit": 0.0,
		})
	return ents

func _run():
	var args := OS.get_cmdline_user_args()
	var preset := _arg(args, "--preset", "high")
	var out_png := _arg(args, "--screenshot", "")
	var out_json := _arg(args, "--json-out", "")
	var frames := int(_arg(args, "--frames", "240"))
	var warmup := int(_arg(args, "--warmup", "60"))
	var warmup_sec := float(_arg(args, "--warmup-seconds", "0"))
	var soak_sec := float(_arg(args, "--soak-seconds", "0"))
	var bucket_sec := maxf(5.0, float(_arg(args, "--bucket-seconds", "60")))
	var count := int(_arg(args, "--instances", "1000"))
	var showcase := args.has("--showcase")

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.density_rules = true
	game.contracts = true
	game.network = true
	game.patrol = true
	game.quality = preset
	if not game.reset():
		print("FAIL reset")
		quit(1)
		return

	var px: int = game.course.state.player.x
	var py: int = game.course.state.player.y
	var pz: int = game.course.state.player.z
	var focus := Vector3(float(px), float(py), float(pz)) / 256.0
	var win_sz: Vector2i = get_root().size

	if showcase:
		game.course.state.pulse.enemies.clear()
		game._show_state()
		var line_ents := _build_showcase_horde(px, py, pz)
		var bolts := []
		for b in 6:
			var ang := -PI * 0.78 + float(b) * (PI * 0.56 / 5.0)
			var ox := px + int(round(cos(ang) * 2.4 * 256.0))
			var oz := pz + int(round(sin(ang) * 2.4 * 256.0))
			bolts.append({
				"hitTick": 0, "ox": ox, "oz": oz, "x": ox, "y": py, "z": oz,
				"vx": int(round(cos(ang) * 108.0)), "vz": int(round(sin(ang) * 108.0)),
			})
		var pstate := {"tick": 100, "pulse": {"projectiles": [], "forecasts": [], "patternProjectiles": bolts}}
		for f in 12:
			game.horde.present_synthetic(line_ents, 100 + f, false, false, preset, focus)
			game.projectiles.present(pstate, false)
			game.spectacle.present(game.course.state, 0, preset, false, false)
			await RenderingServer.frame_post_draw
		if not out_png.is_empty():
			var img: Image = get_root().get_texture().get_image()
			img.save_png(out_png)
		_write_json(out_json, {"showcase": true, "instances": line_ents.size(), "viewport": [win_sz.x, win_sz.y]})
		await game.silence()
		game.queue_free()
		await process_frame
		quit(0)
		return

	var built := _build_street_horde(game.course.world.recipe, px, py, pz, count)
	var horde_ents: Array = built.ents
	var base_x: PackedInt32Array = built.base_x
	var base_z: PackedInt32Array = built.base_z
	var grounded_count: int = built.grounded

	var pshots := []
	for j in 250:
		var ang := TAU * float(j) / 250.0
		var rad := (3.6 + float(j % 10) * 1.05) * 256.0
		var ox := px + int(round(cos(ang) * rad))
		var oz := pz + int(round(sin(ang) * rad))
		pshots.append({
			"hitTick": 0,
			"ox": ox,
			"oz": oz,
			"x": ox,
			"y": py,
			"z": oz,
			"vx": int(round(cos(ang) * 108.0)),
			"vz": int(round(sin(ang) * 108.0)),
		})
	var proj_state := {"tick": 100, "pulse": {"projectiles": [], "forecasts": [], "patternProjectiles": pshots}}

	# Dedicated wall-clock GPU/shader thermal warmup when requested (--warmup-seconds 60).
	var warmup_frames_done := 0
	var warmup_elapsed_s := 0.0
	if warmup_sec > 0.0:
		var w_start_us := Time.get_ticks_usec()
		var w_target_us := int(round(warmup_sec * 1000000.0))
		while true:
			_advance_projectiles(pshots, px, pz)
			game.horde.present_synthetic(horde_ents, 100 + warmup_frames_done, false, false, preset, focus)
			game.projectiles.present(proj_state, false)
			game.spectacle.present(game.course.state, 0, preset, false, false)
			await RenderingServer.frame_post_draw
			warmup_frames_done += 1
			var w_now_us := Time.get_ticks_usec() - w_start_us
			if warmup_frames_done >= warmup and w_now_us >= w_target_us:
				warmup_elapsed_s = snappedf(float(w_now_us) / 1000000.0, 0.001)
				break

	if soak_sec > 0.0:
		var total_hist := PackedInt32Array()
		total_hist.resize(HIST_BINS)
		total_hist.fill(0)
		var bucket_hist := PackedInt32Array()
		bucket_hist.resize(HIST_BINS)
		bucket_hist.fill(0)
		var total_overflow: Array[int] = []
		var bucket_overflow: Array[int] = []
		var hitches := []
		var buckets := []

		if warmup_sec <= 0.0:
			for w in warmup:
				_advance_projectiles(pshots, px, pz)
				game.horde.present_synthetic(horde_ents, 100 + w, false, false, preset, focus)
				game.projectiles.present(proj_state, false)
				game.spectacle.present(game.course.state, 0, preset, false, false)
				await RenderingServer.frame_post_draw
				warmup_frames_done += 1

		var rss_start: Variant = Metrics._windows_rss_bytes() if OS.get_name() == "Windows" else null
		var static_start := OS.get_static_memory_usage()
		var vram_start := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		var obj_start := int(Performance.get_monitor(Performance.OBJECT_COUNT))

		var soak_target_us := int(round(soak_sec * 1000000.0))
		var bucket_target_us := int(round(bucket_sec * 1000000.0))
		var soak_start_us := Time.get_ticks_usec()
		var prev_us := soak_start_us
		var next_bucket_us := soak_start_us + bucket_target_us
		var total_frames := 0
		var total_max_us := 0
		var total_min_us := 1 << 60
		var total_hitches_100ms := 0
		var b_frames := 0
		var b_max_us := 0
		var b_hitches_100ms := 0
		var bucket_idx := 0

		while true:
			_cycle_horde(horde_ents, base_x, base_z, total_frames)
			_advance_projectiles(pshots, px, pz)
			game.horde.present_synthetic(horde_ents, 200 + total_frames, false, false, preset, focus)
			game.projectiles.present(proj_state, false)
			game.spectacle.present(game.course.state, 0, preset, false, false)
			await RenderingServer.frame_post_draw
			var now_us := Time.get_ticks_usec()
			var dt_us := maxi(1, now_us - prev_us)
			prev_us = now_us
			total_frames += 1
			b_frames += 1
			total_max_us = maxi(total_max_us, dt_us)
			total_min_us = mini(total_min_us, dt_us)
			b_max_us = maxi(b_max_us, dt_us)
			_record_hist(total_hist, total_overflow, dt_us)
			_record_hist(bucket_hist, bucket_overflow, dt_us)
			if dt_us > HITCH_US:
				total_hitches_100ms += 1
				b_hitches_100ms += 1
				if hitches.size() < 64:
					hitches.append({
						"frame": total_frames,
						"elapsed_s": snappedf(float(now_us - soak_start_us) / 1000000.0, 0.001),
						"delta_ms": snappedf(float(dt_us) / 1000.0, 0.001),
					})

			var elapsed_us := now_us - soak_start_us
			if now_us >= next_bucket_us or elapsed_us >= soak_target_us:
				bucket_idx += 1
				var b_entry := {
					"bucket": bucket_idx,
					"elapsed_s": snappedf(float(elapsed_us) / 1000000.0, 0.001),
					"frames": b_frames,
					"p50_ms": snappedf(float(_percentile_us(bucket_hist, bucket_overflow, b_frames, 0.50)) / 1000.0, 0.001),
					"p95_ms": snappedf(float(_percentile_us(bucket_hist, bucket_overflow, b_frames, 0.95)) / 1000.0, 0.001),
					"p99_ms": snappedf(float(_percentile_us(bucket_hist, bucket_overflow, b_frames, 0.99)) / 1000.0, 0.001),
					"max_ms": snappedf(float(b_max_us) / 1000.0, 0.001),
					"hitches_over_100ms": b_hitches_100ms,
					"static_bytes": OS.get_static_memory_usage(),
					"vram_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
					"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
					"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
					"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				}
				buckets.append(b_entry)
				print("SOAK_BUCKET ", JSON.stringify(b_entry))
				bucket_hist.fill(0)
				bucket_overflow.clear()
				b_frames = 0
				b_max_us = 0
				b_hitches_100ms = 0
				next_bucket_us = now_us + bucket_target_us
			if elapsed_us >= soak_target_us:
				break

		var total_elapsed_s := snappedf(float(prev_us - soak_start_us) / 1000000.0, 0.001)
		var rss_end: Variant = Metrics._windows_rss_bytes() if OS.get_name() == "Windows" else null
		var static_end := OS.get_static_memory_usage()
		var static_peak := OS.get_static_memory_peak_usage()
		var vram_end := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		var obj_end := int(Performance.get_monitor(Performance.OBJECT_COUNT))

		var shot_sz := []
		if not out_png.is_empty():
			var img: Image = get_root().get_texture().get_image()
			img.save_png(out_png)
			shot_sz = [img.get_width(), img.get_height()]

		var soak_report := {
			"mode": "soak_vat_1000_proj_250",
			"preset": preset,
			"godot": Engine.get_version_info().string,
			"release": OS.has_feature("release"),
			"renderer": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"adapter": RenderingServer.get_video_adapter_name(),
			"focused": DisplayServer.window_is_focused() if DisplayServer.get_name() != "headless" else false,
			"viewport": [win_sz.x, win_sz.y],
			"warmup_frames": warmup_frames_done,
			"warmup_seconds": warmup_elapsed_s,
			"elapsed_seconds": total_elapsed_s,
			"frames": total_frames,
			"avg_fps": snappedf(float(total_frames) / maxf(0.001, total_elapsed_s), 0.01),
			"instances": game.horde.stats().visible_instances,
			"grounded_instances": grounded_count,
			"projectiles": game.projectiles.stats().visible,
			"chunks": game.horde.stats().active_chunks,
			"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"min_ms": snappedf(float(total_min_us) / 1000.0, 0.001),
			"p50_ms": snappedf(float(_percentile_us(total_hist, total_overflow, total_frames, 0.50)) / 1000.0, 0.001),
			"p95_ms": snappedf(float(_percentile_us(total_hist, total_overflow, total_frames, 0.95)) / 1000.0, 0.001),
			"p99_ms": snappedf(float(_percentile_us(total_hist, total_overflow, total_frames, 0.99)) / 1000.0, 0.001),
			"p99_9_ms": snappedf(float(_percentile_us(total_hist, total_overflow, total_frames, 0.999)) / 1000.0, 0.001),
			"max_ms": snappedf(float(total_max_us) / 1000.0, 0.001),
			"hitches_over_100ms": total_hitches_100ms,
			"hitch_samples": hitches,
			"rss_start_bytes": rss_start,
			"rss_end_bytes": rss_end,
			"static_start_bytes": static_start,
			"static_end_bytes": static_end,
			"static_peak_bytes": static_peak,
			"vram_start_bytes": vram_start,
			"vram_end_bytes": vram_end,
			"objects_start": obj_start,
			"objects_end": obj_end,
			"screenshot_size": shot_sz,
			"buckets": buckets,
		}
		_write_json(out_json, soak_report)
		print("DENSITY_SOAK ", JSON.stringify(soak_report))
		await game.silence()
		game.queue_free()
		await process_frame
		quit(0)
		return

	var results := {}
	for mode in ["static_1000", "vat_1000_proj_250"]:
		var is_static: bool = (mode == "static_1000")
		var metrics := Metrics.new()
		for w in warmup:
			game.horde.present_synthetic(horde_ents, 100 if is_static else (100 + w), is_static, false, preset, focus)
			if is_static:
				game.projectiles.reset()
				game.spectacle.reset()
			else:
				_advance_projectiles(pshots, px, pz)
				game.projectiles.present(proj_state, false)
				game.spectacle.present(game.course.state, 0, preset, false, false)
			await RenderingServer.frame_post_draw
		metrics.begin(mode, preset, "20261212", 0, win_sz.x, win_sz.y)
		var cpu_horde_us := 0
		var cpu_proj_us := 0
		var dirty_sum := 0
		for f in frames:
			var t_h0 := Time.get_ticks_usec()
			game.horde.present_synthetic(horde_ents, 100 if is_static else (200 + f), is_static, false, preset, focus)
			cpu_horde_us += Time.get_ticks_usec() - t_h0
			dirty_sum += int(game.horde.stats().dirty_uploads)
			if not is_static:
				var t_p0 := Time.get_ticks_usec()
				_advance_projectiles(pshots, px, pz)
				game.projectiles.present(proj_state, false)
				game.spectacle.present(game.course.state, 0, preset, false, false)
				cpu_proj_us += Time.get_ticks_usec() - t_p0
			await RenderingServer.frame_post_draw
			metrics.sample(f)
		var report := metrics.end()
		var last_f: Dictionary = report.frames.back() if not report.is_empty() else {}
		var wall: Dictionary = report.get("wall_us", {})
		var hitches_100 := 0
		for fr in report.get("frames", []):
			if int(fr.get("delta_us", 0)) > HITCH_US:
				hitches_100 += 1
		results[mode] = {
			"preset": preset,
			"warmup_seconds": warmup_elapsed_s,
			"warmup_frames": warmup_frames_done + warmup,
			"frames": frames,
			"instances": game.horde.stats().visible_instances,
			"grounded_instances": grounded_count,
			"projectiles": game.projectiles.stats().visible if not is_static else 0,
			"chunks": game.horde.stats().active_chunks,
			"dirty_uploads_total": dirty_sum,
			"cpu_horde_avg_ms": snappedf(float(cpu_horde_us) / float(maxi(1, frames)) / 1000.0, 0.001),
			"cpu_proj_avg_ms": snappedf(float(cpu_proj_us) / float(maxi(1, frames)) / 1000.0, 0.001),
			"draw_calls": last_f.get("draw_calls", 0),
			"primitives": last_f.get("primitives", 0),
			"p50_ms": snappedf(float(wall.get("p50", 0)) / 1000.0, 0.001),
			"p95_ms": snappedf(float(wall.get("p95", 0)) / 1000.0, 0.001),
			"p99_ms": snappedf(float(wall.get("p99", 0)) / 1000.0, 0.001),
			"p99_9_ms": snappedf(float(wall.get("p99_9", 0)) / 1000.0, 0.001),
			"max_ms": snappedf(float(wall.get("max", 0)) / 1000.0, 0.001),
			"hitches_over_100ms": hitches_100,
			"rss_first": report.frames[0].get("rss_bytes") if not report.is_empty() else null,
			"rss_end": report.get("rss_end_bytes"),
			"vram_end": last_f.get("video_bytes", 0),
			"adapter": RenderingServer.get_video_adapter_name(),
			"focused": DisplayServer.window_is_focused() if DisplayServer.get_name() != "headless" else false,
			"viewport": [win_sz.x, win_sz.y],
		}
		if mode == "vat_1000_proj_250" and out_png:
			var img: Image = get_root().get_texture().get_image()
			img.save_png(out_png)
			results[mode]["screenshot_size"] = [img.get_width(), img.get_height()]

	_write_json(out_json, results)
	print("DENSITY_BENCH ", JSON.stringify(results))
	await game.silence()
	game.queue_free()
	await process_frame
	quit(0)
