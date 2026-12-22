extends Node
## #25 U-16 / M09. "Last Transfer", original eight-bar D minor loop.
## 112.5 bpm. No samples, external assets, gameplay clocks or random state.
## Layers follow soundscape.gd intensity: bed always, rhythm from tier 1, Court ostinato at tier 2.
## A boss phase change breaks the rhythm for half a second while the score bends up a semitone per
## phase; the break changes only levels and pitch, never restarting a stem. A rewound tick (retry)
## restarts every stem from bar one, unducked. Music bus, own ducking, each fact heard once.
const Soundscape := preload("res://soundscape.gd")
const Mix := preload("res://mix.gd")
const BREAK := 0.5
const RATE := 12000
const STEP := 1600 # one sixteenth
const HARMONY := [
	[38,53,57,60,64], [34,53,57,62,65], [31,50,58,62,69], [33,52,55,62,64],
	[38,53,57,60,65], [29,52,57,60,64], [40,50,55,58,62], [33,52,55,61,64],
]
const LENGTH := 8*16*STEP

var _render := Thread.new()
var _cancel := Semaphore.new()
var _voices: Array[AudioStreamPlayer] = []
var _enabled := false
var _gain := 0.0
var _duck := 0.0
var _pressure := 0
var _intensity := 0
var _shift := 0
var _break := 0.0
var _last_tick := -1
var _last_event := [-1,-1]
var _levels := [1.0,0.0,0.0]

func _ready():
	Mix.ensure()
	for i in 3:
		var voice := AudioStreamPlayer.new()
		voice.bus = Mix.MUSIC
		add_child(voice)
		_voices.append(voice)
	_render.start(_compose,Thread.PRIORITY_LOW)

func set_level(db: float):
	_gain = clampf(db,-80,0)
	_play()

func present(state: Dictionary, events: Array, muted: bool, paused: bool):
	var tick: int = state.get("tick",0)
	if tick < _last_tick:
		_rewind()
	_last_tick = tick
	_intensity = Soundscape.intensity(state)
	_pressure = Soundscape.tier(_intensity)
	var shift := Soundscape.phase_shift(state)
	if shift != _shift:
		_shift = shift
		_break = BREAK
		_levels[1] = 0.0
		_levels[2] = 0.0
	_enabled = not muted and not paused
	var player_id = state.get("player",{}).get("id")
	for event in events:
		if Soundscape.fresh(event,_last_event) and Soundscape.critical(event,player_id):
			_duck = Mix.HOLD
	if not _enabled:
		_duck = 0.0
	_play()

func _process(delta: float):
	if _render.is_started() and not _render.is_alive():
		var tracks: Array = _render.wait_to_finish()
		for i in tracks.size():
			_voices[i].stream = tracks[i]
		_play()
	_duck = maxf(0,_duck-delta)
	_break = maxf(0,_break-delta)
	var pitch := pow(2.0,_shift/12.0)
	for voice in _voices:
		if not is_equal_approx(voice.pitch_scale,pitch):
			voice.pitch_scale = move_toward(voice.pitch_scale,pitch,delta*0.3)
	for i in _voices.size():
		_levels[i] = move_toward(_levels[i],_target(i),delta*4)
	_mix()

# Layer level for the current intensity. The rhythm swells within its tier.
func _target(i: int) -> float:
	if i == 0:
		return 1.0
	if _break > 0 or i > _pressure:
		return 0.0
	if i == 1:
		return 1.0 if _pressure >= 2 else 0.55+0.45*clampf((_intensity-20)/40.0,0,1)
	return 0.7+0.3*clampf((_intensity-60)/40.0,0,1)

# Retry: start clean from bar one at the calm level.
func _rewind():
	_levels = [1.0,0.0,0.0]
	_break = 0.0
	_duck = 0.0
	_last_event = [-1,-1]
	_shift = 0
	for voice in _voices:
		voice.pitch_scale = 1.0
		if voice.playing:
			voice.play(0.0)

func _mix():
	for i in _voices.size():
		var db := _gain-12-12*Mix.depth(_duck)+linear_to_db(maxf(0.00001,_levels[i]))
		if not is_equal_approx(db,_voices[i].volume_db):
			_voices[i].volume_db = db

