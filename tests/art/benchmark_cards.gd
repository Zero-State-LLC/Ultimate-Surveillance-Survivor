extends SceneTree
## #24/#33 A03/A04/A14. Ten-scene-card benchmark capture and determinism harness
## matching docs/benchmark-protocol.md. Headless runs verify routes, chunk crossings,
## accessibility parity and retry without writing images; native Vulkan runs save
## stills, motion frames, crossings telemetry and manifest.json.

const SEED := "20261212"
var out_dir := ""
var preset := "high"
var headless := false
var manifest := {"cards": {}, "files": []}
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, msg: String):
	if not ok:
		print("FAIL benchmark ", msg)
		failed = true

func _parse_args():
	headless = DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
		elif args[i] == "--preset" and i + 1 < args.size():
			preset = args[i + 1]

func _draw_wait(_game):
	if headless:
		await process_frame
	else:
		await RenderingServer.frame_post_draw

func _settle(game):
	var reps := 1 if headless else 6
	for _i in reps:
		game._show_state()
		await _draw_wait(game)

func _save_png(game, name: String) -> bool:
	await _settle(game)
	if headless or out_dir.is_empty():
		return true
	var img: Image = game.get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name)
	if img.save_png(path) != OK:
		check(false, "save_png " + name)
		return false
	manifest.files.append({"name": name, "width": img.get_width(), "height": img.get_height(),
		"sha256": FileAccess.get_sha256(path)})
	return true

func _save_jpg(game, name: String) -> bool:
	game._show_state()
	await _draw_wait(game)
	if headless or out_dir.is_empty():
		return true
	var img: Image = game.get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name)
	if img.save_jpg(path, 0.92) != OK:
		check(false, "save_jpg " + name)
		return false
	manifest.files.append({"name": name, "width": img.get_width(), "height": img.get_height(),
		"sha256": FileAccess.get_sha256(path)})
	return true

func _reset_settings(game, q := ""):
	game.quality = preset if q.is_empty() else q
	game.enlarged = false
	game.reduced = false
	game.info.contrast = false
	game.signals.contrast = false
	game.gamepad = false
	game.choosing = false
	game.operation = ""
	game.network = true
	game.patrol = true
	game.workshop = false
	game.contracts = true
	game.kit = 1
	game.difficulty = 0

func run():
	_parse_args()
	if not headless and not out_dir.is_empty():
		if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
			print("FAIL cannot create output dir ", out_dir)
			quit(1)
			return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	if not headless:
		game.get_window().set_flag(Window.FLAG_NO_FOCUS, true)

	var win_size := DisplayServer.window_get_size()
	var vp_size := Vector2i(game.get_viewport().get_visible_rect().size)
	manifest.merge({
		"godot": Engine.get_version_info().string,
		"os": OS.get_name(),
		"cpu_count": OS.get_processor_count(),
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method", ""),
		"adapter": RenderingServer.get_video_adapter_name() if not headless else "headless",
		"vendor": RenderingServer.get_video_adapter_vendor() if not headless else "headless",
		"api_version": RenderingServer.get_video_adapter_api_version() if not headless else "headless",
		"window_size": [win_size.x, win_size.y],
		"viewport_size": [vp_size.x, vp_size.y],
		"stretch_mode": ProjectSettings.get_setting("display/window/stretch/mode", ""),
		"vsync": ProjectSettings.get_setting("display/window/vsync/vsync_mode", -1),
		"preset": preset,
		"seed": SEED,
		"headless": headless,
	}, true)

	await _card01_residential(game)
	await _card02_transit(game)
	await _card03_to_07_districts_and_bosses(game)
	await _card08_chunk_crossings(game)
	await _card09_accessibility(game)
	await _card10_quick_and_standard(game)

	manifest.recipe = game.course.world.recipeDigest
	if not headless and not out_dir.is_empty():
		var f := FileAccess.open(out_dir.path_join("manifest.json"), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(manifest, "  ") + "\n")
			f.flush()
		else:
			check(false, "write manifest.json")
	await game.silence()
	if failed:
		print("FAIL benchmark cards")
		quit(1)
		return
	print("PASS benchmark cards ", manifest.cards.size(), " files=", manifest.files.size(), " recipe=", manifest.recipe)
	quit()

