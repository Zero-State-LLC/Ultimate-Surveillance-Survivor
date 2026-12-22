extends Node
## U-16 / M09 environment and surveillance layers, driven only by snapshots, events and the
## district name the city view already reports. Never writes gameplay state.
## District bed: crossfading loop per district. Tracking: clicks from the most confident camera in
## contact, quicker as Confidence rises, scheduled on simulation ticks. Tension: a drone that grows
## with Exposure and rises in pitch toward the next threshold. Lockdown: a siren while latched.
## Visual twins already on screen: district name, Confidence meter and gold field rim, Exposure
## meter, Detection State. Synthesis runs on one low-priority worker, item by item.
## The city view names the nearest hub, so a border walk flips it every few steps: a new district
## counts only after it holds for DWELL ticks, chimes are CHIME_GAP apart, and a bed that is still
## fading out comes back where it is instead of restarting.
const Soundscape := preload("res://soundscape.gd")
const Synth := preload("res://synth.gd")
const Mix := preload("res://mix.gd")
const BED_DB := -15.0
const CHIME_DB := -17.0
const TENSION_DB := -15.0
const SIREN_DB := -19.0
const TRACK_DB := -13.0
const CROSSFADE := 1.6
const DWELL := 45
const CHIME_GAP := 240

var clicks := 0
var _render := Thread.new()
var _cancel := Semaphore.new()
var _mutex := Mutex.new()
var _finished: Array = []
var _clips := {}
var _beds: Array[AudioStreamPlayer] = []
var _bed_level: Array[float] = [0.0, 0.0]
var _bed_name: Array[String] = ["", ""]
var _front := 0
var _tension := AudioStreamPlayer.new()
var _siren := AudioStreamPlayer.new()
var _chime := AudioStreamPlayer.new()
var _tracker := AudioStreamPlayer3D.new()
var _gain := 0.0
var _enabled := false
var _reduced := false
var _district := ""
var _heard := ""
var _heard_since := -1
var _last_chime := -1000000
var _resume: Array[float] = [0.0, 0.0]
var _last_event := [-1, -1]
var _last_tick := -1
var _next_track := -1
var _tension_target := 0.0
var _tension_level := 0.0
var _pitch_target := 1.0
var _lockdown := false
var _duck := 0.0

func _ready():
	Mix.ensure()
	for i in 2:
		var bed := AudioStreamPlayer.new()
		bed.bus = Mix.AMBIENCE
		add_child(bed)
		_beds.append(bed)
	_chime.bus = Mix.AMBIENCE
	_tension.bus = Mix.EFFECTS
	_siren.bus = Mix.EFFECTS
	_tracker.bus = Mix.EFFECTS
	_tracker.unit_size = 12
	_tracker.max_db = 0
	for voice in [_chime, _tension, _siren, _tracker]:
		add_child(voice)
	_render.start(_compose, Thread.PRIORITY_LOW)

## Every voice this node owns, for teardown draining.
func voices() -> Array:
	return _beds + [_chime, _tension, _siren, _tracker]

## True once every bed and layer has been synthesized.
func prepared() -> bool:
	return _clips.size() == _order().size()

func set_gains(master: float, effects: float):
	_gain = linear_to_db(maxf(0.00001, clampf(master, 0, 1)*clampf(effects, 0, 1)))
	_mix()
	_apply()

func present(state: Dictionary, events: Array, district: String, muted: bool, paused: bool, reduced := false):
	_enabled = not muted and not paused
	_reduced = reduced
	var tick: int = state.get("tick", 0)
	if tick < _last_tick:
		reset()
	if district != _heard:
		_heard = district
		_heard_since = tick
	if district != _district and (_district == "" or tick - _heard_since >= DWELL):
		if _district != "" and _enabled and _gain > -80 and _clips.has("chime:" + district) and tick - _last_chime >= CHIME_GAP:
			_chime.stream = _clips["chime:" + district]
			_chime.play()
			_last_chime = tick
		_district = district
	var tension := Soundscape.tension(state)
	_tension_target = tension.level
	_pitch_target = tension.pitch
	_lockdown = tension.lockdown
	var camera := Soundscape.tracker(state)
	if camera.is_empty():
		_next_track = -1
	elif tick != _last_tick and (_next_track < 0 or tick >= _next_track):
		_next_track = tick + Soundscape.track_interval(int(camera.get("confidence", 0)))
		if _enabled and _clips.has("track") and _gain > -80:
			_tracker.position = Vector3(camera.get("x", 0), camera.get("y", 0), camera.get("z", 0))/256.0
			_tracker.stream = _clips.track
			_tracker.play()
			clicks += 1
	var player_id = state.get("player", {}).get("id")
	for event in events:
		if Soundscape.fresh(event, _last_event) and Soundscape.critical(event, player_id):
			_duck = Mix.HOLD
	if not _enabled:
		_duck = 0.0
	Mix.duck(Mix.AMBIENCE, Mix.depth(_duck))
	_last_tick = tick
	_select_bed()
	_mix()
	_apply()

