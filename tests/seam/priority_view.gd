extends SceneTree
## CS-3 / M3. Read-only Transit Priority trip-strip projection, audio/caption cue, and HUD feedback.
const Route := preload("res://route.gd")
const Overlay := preload("res://overlay.gd")
const Signals := preload("res://signals.gd")
const Spatial := preload("res://spatial.gd")
const Soundscape := preload("res://soundscape.gd")
const Mix := preload("res://mix.gd")

var failed := false

func _initialize():
	_run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)

func _bait_cmd(r) -> Dictionary:
	var p: Dictionary = r.state.player
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	if r.state.build.pending:
		cmd.choiceId = r.state.build.options[0]
	elif r.clock() < 106:
		cmd.moveX = 127
	elif r.clock() >= 346:
		if p.surface != "22":
			cmd.moveZ = 127
		else:
			var x: int = int(p.x) + 64 * 256
			var z: int = int(p.z) - 64 * 256
			if z < -22 * 256:
				cmd.moveZ = 127
			elif not _first_warn and x > -600:
				cmd.moveX = -127
				cmd.moveZ = 127
			elif _first_warn and x > -1080:
				cmd.moveX = -127
				cmd.moveZ = 127
			else:
				cmd.moveZ = 127
	return cmd

var _first_warn := 0