## Card 1: Residential hero street, daylight/dusk, actual movement and cover occlusion.
func _card01_residential(game):
	_reset_settings(game)
	game.contracts = false
	game.patrol = false
	game.network = true
	check(game.reset(), "card01 reset")
	var m := 0
	for tick in range(1, 595):
		var axis := Vector2i.UP if tick <= 225 else Vector2i.RIGHT
		var before: Dictionary = game.course.state
		check(game.course.move({"moveX": axis.x * 127, "moveZ": axis.y * 127, "dodge": false,
			"interact": false, "targetCycle": false, "choiceId": null}), "card01 move")
		game._review_feedback(before)
		if tick == 550:
			await _save_png(game, "card01-residential-approach.png")
		elif tick == 574:
			await _save_png(game, "card01-residential-cutaway.png")
		elif tick == 594:
			await _save_png(game, "card01-residential-recovery.png")
		if tick >= 550 and (tick - 550) % 4 == 0:
			await _save_jpg(game, "card01-motion-%02d.jpg" % m)
			m += 1
	manifest.cards["card01"] = {"district": "Residential Wedge", "stills": 3, "motion": m,
		"digest": game.course.kernel.digest()}

## Card 2: Transit Cut crossing, foreground buildings, tram & crossing arms, legal traversal.
func _card02_transit(game):
	_reset_settings(game)
	check(game.reset(), "card02 reset")
	var tape := preload("res://journey.gd").new()
	var m := 0
	while game.course.clock() < 1710:
		var before: Dictionary = game.course.state
		if game.course.clock() < 1199 or before.build.pending:
			check(tape.advance(game.course), "card02 tape")
		else:
			check(game.course.move({"moveX": -127, "moveZ": 0, "dodge": false,
				"interact": false, "targetCycle": false, "choiceId": null}), "card02 west")
		game._review_feedback(before)
		var tick: int = game.course.clock()
		if tick == 935:
			await _save_png(game, "card02-transit-overview.png")
		elif tick == 1640:
			await _save_png(game, "card02-transit-crossing-arm.png")
		elif tick == 1680:
			await _save_png(game, "card02-transit-tram-pass.png")
		if tick >= 1615 and tick <= 1705 and tick % 10 == 5:
			await _save_jpg(game, "card02-motion-%02d.jpg" % m)
			m += 1
	manifest.cards["card02"] = {"district": "Transit Cut", "stills": 3, "motion": m,
		"digest": game.course.kernel.digest()}

