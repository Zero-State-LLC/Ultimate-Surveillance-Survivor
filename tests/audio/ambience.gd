extends SceneTree
## U-16 A02 A03 A14. District beds, Camera tracking, Exposure tension and the Lockdown siren
## follow snapshots only, respect mute, pause and reduced settings, and leave the state unchanged.
## A district border walked back and forth neither repeats the chime nor restarts a bed.
const Ambience := preload("res://ambience.gd")
const Soundscape := preload("res://soundscape.gd")
const Synth := preload("res://synth.gd")
const Mix := preload("res://mix.gd")
var failed := false
var amb

func _initialize():
	_run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)

func playing(voice) -> bool:
	return voice.playing and voice.volume_db > -60

# Every call checks that presentation leaves the snapshot and events exactly as given.
func show(state: Dictionary, events: Array, district: String, muted: bool, paused: bool, reduced := false):
	var given := var_to_bytes([state, events])
	amb.present(state, events, district, muted, paused, reduced)
	check(var_to_bytes([state, events]) == given, "Presentation changed its input at tick %d" % state.tick)

# True when a chime started since the last call: each play() makes a new playback.
var _heard_chime = null
func chimed() -> bool:
	if not amb._chime.playing:
		return false
	var playback = amb._chime.get_stream_playback()
	if playback == _heard_chime:
		return false
	_heard_chime = playback
	return true

# Hold one district for long enough to count as entered; returns the chimes it started.
func hold(state: Dictionary, district: String, ticks: int) -> int:
	chimed()
	var count := 0
	for i in ticks:
		state.tick += 1
		show(state, [], district, false, false)
		if chimed():
			count += 1
	return count