func _run():
	# 1. Baseline kernel run without presenters to pin authoritative digest & event stream.
	var base := Route.new()
	check(base.operation("standard","20261212","civicPulse","normal",false,true), "Baseline operation starts")
	_first_warn = 0
	while base.clock() < 1200 and not base.complete():
		var cmd := _bait_cmd(base)
		if not base.move(cmd):
			check(false, "Baseline step failed")
			break
		for e in base.events:
			if base.state.player.surface == "22" and e.eventType == "warning" and e.payload.kind == "cableCarCorrelator" and not _first_warn:
				_first_warn = e.tick
	var base_digest: String = base.kernel.digest()

	# 2. Same route presented through Overlay, Signals, and Spatial.
	var audio = Spatial.new()
	root.add_child(audio)
	var started := Time.get_ticks_msec()
	while not audio.prepared() and Time.get_ticks_msec() - started < 20000:
		await process_frame
	if not audio.prepared():
		push_error("Cue synthesis timed out")
		audio.shutdown()
		audio.free()
		quit(1)
		return

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 45.0
	root.add_child(cam)

	var overlay = Overlay.new()
	overlay.size = Vector2(1920, 1080)
	root.add_child(overlay)

	var hud = Signals.new()
	hud.size = Vector2(1920, 1080)
	root.add_child(hud)

	var r := Route.new()
	check(r.operation("standard","20261212","civicPulse","normal",false,true), "Presented operation starts")
	overlay.layout = r.world.recipe
	check(Overlay.visible_strips(r.state).is_empty(), "No strips on Residential Wedge (surface 21)")

	_first_warn = 0
	var seen_active := false
	var seen_trip := false
	var seen_suppressed := false
	var seen_restored := false
	var trip_tick := 0
	var inbound := ""
	var committed := ""

	while r.clock() < 1200 and not r.complete():
		var before: Dictionary = r.state.duplicate(true)
		var cmd := _bait_cmd(r)
		if not r.move(cmd):
			check(false, "Presented step failed")
			break
		var snap_bytes := var_to_bytes(r.state)
		var ev_bytes := var_to_bytes(r.events)

		for e in r.events:
			if r.state.player.surface == "22" and e.eventType == "warning" and e.payload.kind == "cableCarCorrelator" and not _first_warn:
				_first_warn = e.tick

		var p: Dictionary = r.state.player
		var focus := Vector3(p.x, p.y, p.z) / 256.0
		cam.look_at_from_position(focus + Vector3(0.0, 16.0, 16.0), focus, Vector3.UP)

		audio.present(before, r.state, r.events)
		hud.present(r.state, r.events, false, false)
		if p.surface == "22" and r.state.director.pending.get("kind")=="cableCarCorrelator" and not inbound:
			inbound = hud.captions().target
		if r.clock()==_first_warn:
			committed = hud.captions().target
		overlay.state = r.state
		overlay.queue_redraw()

		check(snap_bytes == var_to_bytes(r.state), "Presenters never mutate snapshot")
		check(ev_bytes == var_to_bytes(r.events), "Presenters never mutate events")

		if p.surface == "22":
			var strips: Array = Overlay.visible_strips(r.state)
			check(strips.size() == 1 and strips[0].id == "T1" and strips[0].reader == "74",
				"Transit Cut exposes strip T1 linked to reader 74")
			if strips.size() == 1:
				var strip: Dictionary = strips[0]
				if strip.status == "active" and not seen_trip:
					if not seen_active:
						seen_active = true
						var quad: PackedVector2Array = overlay.strip_quad(cam, strip)
						check(quad.size() == 4, "In-front strip projects to a 4-point quad")
						check(overlay.strip_quad(cam, strip, 0).is_empty(), "Zero half_z returns empty quad")
						var degen: Dictionary = strip.duplicate()
						degen["x1"] = degen["x0"]
						check(overlay.strip_quad(cam, degen).is_empty(), "Degenerate x0==x1 strip returns empty quad")
						var behind := Camera3D.new()
						root.add_child(behind)
						behind.look_at_from_position(focus + Vector3(0.0, 16.0, 16.0), focus + Vector3(0.0, 16.0, 32.0), Vector3.UP)
						check(overlay.strip_quad(behind, strip).is_empty(), "Behind-camera strip returns empty quad")
						behind.free()
						overlay.lenses = {"74": Vector3(strip.reader_pos.x, strip.reader_pos.y + 512, strip.reader_pos.z) / 256.0}
						overlay.queue_redraw()
						await process_frame
				elif strip.status == "suppressed" and seen_trip:
					seen_suppressed = true
				elif strip.status == "active" and seen_suppressed:
					seen_restored = true

		for e in r.events:
			if e.eventType == "transitPriority":
				seen_trip = true
				trip_tick = e.tick
				check(Soundscape.cue_key(e) == "priority", "Soundscape maps transitPriority to priority cue")
				check(Soundscape.cues().has("priority"), "Soundscape defines priority cue recipe")
				await physics_frame
				var played := false
				var on_effects := false
				for v in audio.find_children("*", "AudioStreamPlayer3D", false, false):
					if v.playing and v.stream == audio.clips.get("priority"):
						played = true
						on_effects = (v.bus == Mix.EFFECTS)
				check(played, "Spatial plays designed priority cue on transitPriority")
				check(on_effects, "Priority cue plays on Effects bus")
				check("PRIORITY" in audio.caption(), "Spatial caption announces PRIORITY, got: " + audio.caption())
				check(hud.disruption == "74   Priority" and hud.disruption_expiry == e.tick + 90,
					"Signals shows reader priority feedback, got: " + hud.disruption)
				check(hud.captions().feedback == "74   Priority",
					"Signals caption feedback reports priority, got: " + hud.captions().feedback)
				overlay.contrast = true
				overlay.queue_redraw()
				await process_frame
				overlay.contrast = false

	check(seen_active, "Saw active T1 strip on Transit Cut before trip")
	check(inbound == "Car 1.0 s · Aim left across strip T1 to shut CAM 74",
		"Teach the linked reader before the aim locks, keeping the arrival deadline. Saw " + inbound)
	check("Sidestep" in committed and "strip" in committed,"Respond to a committed charge. Saw " + committed)
	for tip in [inbound,committed]:
		check(hud.bold.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x<=686 and
			hud.bold.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,52).x<=1920,"Crossing cue width " + tip)
	check(seen_trip and trip_tick > 0, "Triggered transitPriority on Transit Cut bait route")
	check(seen_suppressed, "Saw T1 strip transition to suppressed reader state")
	check(seen_restored, "Saw T1 strip return to active reader state after 120 ticks")
	check(r.clock() >= trip_tick + 90 and hud.captions().feedback != "74   Priority",
		"Signals priority feedback expires after 90 ticks")
	check(r.kernel.digest() == base_digest, "M3 presentation preserves exact kernel digest")

	# Check Plaza strip P1, destroyed reader, and malformed missing-reader edge cases cleanly.
	var plaza_state: Dictionary = r.state.duplicate(true)
	plaza_state.player.surface = "23"
	var plaza_strips: Array = Overlay.visible_strips(plaza_state)
	plaza_state.player.x = 0
	plaza_state.player.z = 0
	plaza_state.pulse.forecasts = [{"kind":"cableCarCorrelator","surface":"23","spent":false}]
	plaza_state.director.pending = {}
	for mode in ["standard","daily","quick","tutorial"]:
		plaza_state.identity.mode = mode
		hud.operation = mode
		hud.present(plaza_state,[],false,false)
		check(("shut CAM 77" in hud.captions().target)==(mode in ["quick","tutorial"]),"P1 is an uncoached transfer for "+mode)
	check(plaza_strips.size() == 1 and plaza_strips[0].id == "P1" and plaza_strips[0].reader == "77",
		"Civic Plaza exposes strip P1 linked to reader 77")
	var edge_state: Dictionary = r.state.duplicate(true)
	edge_state.player.surface = "22"
	for node in edge_state.nodes.nodes:
		if node.id == "74":
			node.status = "destroyed"
	edge_state.strips.append({"id":"BAD","surface":"22","x0":-17408,"x1":-16640,"y":512,"z":12416})
	var edge_strips: Array = Overlay.visible_strips(edge_state)
	check(edge_strips.size() == 2 and edge_strips[0].status == "destroyed" and edge_strips[1].reader == "",
		"Destroyed reader and missing reader field handled safely")
	overlay.state = edge_state
	overlay.queue_redraw()
	await process_frame

	hud.free()
	overlay.free()
	cam.free()
	audio.shutdown()
	await create_timer(0.3).timeout
	audio.free()
	if not failed:
		print("PASS priority presentation")
	quit(int(failed))