## Cards 3-7: Civic Plaza, Service Seam, Grid Junction (Daemon), Authority Court, Phoenix Steps.
func _card03_to_07_districts_and_bosses(game):
	_reset_settings(game)
	check(game.reset(), "cards3-7 reset")
	var tour := preload("res://tour.gd").new()
	var c3m := 0
	var c4m := 0
	var c5m := 0
	var c3_dig := ""
	var c4_dig := ""
	var c5_dig := ""
	while game.course.clock() < 8460:
		var before: Dictionary = game.course.state
		check(tour.advance(game.course), "tour advance")
		game._review_feedback(before)
		var tick: int = game.course.clock()
		if tick == before.tick:
			continue
		# Card 3: Civic Plaza wave combat & surveillance
		if tick == 3015:
			await _save_png(game, "card03-civic-plaza-contact.png")
			c3_dig = game.course.kernel.digest()
		elif tick == 3600:
			await _save_png(game, "card03-civic-plaza-combat.png")
		if tick >= 3576 and tick < 3612 and tick % 3 == 0:
			await _save_jpg(game, "card03-motion-%02d.jpg" % c3m)
			c3m += 1
		# Card 4: Service Seam wet surfaces, rain, shadows, hazards
		if tick == 5400:
			await _save_png(game, "card04-service-seam-twilight.png")
			c4_dig = game.course.kernel.digest()
		elif tick == 5460:
			await _save_png(game, "card04-service-seam-rain.png")
		if tick >= 5400 and tick < 5448 and tick % 4 == 0:
			await _save_jpg(game, "card04-motion-%02d.jpg" % c4m)
			c4m += 1
		# Card 5: Grid Junction at night, Daemon rings, relay disruption, dense enemies
		if tick == 7720:
			await _save_png(game, "card05-grid-junction-relay.png")
		elif tick == 7740:
			await _save_png(game, "card05-grid-junction-daemon-ring.png")
			c5_dig = game.course.kernel.digest()
		elif tick == 8180:
			await _save_png(game, "card05-grid-junction-phase3.png")
		if tick >= 7716 and tick < 7752 and tick % 3 == 0:
			await _save_jpg(game, "card05-motion-%02d.jpg" % c5m)
			c5m += 1
	manifest.cards["card03"] = {"district": "Civic Plaza", "stills": 2, "motion": c3m, "digest": c3_dig}
	manifest.cards["card04"] = {"district": "Service Seam", "stills": 2, "motion": c4m, "digest": c4_dig}
	manifest.cards["card05"] = {"district": "Grid Junction", "stills": 3, "motion": c5m, "digest": c5_dig}

	# Card 6: Authority Court boss phases in motion, warning, impact, policy switch
	var appeal := preload("res://appeal.gd").new()
	var start := 0
	var c6m := 0
	var seen := {}
	while game.course.clock() < 14000 and not game.course.complete():
		var before: Dictionary = game.course.state
		if not appeal.advance(game.course):
			break
		game._review_feedback(before)
		var boss: Dictionary = game.course.state.moderate
		var tick: int = game.course.clock()
		if boss.status == "waiting":
			continue
		if start == 0:
			start = tick
		var elapsed := tick - start
		if elapsed < 36 and elapsed % 3 == 0:
			await _save_jpg(game, "card06-motion-%02d.jpg" % c6m)
			c6m += 1
		var key := ""
		if elapsed == 30:
			key = "card06-court-phase1-charge.png"
		elif boss.nextPolicy == "liberties":
			key = "card06-court-policy-switch.png"
		elif boss.policy == "liberties" and boss.forecast:
			key = "card06-court-liberties-volley.png"
		elif boss.phase == 3 and boss.forecast and tick < boss.vulnerableUntil:
			key = "card06-court-phase3-vulnerable.png"
		elif boss.status == "defeated":
			key = "card06-court-defeated.png"
		if not key.is_empty() and not seen.has(key):
			seen[key] = tick
			await _save_png(game, key)
		if boss.status == "defeated":
			break
	check(seen.size() == 5, "card06 all 5 Court phases")
	manifest.cards["card06"] = {"district": "Authority Court", "stills": seen.size(), "motion": c6m,
		"digest": game.course.kernel.digest()}

	# Card 7: Phoenix Steps waterfront, extraction hold, pressure & terminal card
	var dep := preload("res://departure.gd").new()
	var c7m := 0
	var c7s := 0
	while game.course.clock() < 12200 and not game.course.complete():
		var before: Dictionary = game.course.state
		check(dep.sidestep(game.course), "card07 sidestep")
		game._review_feedback(before)
		var tick: int = game.course.clock()
		if tick == 11850:
			await _save_png(game, "card07-phoenix-approach.png")
			c7s += 1
		elif tick == 12031:
			await _save_png(game, "card07-phoenix-hold-witch.png")
			c7s += 1
		elif tick == 12164:
			await _save_png(game, "card07-phoenix-extracted.png")
			c7s += 1
		if tick >= 12030 and tick < 12066 and tick % 3 == 0:
			await _save_jpg(game, "card07-motion-%02d.jpg" % c7m)
			c7m += 1
	check(game.course.state.terminal == "extracted", "card07 extracted")
	manifest.cards["card07"] = {"district": "Phoenix Steps", "stills": c7s, "motion": c7m,
		"digest": game.course.kernel.digest()}

