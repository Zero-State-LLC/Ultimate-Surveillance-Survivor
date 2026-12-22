extends RefCounted
## U-16 / M09. Deterministic PCM from small data recipes. No samples, files or shared state.
## A recipe is {"seconds", "rate", "loop", "parts"}. Each part adds one voice:
##   at, len (seconds); wave: sine, tri, pulse, saw, noise or fm; f, f2 (Hz, exponential glide);
##   level; attack (s); decay (1/s); release (s); lp, hp (one-pole coefficients 0..1);
##   vib [Hz, semitones]; am [Hz, depth]; ratio, index (fm); seed (noise); repeat [count, gap s].
## In a loop recipe a part with "bed": true spans the whole loop. Its rates snap to whole cycles
## and its noise crossfades over the seam, so the loop point is inaudible.
## Callers may render on a worker thread: everything here is local to the call.
const WAVES := {"sine":0, "tri":1, "pulse":2, "saw":3, "noise":4, "fm":5}
const SEAM := 0.25

static func render(recipe: Dictionary) -> AudioStreamWAV:
	var rate: int = recipe.get("rate", 22050)
	var count: int = maxi(1, roundi(float(recipe.seconds) * rate))
	var loop: bool = recipe.get("loop", false)
	var buffer := PackedFloat32Array()
	buffer.resize(count)
	for part in recipe.parts:
		var repeat: Array = part.get("repeat", [1, 0.0])
		for n in int(repeat[0]):
			_part(buffer, part, rate, loop, float(part.get("at", 0.0)) + n*float(repeat[1]))
	return encode(buffer, rate, loop)

static func encode(buffer: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(buffer.size()*2)
	for i in buffer.size():
		pcm.encode_s16(i*2, roundi(clampf(buffer[i], -0.97, 0.97)*32767))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = pcm
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = buffer.size()
	return clip

static func digest(clip: AudioStreamWAV) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(clip.data)
	return hash.finish().hex_encode()

## Peak absolute sample, 0..32767.
static func peak(clip: AudioStreamWAV) -> int:
	var high := 0
	for i in clip.data.size()/2:
		high = maxi(high, absi(clip.data.decode_s16(i*2)))
	return high

static func _snap(hz: float, seconds: float) -> float:
	return maxf(1.0, roundf(hz*seconds))/seconds if hz > 0.0 else 0.0

static func _part(buffer: PackedFloat32Array, part: Dictionary, rate: int, loop: bool, at: float):
	var size := buffer.size()
	var bed: bool = loop and part.get("bed", false)
	var wave: int = WAVES[part.get("wave", "sine")]
	var seconds := float(size)/rate
	var f: float = part.get("f", 440.0)
	var f2: float = part.get("f2", f)
	var vib: Array = part.get("vib", [0.0, 0.0])
	var am: Array = part.get("am", [0.0, 0.0])
	var vib_rate: float = vib[0]
	var am_rate: float = am[0]
	var ratio: float = part.get("ratio", 1.0)
	if bed:
		# Vibrato raises the mean frequency; snap that mean so the phase closes on the loop.
		var mean := 1.0
		if float(vib[1]) != 0.0:
			mean = 0.0
			for k in 1024:
				mean += pow(2.0, float(vib[1])*sin(TAU*k/1024.0)/12.0)/1024.0
		f = _snap(f*mean, seconds)/mean
		f2 = f
		vib_rate = _snap(vib_rate, seconds)
		am_rate = _snap(am_rate, seconds)
		ratio = _snap(f*ratio, seconds)/f if wave == 5 else ratio
	var start := 0 if bed else roundi(at*rate)
	var seam := roundi(SEAM*rate) if bed and wave == 4 else 0
	var n := size + seam if bed else roundi(float(part.len)*rate)
	var level: float = part.get("level", 0.2)
	var attack: float = maxf(1.0, float(part.get("attack", 0.005))*rate)
	var release: float = maxf(1.0, float(part.get("release", 0.01))*rate)
	var decay: float = float(part.get("decay", 0.0))/rate
	var lp: float = part.get("lp", 1.0)
	var hp: float = part.get("hp", 0.0)
	var index: float = part.get("index", 0.0)
	var depth: float = am[1]
	var glide := pow(f2/f, 1.0/n) if f2 != f else 1.0
	var bend: float = vib[1]
	var seed: int = int(part.get("seed", 1)) % 2147483646 + 1
	var phase := 0.0
	var mod := 0.0
	var hz := f
	var low := 0.0
	var floor := 0.0
	# A bed warms its filters for one seam length, so sample 0 continues sample L-1.
	var warm := roundi(SEAM*rate) if bed else 0
	for i in range(-warm, n):
		var env: float
		if bed:
			env = 1.0
			if seam:
				if i < seam:
					env = sin(PI*0.5*i/seam)
				elif i >= size:
					env = cos(PI*0.5*(i-size)/seam)
		else:
			env = minf(1.0, i/attack)*minf(1.0, (n-i)/release)
			if decay > 0.0:
				env *= exp(-decay*i)
		var step := hz
		if bend != 0.0:
			step *= pow(2.0, bend*sin(TAU*vib_rate*i/rate)/12.0)
		phase += TAU*step/rate
		var x: float
		match wave:
			0:
				x = sin(phase)
			1:
				x = sin(phase) - sin(3*phase)/9.0 + sin(5*phase)/25.0
			2:
				x = 0.8*(sin(phase) + sin(3*phase)/3.0 + sin(5*phase)/5.0)
			3:
				x = 0.6*(sin(phase) + sin(2*phase)/2.0 + sin(3*phase)/3.0 + sin(4*phase)/4.0)
			4:
				seed = (seed*48271) % 2147483647
				x = seed/1073741824.0 - 1.0
			_:
				mod += TAU*step*ratio/rate
				x = sin(phase + index*env*sin(mod))
		if lp < 1.0:
			low += lp*(x - low)
			x = low
		if hp > 0.0:
			floor += hp*(x - floor)
			x -= floor
		if depth > 0.0:
			x *= 1.0 - depth*0.5*(1.0 - cos(TAU*am_rate*i/rate))
		hz *= glide
		if i < 0:
			continue
		var at_index := start + i
		if loop:
			at_index %= size
		elif at_index >= size:
			break
		buffer[at_index] += level*env*x