func _run():
	amb = Ambience.new()
	root.add_child(amb)
	var started := Time.get_ticks_msec()
	while not amb.prepared() and Time.get_ticks_msec() - started < 30000:
		await process_frame
	print("Ambience synthesis msec ", Time.get_ticks_msec() - started)
	if not amb.prepared():
		push_error("Ambience synthesis timed out")
		amb.shutdown()
		quit(1)
		return
	var camera := {"id":"71","x":2048,"y":256,"z":0,"contact":false,"confidence":0,"status":"active"}
	var state := {"tick":1, "player":{"id":"124","x":0,"y":0,"z":0},
		"contact":{"detection":"hidden","exposure":0,"cameras":[camera]}, "pulse":{"hp":100,"enemies":[]}}
	amb.set_gains(1.0, 1.0)
	show(state, [], "Transit Cut", true, false)
	await process_frame
	check(amb.voices().all(func(v): return not v.playing), "Muted ambience is silent")
	state.tick += 1
	show(state, [], "Transit Cut", false, false)
	await create_timer(0.5).timeout
	var bed: AudioStreamPlayer = amb._beds[amb._front]
	check(bed.playing and Synth.digest(bed.stream) == Synth.digest(Synth.render(Soundscape.bed("Transit Cut"))), "Transit Cut bed selected")
	check(bed.bus == Mix.AMBIENCE and amb._tracker.bus == Mix.EFFECTS and amb._tension.bus == Mix.EFFECTS, "Bed on the ambience bus, surveillance on effects")
	check(not amb._chime.playing, "No chime for the opening district")
	check(not amb._tension.playing and not amb._siren.playing and not amb._tracker.playing, "Quiet surveillance layers while Hidden")
	await create_timer(1.4).timeout
	check(playing(bed), "Bed fades in")
	var before_db: float = bed.volume_db
	amb.set_gains(0.5, 1.0)
	check(is_equal_approx(bed.volume_db, before_db + linear_to_db(0.5)), "Master level applies to ambience")
	amb.set_gains(1.0, 0.5)
	check(is_equal_approx(bed.volume_db, before_db + linear_to_db(0.5)), "Effects level applies to ambience")
	amb.set_gains(1.0, 1.0)
	# District change: chime, crossfade, old bed released.
	check(hold(state, "Phoenix Steps", 60) == 1, "District change chimes once")
	await create_timer(1.9).timeout
	var front: AudioStreamPlayer = amb._beds[amb._front]
	var back: AudioStreamPlayer = amb._beds[1 - amb._front]
	check(playing(front) and Synth.digest(front.stream) == Synth.digest(Synth.render(Soundscape.bed("Phoenix Steps"))), "Phoenix Steps bed in front")
	check(not back.playing, "Previous bed released after the crossfade")
	# Tracking clicks quicken with Confidence and follow the camera.
	var counts := []
	for confidence in [200, 900]:
		camera.contact = true
		camera.confidence = confidence
		var start: int = amb.clicks
		for i in 72:
			state.tick += 1
			show(state, [], "Phoenix Steps", false, false)
			show(state, [], "Phoenix Steps", false, false)
		counts.append(amb.clicks - start)
	check(counts[1] > counts[0] and counts[0] >= 3, "Tracking quickens with Confidence %s" % [counts])
	check(amb._tracker.position == Vector3(8, 1, 0), "Tracking sounds from the camera")
	camera.status = "suppressed"
	var held: int = amb.clicks
	for i in 30:
		state.tick += 1
		show(state, [], "Phoenix Steps", false, false)
	check(amb.clicks == held, "Suppressed camera stops tracking")
	camera.status = "active"
	camera.contact = false
	# Tension grows with Exposure.
	state.contact.exposure = 300
	state.tick += 1
	show(state, [], "Phoenix Steps", false, false)
	await create_timer(0.6).timeout
	var low_db: float = amb._tension.volume_db
	check(amb._tension.playing, "Tension sounds once Exposure builds")
	state.contact.exposure = 820
	state.contact.detection = "hunted"
	state.tick += 1
	show(state, [], "Phoenix Steps", false, false)
	await create_timer(1.2).timeout
	check(amb._tension.volume_db > low_db + 3 and amb._tension.pitch_scale > 1.0, "Tension louder and higher near Lockdown")
	check(not amb._siren.playing, "No siren before Lockdown")
	state.contact.exposure = 950
	state.contact.detection = "lockdown"
	state.tick += 1
	show(state, [], "Phoenix Steps", false, false)
	await process_frame
	check(amb._siren.playing and amb._siren.stream == amb._clips.siren, "Lockdown siren")
	show(state, [], "Phoenix Steps", false, false, true)
	await process_frame
	check(amb._siren.playing and amb._siren.stream == amb._clips.sirenSteady, "Reduced setting uses the steady siren")
	# Critical facts duck the ambience bus, then release.
	show(state, [{"eventType":"warning","primaryId":"200","secondaryId":"124"}], "Phoenix Steps", false, false)
	await process_frame
	check(Mix.layout()[Mix.AMBIENCE].db <= -9.0, "Warning ducks ambience")
	await create_timer(1.0).timeout
	check(Mix.layout()[Mix.AMBIENCE].db == 0.0, "Duck releases")
	# Stale batch: the same events presented every frame until the next move duck only once.
	state.tick += 1
	var batch := [{"tick":state.tick,"ordinal":0,"eventType":"warning","primaryId":"200","secondaryId":"124"}]
	var until := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < until:
		show(state, batch, "Phoenix Steps", false, false)
		await process_frame
	check(Mix.layout()[Mix.AMBIENCE].db == 0.0, "A batch already heard does not re-arm the duck")
	state.contact.exposure = 0
	state.contact.detection = "hidden"
	state.tick += 300
	show(state, [], "Phoenix Steps", false, false)
	await create_timer(1.0).timeout
	# Walking along a district border: the city view flips every quarter second.
	var bed_player: AudioStreamPlayer = amb._beds[amb._front]
	var bed_playback := bed_player.get_stream_playback()
	var flips := 0
	chimed()
	for i in 6:
		state.tick += 15
		show(state, [], "Civic Plaza" if i % 2 == 0 else "Phoenix Steps", false, false)
		if chimed():
			flips += 1
		await create_timer(0.25).timeout
	check(flips == 0, "Border flips do not chime, got %d" % flips)
	check(amb._beds[amb._front] == bed_player and bed_player.playing and bed_player.get_stream_playback() == bed_playback and amb._bed_level[amb._front] > 0.9,
		"Border flips keep the bed playing at full level")
	# Crossing and coming straight back: one chime, and the fading bed returns without restarting.
	var crossed := hold(state, "Civic Plaza", 60)
	check(amb._beds[amb._front] != bed_player and bed_player.playing, "Crossing fades the old bed out")
	crossed += hold(state, "Phoenix Steps", 60)
	check(crossed == 1, "Crossing back within a few seconds chimes once, got %d" % crossed)
	check(amb._beds[amb._front] == bed_player and bed_player.playing and bed_player.get_stream_playback() == bed_playback,
		"Coming back swaps the fading bed in without restarting it")
	await create_timer(1.8).timeout
	# Pause, then resume where the bed was, fading back in.
	var held_at: float = bed_player.get_playback_position()
	show(state, [], "Phoenix Steps", false, true)
	await process_frame
	check(not bed_player.playing, "Pause stops the bed")
	show(state, [], "Phoenix Steps", false, false)
	check(bed_player.playing and bed_player.get_playback_position() >= held_at - 0.05, "Resume continues the bed from %.2f s, got %.2f s" % [held_at, bed_player.get_playback_position()])
	check(bed_player.volume_db < Ambience.BED_DB - 20, "Resume fades the bed back in, got %.1f dB" % bed_player.volume_db)
	state.contact.exposure = 950
	state.contact.detection = "lockdown"
	state.tick += 1
	show(state, [], "Phoenix Steps", false, false)
	# Pause and mute silence everything; resume restores.
	show(state, [], "Phoenix Steps", false, true)
	await process_frame
	check(amb.voices().all(func(v): return not v.playing), "Pause silences ambience")
	show(state, [], "Phoenix Steps", false, false)
	await process_frame
	check(amb._beds[amb._front].playing and amb._siren.playing, "Resume restores layers")
	amb.set_gains(0.0, 1.0)
	await process_frame
	check(amb.voices().all(func(v): return not v.playing), "Zero master stops ambience")
	state.tick += Ambience.CHIME_GAP
	var last_chime_before: int = amb._last_chime
	var silent_cross := hold(state, "Transit Cut", 60)
	check(amb._district == "Transit Cut" and silent_cross == 0 and amb._last_chime == last_chime_before,
		"Zero master commits district without chiming or burning chime cooldown")
	amb.set_gains(1.0, 1.0)
	var audible_cross := hold(state, "Civic Plaza", 60)
	check(audible_cross == 1, "Restoring master lets the next crossing chime immediately, got %d" % audible_cross)
	# Retry: tick rewinds, no stale chime or tracking schedule.
	var retry := {"tick":0, "player":{"id":"124","x":0,"y":0,"z":0},
		"contact":{"detection":"hidden","exposure":0,"cameras":[]}, "pulse":{"hp":100,"enemies":[]}}
	show(retry, [], "Residential Wedge", false, false)
	await process_frame
	check(not amb._chime.playing and not amb._siren.playing and amb._next_track == -1, "Retry starts clean")
	amb.shutdown()
	check(amb.voices().all(func(v): return not v.playing and v.stream == null), "Shutdown releases streams")
	check(Mix.layout()[Mix.AMBIENCE].db == 0.0, "Shutdown leaves the bus at unity")
	await create_timer(0.2).timeout
	amb.free()
	if not failed:
		print("PASS audio ambience")
	quit(int(failed))