## Card 8: 30s traversal across two chunk boundaries; separate clean timing pass + visual pass.
func _card08_chunk_crossings(game):
	_reset_settings(game)
	var recorder = load("res://crossings.gd").new()
	var timing_dir := (out_dir.path_join("card08-timing") if not headless and not out_dir.is_empty()
		else OS.get_user_data_dir().path_join("bench-c8-%d" % Time.get_ticks_usec()))
	check(await recorder.record(game, timing_dir), "card08 crossings timing pass")
	var timed_digest: String = game.course.kernel.digest()
	var report = JSON.parse_string(FileAccess.get_file_as_string(timing_dir.path_join("crossings.json")))
	check(report is Dictionary and report.crossings.size() == 2, "card08 two chunk crossings")

	# Separate replay pass with identical tape to capture stills + motion across both boundaries.
	_reset_settings(game)
	check(game.reset(), "card08 visual reset")
	var tour := preload("res://tour.gd").new()
	while game.course.clock() < 1199:
		var before: Dictionary = game.course.state
		check(tour.advance(game.course), "card08 prefix")
		game._review_feedback(before)
	var m := 0
	var stills := 0
	for tick in range(1200, 3000):
		var before: Dictionary = game.course.state
		var cmd := {"moveX": 127 if tick <= 2065 else 0, "moveZ": 0 if tick <= 2065 else -127,
			"dodge": false, "interact": false, "targetCycle": false, "choiceId": null}
		check(game.course.move(cmd), "card08 move")
		game._review_feedback(before)
		if tick == 1200:
			await _save_png(game, "card08-crossing-start.png")
			stills += 1
		elif tick == 2053:
			await _save_png(game, "card08-crossing-boundary1-2053.png")
			stills += 1
		elif tick == 2919:
			await _save_png(game, "card08-crossing-boundary2-2919.png")
			stills += 1
		elif tick == 2999:
			await _save_png(game, "card08-crossing-end.png")
			stills += 1
		if (tick >= 2041 and tick <= 2065 and tick % 4 == 1) or (tick >= 2907 and tick <= 2931 and tick % 4 == 3):
			await _save_jpg(game, "card08-motion-%02d.jpg" % m)
			m += 1
	check(game.course.kernel.digest() == timed_digest, "card08 timing vs capture digest parity")
	manifest.cards["card08"] = {"stills": stills, "motion": m, "digest": timed_digest,
		"crossings": report.crossings if report is Dictionary else [],
		"wall_us": report.wall_us if report is Dictionary else {}}

