extends SceneTree
## DENSITY-1 / DENSITY-2 / DENSITY-5 Native Hardware Qualification Benchmark.
## Runs 1,000 static MultiMesh instances AND 1,000 VAT-animated instances + 250
## MultiMesh projectiles on real hardware (RTX 5060 Ti 1440p High & 1080p Performance),
## recording frame distributions (p50/p95/p99/p99.9/max ms), draw calls, VRAM, Windows RSS,
## and an optional PNG capture for visual inspection.

const Metrics := preload("res://review_metrics.gd")

func _initialize():
	call_deferred("_run")

func _arg(args: PackedStringArray, flag: String, fallback: String) -> String:
	var idx := args.find(flag)
	return args[idx + 1] if idx >= 0 and idx + 1 < args.size() else fallback

func _run():
	var args := OS.get_cmdline_user_args()
	var preset := _arg(args, "--preset", "high")
	var out_png := _arg(args, "--screenshot", "")
	var frames := int(_arg(args, "--frames", "240"))
	var warmup := int(_arg(args, "--warmup", "60"))
	var count := int(_arg(args, "--instances", "1000"))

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

	# Build deterministic 1,000-entity horde spread around Civic Seam crossing.
	var px: int = game.course.state.player.x
	var py: int = game.course.state.player.y
	var pz: int = game.course.state.player.z
	var kinds := ["victorianVendor", "interceptorDrone", "fogAnalyticsCloud", "relayWarden", "autonomousInformant", "sutroSignalWitch"]
	var horde_ents := []
	for i in count:
		var ring := int(i / 40)
		var slot := i % 40
		var ang := TAU * float(slot) / 40.0 + float(ring) * 0.17
		var rad := (3.5 + float(ring) * 0.85) * 256.0
		horde_ents.append({
			"id": str(2000 + i),
			"kind": kinds[i % kinds.size()],
			"x": px + int(round(cos(ang) * rad)),
			"y": py,
			"z": pz + int(round(sin(ang) * rad)),
			"hp": 40,
			"aware": (i % 2) == 0,
			"casting": (i % 9) == 0,
			"hit": 0.6 if (i % 13) == 0 else 0.0,
		})

	var pshots := []
	for j in 250:
		var ang := TAU * float(j) / 250.0
		var rad := (2.2 + float(j % 12) * 0.85) * 256.0
		pshots.append({
			"hitTick": 0,
			"x": px + int(round(cos(ang) * rad)),
			"y": py,
			"z": pz + int(round(sin(ang) * rad)),
			"vx": int(round(cos(ang) * 108.0)),
			"vz": int(round(sin(ang) * 108.0)),
		})
	var proj_state := {"tick": 100, "pulse": {"projectiles": [], "forecasts": [], "patternProjectiles": pshots}}

	var focus := Vector3(float(px), float(py), float(pz)) / 256.0
	var win_sz: Vector2i = get_root().size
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
				game.projectiles.present(proj_state, false)
				game.spectacle.present(game.course.state, 0, preset, false, false)
			await RenderingServer.frame_post_draw
		metrics.begin(mode, preset, "20261212", 0, win_sz.x, win_sz.y)
		for f in frames:
			game.horde.present_synthetic(horde_ents, 100 if is_static else (200 + f), is_static, false, preset, focus)
			if not is_static:
				for ps in pshots:
					ps.x += int(ps.vx / 8)
					ps.z += int(ps.vz / 8)
				game.projectiles.present(proj_state, false)
				game.spectacle.present(game.course.state, 0, preset, false, false)
			await RenderingServer.frame_post_draw
			metrics.sample(f)
		var report := metrics.end()
		var last_f: Dictionary = report.frames.back() if not report.is_empty() else {}
		var wall: Dictionary = report.get("wall_us", {})
		results[mode] = {
			"preset": preset,
			"instances": game.horde.stats().visible_instances,
			"projectiles": game.projectiles.stats().visible if not is_static else 0,
			"chunks": game.horde.stats().active_chunks,
			"draw_calls": last_f.get("draw_calls", 0),
			"primitives": last_f.get("primitives", 0),
			"p50_ms": snappedf(float(wall.get("p50", 0)) / 1000.0, 0.001),
			"p95_ms": snappedf(float(wall.get("p95", 0)) / 1000.0, 0.001),
			"p99_ms": snappedf(float(wall.get("p99", 0)) / 1000.0, 0.001),
			"p99_9_ms": snappedf(float(wall.get("p99_9", 0)) / 1000.0, 0.001),
			"max_ms": snappedf(float(wall.get("max", 0)) / 1000.0, 0.001),
			"rss_first": report.frames[0].get("rss_bytes") if not report.is_empty() else null,
			"rss_end": report.get("rss_end_bytes"),
			"vram_end": last_f.get("video_bytes", 0),
			"adapter": RenderingServer.get_video_adapter_name(),
			"viewport": [win_sz.x, win_sz.y],
		}
		if mode == "vat_1000_proj_250" and out_png:
			var img: Image = get_root().get_texture().get_image()
			img.save_png(out_png)
			results[mode]["screenshot_size"] = [img.get_width(), img.get_height()]

	print("DENSITY_BENCH ", JSON.stringify(results))
	await game.silence()
	game.queue_free()
	await process_frame
	quit(0)