func _play():
	_mix()
	for voice in _voices:
		if not _enabled or _gain <= -80:
			if voice.playing:
				voice.stop()
		elif voice.stream and not voice.playing:
			voice.play()

func shutdown():
	_enabled = false
	set_process(false)
	if _render.is_started():
		_cancel.post()
		_render.wait_to_finish()
	for voice in _voices:
		voice.stop()
		voice.stream = null

func _exit_tree():
	shutdown()

# The worker builds only local buffers and unshared audio resources.
func _compose() -> Array:
	var bed := PackedFloat32Array()
	var beat := PackedFloat32Array()
	var drive := PackedFloat32Array()
	for track in [bed,beat,drive]:
		track.resize(LENGTH)
	for bar in HARMONY.size():
		if _cancel.try_wait():
			return []
		var chord: Array = HARMONY[bar]
		var start := bar*16
		_note(bed,start,chord[0],9,0.29)
		_note(bed,start+10,chord[0]+12,4,0.17)
		for i in range(1,4):
			_note(bed,start+i*0.12,chord[i],16,0.067,true)
		var answer := bar%2 == 1
		var line := [3,4,2,1] if answer else [1,3,2,4]
		for i in 4:
			var at: float = start+[2,5,9,14][i]
			var pitch: int = chord[line[i]]+12
			_note(bed,at,pitch,4,0.095)
			_note(bed,at+3,pitch,3,0.034)
		# Broken kick, rim on the backbeat, a late hat every second pair.
		for step in ([0,6,10,15] if answer else [0,7,10]):
			_drum(beat,start+step,0,0.34 if step==0 else 0.24)
		for step in [4,12]:
			_drum(beat,start+step,1,0.16)
		for i in 8:
			_drum(beat,start+2*i+0.12*(i%2),2,0.046 if i%2 else 0.023)
		# Court ostinato follows the chord changes in groups of 3+3+2.
		var part := [0,1,0,2,1,3] if answer else [0,2,1,0,3,2]
		for i in 6:
			var tick: int = start+[0,3,6,8,11,14][i]
			var note: int = chord[part[i]]
			_note(drive,tick,note+12 if part[i]==0 else note,2.6,0.22)
			_note(drive,tick+0.08,note+12,1.4,0.062)
	var tracks := []
	for samples in [bed,beat,drive]:
		if _cancel.try_wait():
			return []
		tracks.append(_encode(samples))
	return tracks

func _drum(track: PackedFloat32Array, at: float, kind: int, level: float):
	var start := roundi(at*STEP)
	var length: int = [2900,1700,720][kind]
	var seed := 173
	var previous := 0.0
	for i in length:
		var t := float(i)/RATE
		var sample: float
		if kind==0:
			sample = sin(TAU*(51*t+2.4*(1-exp(-56*t))))
		else:
			seed = (seed*48271)%2147483647
			var noise := seed/1073741824.0-1
			sample = 0.5*(noise-previous) if kind==2 else 0.46*noise+0.54*sin(TAU*186*t)
			previous = noise
		var fade := 1.0-float(i)/length
		track[(start+i)%LENGTH] += level*minf(i/14.0,1)*fade*fade*sample

func _note(track: PackedFloat32Array, at: float, midi: int, steps: float, level: float, pad := false):
	var offset := roundi(at*STEP)
	var n := roundi(steps*STEP)
	var omega := TAU*440*pow(2.0,(midi-69)/12.0)/RATE
	for i in n:
		var u := float(i)/n
		var phase := omega*i
		var sample: float
		if pad:
			sample = sin(PI*u)*(0.6*sin(phase)+0.4*sin(phase*1.004))
		else:
			var fall := (1-u)*(1-u)
			sample = minf(i/64.0,1)*fall*(sin(phase)+0.32*fall*sin(phase*2.003))
		track[(offset+i)%LENGTH] += level*sample

func _encode(track: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(LENGTH*2)
	for i in LENGTH:
		pcm.encode_s16(i*2,roundi(clampf(track[i],-1,1)*32767))
	var loop := AudioStreamWAV.new()
	loop.format = AudioStreamWAV.FORMAT_16_BITS
	loop.mix_rate = RATE
	loop.data = pcm
	loop.loop_end = LENGTH
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return loop