## Card 9: Accessibility comparison (Low/Performance, High, High Contrast, Reduced Motion, 200% Text)
## on the exact same tape and ticks, verifying identical kernel digests.
func _card09_accessibility(game):
	var variants := [
		{"name": "low", "quality": "performance", "contrast": false, "reduced": false, "enlarged": false},
		{"name": "high", "quality": "high", "contrast": false, "reduced": false, "enlarged": false},
		{"name": "contrast", "quality": "high", "contrast": true, "reduced": false, "enlarged": false},
		{"name": "reduced", "quality": "high", "contrast": false, "reduced": true, "enlarged": false},
		{"name": "text200", "quality": "high", "contrast": false, "reduced": true, "enlarged": true},
	]
	var ref_digest := ""
	var stills := 0
	var motion := 0
	for v in variants:
		_reset_settings(game, v.quality)
		game.contracts = false
		game.workshop = true
		game.enlarged = v.enlarged
		game.reduced = v.reduced
		game.info.contrast = v.contrast
		game.signals.contrast = v.contrast
		check(game.reset(), "card09 reset " + v.name)
		for tick in range(1, 21):
			var before: Dictionary = game.course.state
			check(game.course.move({"moveX": 0, "moveZ": 0, "dodge": false, "interact": false,
				"targetCycle": tick == 1, "choiceId": null}), "card09 move " + v.name)
			game._review_feedback(before)
			if v.name in ["high", "reduced"] and tick in [4, 8, 12, 16, 20]:
				await _save_jpg(game, "card09-%s-motion-%02d.jpg" % [v.name, tick])
				motion += 1
		var dig: String = game.course.kernel.digest()
		if ref_digest.is_empty():
			ref_digest = dig
		check(dig == ref_digest, "card09 digest parity " + v.name)
		await _save_png(game, "card09-workshop-%s.png" % v.name)
		stills += 1
	# Also capture matched 7740 Daemon ring across high, contrast, and text200 on one advance!
	_reset_settings(game, "high")
	check(game.reset(), "card09 daemon reset")
	var tour := preload("res://tour.gd").new()
	while game.course.clock() < 7740:
		var before: Dictionary = game.course.state
		check(tour.advance(game.course), "card09 daemon tour")
		game._review_feedback(before)
	var daemon_dig: String = game.course.kernel.digest()
	for v in variants:
		game.quality = v.quality
		game.enlarged = v.enlarged
		game.reduced = v.reduced
		game.info.contrast = v.contrast
		game.signals.contrast = v.contrast
		await _save_png(game, "card09-daemon7740-%s.png" % v.name)
		check(game.course.kernel.digest() == daemon_dig, "card09 daemon unchanged " + v.name)
		stills += 1
	manifest.cards["card09"] = {"stills": stills, "motion": motion,
		"workshop_digest": ref_digest, "daemon_digest": daemon_dig}

## Card 10: Quick and Standard run captures including both choice screens and retry.
func _card10_quick_and_standard(game):
	var stills := 0
	var motion := 0
	var mode_digests := {}
	for mode in ["quick", "standard"]:
		_reset_settings(game)
		game.run_seed = SEED
		check(game.reset(), "card10 backdrop reset " + mode)
		game._open_picker(mode)
		game._selection.kit = 1
		game._selection.difficulty = 0
		await _save_png(game, "card10-%s-picker.png" % mode)
		stills += 1
		game.choosing = false
		game._launch()
		var initial_digest: String = game.course.kernel.digest()
		check(game.course.clock() == 0, "card10 launch tick 0 " + mode)
		var input := {"moveX": 127, "moveZ": 0, "dodge": false, "interact": false,
			"targetCycle": true, "choiceId": null}
		var offered := false
		for tick in range(1, 360):
			input.moveX = 127 if tick <= 106 else 0
			var before: Dictionary = game.course.state
			check(game.course.move(input), "card10 move " + mode)
			game._review_feedback(before)
			input.targetCycle = false
			if tick == 45:
				await _save_png(game, "card10-%s-play.png" % mode)
				stills += 1
			if tick >= 30 and tick < 54 and tick % 4 == 2:
				await _save_jpg(game, "card10-%s-motion-%02d.jpg" % [mode, tick])
				motion += 1
			if game._offered():
				game.signals.hide()
				offered = true
				await _save_png(game, "card10-%s-choice.png" % mode)
				stills += 1
				break
		check(offered, "card10 offer screen reached " + mode)
		var choice_digest: String = game.course.kernel.digest()
		# Exercise Retry (reset back to tick 0 on the same mode/seed) and verify exact parity!
		check(game.reset(), "card10 retry reset " + mode)
		check(game.course.clock() == 0 and game.course.kernel.digest() == initial_digest,
			"card10 retry deterministic tick 0 " + mode)
		await _save_png(game, "card10-%s-retry.png" % mode)
		stills += 1
		mode_digests[mode] = {"initial": initial_digest, "choice": choice_digest}
	manifest.cards["card10"] = {"stills": stills, "motion": motion, "modes": mode_digests}
