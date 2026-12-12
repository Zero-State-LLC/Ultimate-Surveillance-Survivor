extends Node
## Original PCM cues synthesized once, offline and deterministically.
const RATE := 24000
var clips := {}
var players: Array[AudioStreamPlayer] = []
var muted := false
var cursor := 0

func _ready():
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	clips["dash"] = _sample(0.25, [290.0], 175.0, 0.32)
	clips["step"] = _sample(0.067, [133.0], -75.0, 0.33)
	clips["tag"] = _sample(0.57, [587.33, 880.0, 1174.66], 0, 0)
	clips["finish"] = _sample(1.22, [392.0, 587.33, 783.99, 987.77, 1174.66], 0, 0)

func _sample(seconds: float, notes: Array, sweep: float, air: float) -> AudioStreamWAV:
	var buffer := PackedByteArray()
	var count := roundi(seconds * RATE)
	buffer.resize(count*2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 27
	var wind := 0.0
	for i in count:
		var time := float(i) / RATE
		var sample := 0.0
		for j in notes.size():
			var t := time - j*seconds*0.119
			if t <= 0.0:
				continue
			var envelope := minf(1,t*310.0) * exp(-5.7*t/seconds)
			var phase: float = TAU*t*(notes[j]+sweep*t/seconds)
			wind = lerpf(wind,noise.randf_range(-1,1),0.21)
			sample += envelope * (sin(phase)*0.26 + 0.062*sin(2.01*phase) + air*wind)
		buffer.encode_s16(i*2,roundi(clampf(sample,-0.95,0.95)*30000*minf(1.0,(count-i)/80.0)))
	var clip := AudioStreamWAV.new()
	clip.data = buffer
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	return clip

func cue(name_key: String, db := -7.0):
	if muted:
		return
	var voice := players[cursor]
	cursor = (cursor+1) % players.size()
	voice.stream = clips[name_key]
	voice.volume_db = db
	voice.play()

func toggle():
	muted = not muted
	if muted:
		for voice in players:
			voice.stop()