func reset():
	_district = ""
	_heard = ""
	_heard_since = -1
	_last_chime = -1000000
	_last_event = [-1, -1]
	_last_tick = -1
	_next_track = -1
	_tension_target = 0.0
	_tension_level = 0.0
	_lockdown = false
	_duck = 0.0
	for i in 2:
		_bed_level[i] = 0.0
		_bed_name[i] = ""
		_resume[i] = 0.0
	for voice in voices():
		voice.stop()
	Mix.duck(Mix.AMBIENCE, 0.0)

func shutdown():
	_enabled = false
	set_process(false)
	if _render.is_started():
		_cancel.post()
		_render.wait_to_finish()
	for voice in voices():
		voice.stop()
		voice.stream = null
	Mix.duck(Mix.AMBIENCE, 0.0)

func _exit_tree():
	shutdown()

func _process(delta: float):
	_mutex.lock()
	var arrived := _finished
	_finished = []
	_mutex.unlock()
	for item in arrived:
		_clips[item[0]] = item[1]
	if _render.is_started() and not _render.is_alive():
		_render.wait_to_finish()
	_select_bed()
	if _enabled and _gain > -80:
		for i in 2:
			_bed_level[i] = move_toward(_bed_level[i], 1.0 if _bed_on(i) else 0.0, delta/CROSSFADE)
	_tension_level = move_toward(_tension_level, _tension_target, delta*0.8)
	_tension.pitch_scale = move_toward(_tension.pitch_scale, _pitch_target, delta*0.25)
	_duck = maxf(0.0, _duck - delta)
	Mix.duck(Mix.AMBIENCE, Mix.depth(_duck))
	_mix()
	_apply()

# Bring the current district's bed to the front once it exists.
func _select_bed():
	var key := "bed:" + _district
	if _district == "" or not _clips.has(key) or _bed_name[_front] == _district:
		return
	_front = 1 - _front
	if _bed_name[_front] == _district:
		return # Still this district's bed, fading out: it returns from where it is.
	_bed_name[_front] = _district
	_resume[_front] = 0.0
	_beds[_front].stop()
	_beds[_front].stream = _clips[key]

# Only the current district's bed is audible; any other fades out.
func _bed_on(i: int) -> bool:
	return i == _front and _bed_name[i] != "" and _bed_name[i] == _district

func _mix():
	for i in 2:
		_set_db(_beds[i], _gain + BED_DB + linear_to_db(maxf(0.00001, _bed_level[i])))
	_set_db(_chime, _gain + CHIME_DB)
	_set_db(_tension, _gain + TENSION_DB + linear_to_db(maxf(0.00001, _tension_level)))
	_set_db(_siren, _gain + SIREN_DB)
	_set_db(_tracker, _gain + TRACK_DB)

func _set_db(voice: Node, db: float):
	if not is_equal_approx(voice.volume_db, db):
		voice.volume_db = db

func _apply():
	var live := _enabled and _gain > -80
	for i in 2:
		var on := live and _beds[i].stream != null and (_bed_level[i] > 0.0 or _bed_on(i))
		if not live and _beds[i].playing:
			# Held by pause, mute or a zero level: keep the place and fade back in from it.
			_resume[i] = _beds[i].get_playback_position()
			_bed_level[i] = 0.0
		if on and not _beds[i].playing:
			_beds[i].play(_resume[i])
			_resume[i] = 0.0
		elif not on and _beds[i].playing:
			_beds[i].stop()
	if live and _clips.has("tension") and _tension.stream == null:
		_tension.stream = _clips.tension
	_run(_tension, live and _tension.stream != null and (_tension_level > 0.001 or _tension_target > 0.0))
	var siren_key := "sirenSteady" if _reduced else "siren"
	if _clips.has(siren_key) and _siren.stream != _clips[siren_key]:
		_siren.stop()
		_siren.stream = _clips[siren_key]
	_run(_siren, live and _lockdown and _siren.stream != null)
	if not live:
		_chime.stop()
		_tracker.stop()

func _run(voice: Node, on: bool):
	if on and not voice.playing:
		voice.play()
	elif not on and voice.playing:
		voice.stop()

func _order() -> Array:
	var order := ["track", "tension", "siren", "sirenSteady"]
	for name in Soundscape.DISTRICTS:
		order.append("chime:" + name)
	for name in Soundscape.DISTRICTS:
		order.append("bed:" + name)
	return order

# Worker: renders local buffers into unshared resources and hands each over under the mutex.
func _compose():
	var layers := Soundscape.layers()
	var cues := Soundscape.cues()
	for key in _order():
		if _cancel.try_wait():
			return
		var recipe: Dictionary
		if key == "track":
			recipe = cues.track
		elif layers.has(key):
			recipe = layers[key]
		elif key.begins_with("chime:"):
			recipe = Soundscape.chime(key.trim_prefix("chime:"))
		else:
			recipe = Soundscape.bed(key.trim_prefix("bed:"))
		var clip := Synth.render(recipe)
		_mutex.lock()
		_finished.append([key, clip])
		_mutex.unlock()
