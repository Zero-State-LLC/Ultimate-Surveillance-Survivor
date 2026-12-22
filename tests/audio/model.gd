extends SceneTree
## U-16 A03 A05 A14. Audio rules are read-only and synthesis is deterministic, bounded and distinct.
const Soundscape := preload("res://soundscape.gd")
const Synth := preload("res://synth.gd")
const Mix := preload("res://mix.gd")
var failed := false
var _controls: Array[AudioStreamWAV] = []

func _initialize():
	_run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)

func _run():
	var started := Time.get_ticks_msec()
	_districts()
	_intensity()
	_surveillance()
	_cues()
	_layers()
	_renderer_closes_loops()
	_splices_rejected()
	_buses()
	print("Audio model synthesis msec ", Time.get_ticks_msec() - started)
	if not failed:
		print("PASS audio model")
	quit(int(failed))

func _districts():
	check(Soundscape.DISTRICTS == ["Residential Wedge", "Transit Cut", "Civic Plaza", "Service Seam",
		"Grid Junction", "Authority Court", "Phoenix Steps"], "Seven Civic Seam districts in route order")
	check(Soundscape.bed("Unmapped").is_empty() and Soundscape.chime("").is_empty(), "No invented profile for an unknown district")
	var seen := {}
	var chimes := {}
	for name in Soundscape.DISTRICTS:
		var recipe := Soundscape.bed(name)
		var clip := Synth.render(recipe)
		var key := Synth.digest(clip)
		if name in ["Residential Wedge", "Phoenix Steps"]:
			check(key == Synth.digest(Synth.render(Soundscape.bed(name))), "Deterministic bed " + name)
		check(not seen.has(key), "Distinct bed " + name)
		seen[key] = name
		check(clip.loop_mode == AudioStreamWAV.LOOP_FORWARD and clip.loop_end*2 == clip.data.size(), "Looping bed " + name)
		check(clip.get_length() >= 6.0, "Long enough to avoid an obvious loop " + name)
		var high := Synth.peak(clip)
		check(high > 2000 and high < 31000, "Audible bed without clipping %s %d" % [name, high])
		check(_seamless(clip, clip.loop_end), "Seamless loop point " + name)
		_parts_seamless(recipe, name)
		chimes[Synth.digest(Synth.render(Soundscape.chime(name)))] = true
		print("Bed %s %s" % [name, key])
	check(chimes.size() == 7, "Seven distinct district chimes")

func _intensity():
	var calm := {"tick":5, "player":{"id":"124","x":0,"z":0},
		"contact":{"detection":"hidden","exposure":0,"cameras":[{"id":"71","contact":false,"confidence":0,"status":"active"}]},
		"pulse":{"hp":100,"enemies":[]}}
	var frozen := var_to_bytes(calm)
	var ladder := []
	for detection in Soundscape.DETECTION:
		var state := calm.duplicate(true)
		state.contact.detection = detection
		ladder.append(Soundscape.intensity(state))
	check(_rising(ladder), "Intensity rises with Detection State %s" % [ladder])
	check(Soundscape.tier(Soundscape.intensity(calm)) == 0, "Calm street has no percussion tier")
	var seen := calm.duplicate(true)
	seen.contact.cameras[0].contact = true
	check(Soundscape.tier(Soundscape.intensity(seen)) == 1, "Camera contact adds rhythm")
	var crowd := calm.duplicate(true)
	for i in 6:
		crowd.pulse.enemies.append({"id":str(200+i),"kind":"autonomousInformant","hp":3,"x":256*i,"z":256})
	var far := calm.duplicate(true)
	for i in 6:
		far.pulse.enemies.append({"id":str(300+i),"kind":"autonomousInformant","hp":3,"x":256*60,"z":0})
	var dead := crowd.duplicate(true)
	for enemy in dead.pulse.enemies:
		enemy.hp = 0
	check(Soundscape.intensity(crowd) > Soundscape.intensity(calm), "Nearby threats raise intensity")
	check(Soundscape.intensity(far) == Soundscape.intensity(calm), "Distant threats do not")
	check(Soundscape.intensity(dead) == Soundscape.intensity(calm), "Defeated threats do not")
	var hunted := calm.duplicate(true)
	hunted.contact.detection = "hunted"
	check(Soundscape.tier(Soundscape.intensity(hunted)) == 2, "Hunted brings the full arrangement")
	var boss := calm.duplicate(true)
	boss.daemon = {"status":"active","phase":1}
	var late := boss.duplicate(true)
	late.daemon.phase = 3
	check(Soundscape.tier(Soundscape.intensity(boss)) == 2 and Soundscape.intensity(late) > Soundscape.intensity(boss), "Boss phases intensify")
	check(Soundscape.phase_shift(boss) == 0 and Soundscape.phase_shift(late) == 2, "Phase transposition")
	boss.daemon.status = "defeated"
	check(Soundscape.phase_shift(boss) == 0, "A defeated boss returns the score home")
	var hold := calm.duplicate(true)
	hold.extraction = {"active":"phoenixSteps","hold":30}
	check(Soundscape.tier(Soundscape.intensity(hold)) == 2, "Extraction hold is full intensity")
	var hurt := calm.duplicate(true)
	hurt.pulse.hp = 20
	check(Soundscape.intensity(hurt) > Soundscape.intensity(calm), "Low health raises intensity")
	check(Soundscape.intensity({}) == 0 and Soundscape.tension({}).level == 0.0, "Empty snapshot is calm")
	check(var_to_bytes(calm) == frozen, "Rules never mutate the snapshot")
	# Tracking follows the most confident active camera in contact, with a stable tie-break.
	var watch := calm.duplicate(true)
	watch.contact.cameras = [{"id":"74","contact":true,"confidence":500,"status":"active"},
		{"id":"71","contact":true,"confidence":500,"status":"active"},
		{"id":"77","contact":true,"confidence":900,"status":"suppressed"},
		{"id":"80","contact":false,"confidence":990,"status":"active"}]
	check(Soundscape.tracker(watch).get("id") == "71", "Tracker tie-break by stable ID among live contacts")
	check(Soundscape.track_interval(0) == 24 and Soundscape.track_interval(1000) == 6
		and Soundscape.track_interval(700) < Soundscape.track_interval(300), "Tracking quickens with Confidence")
	# Exposure tension rises toward each threshold and latches at Lockdown.
	var levels := []
	var pitch := []
	for exposure in [0, 100, 350, 650, 850]:
		var state := calm.duplicate(true)
		state.contact.exposure = exposure
		levels.append(Soundscape.tension(state).level)
		pitch.append(Soundscape.tension(state).pitch)
	check(levels[0] == 0.0 and _rising(levels.slice(1)), "Tension grows with Exposure %s" % [levels])
	var low := calm.duplicate(true)
	low.contact.exposure = 210
	var near := low.duplicate(true)
	near.contact.exposure = 390
	check(Soundscape.tension(near).pitch > Soundscape.tension(low).pitch, "Pitch rises toward the next threshold")
	var locked := calm.duplicate(true)
	locked.contact.detection = "lockdown"
	locked.contact.exposure = 700
	check(Soundscape.tension(locked).lockdown and Soundscape.tension(locked).level == 1.0, "Lockdown latches the siren layer")
	# Critical facts duck the mix; routine ones never do.
	check(Soundscape.critical({"eventType":"warning"}, "124"), "Warnings duck")
	check(Soundscape.critical({"eventType":"damage","secondaryId":"124"}, "124"), "Player damage ducks")
	check(not Soundscape.critical({"eventType":"damage","secondaryId":"200"}, "124"), "Courier hits do not duck")
	check(not Soundscape.critical({"eventType":"launch"}, "124"), "Launches do not duck")
	# Event cursor arms on the first kernel fact, rejects replayed/older facts, and passes non-kernel facts.
	var cursor := [-1, -1]
	check(Soundscape.fresh({"eventType":"manual"}, cursor) and cursor == [-1, -1], "Ordinal-free facts stay fresh without advancing cursor")
	check(Soundscape.fresh({"tick":10, "ordinal":0}, cursor) and cursor == [10, 0], "First kernel fact arms cursor")
	check(not Soundscape.fresh({"tick":10, "ordinal":0}, cursor) and cursor == [10, 0], "Same tick and ordinal rejected without mutating cursor")
	check(not Soundscape.fresh({"tick":9, "ordinal":5}, cursor) and cursor == [10, 0], "Earlier tick rejected without mutating cursor")
	check(Soundscape.fresh({"tick":10, "ordinal":1}, cursor) and cursor == [10, 1], "Later ordinal in same tick accepted")
	check(not Soundscape.fresh({"tick":10, "ordinal":0}, cursor) and cursor == [10, 1], "Earlier ordinal in same tick rejected without mutating cursor")
	check(Soundscape.fresh({"tick":11, "ordinal":0}, cursor) and cursor == [11, 0], "Later tick resets ordinal check")

func _surveillance():
	var cases := [
		[{"eventType":"cameraContact","payload":{"contact":true}}, "acquire"],
		[{"eventType":"cameraContact","payload":{"contact":false}}, "release"],
		[{"eventType":"alertEmitted","payload":{"threshold":400}}, "lock1"],
		[{"eventType":"alertEmitted","payload":{"threshold":700}}, "lock2"],
		[{"eventType":"alertEmitted","payload":{"threshold":900}}, "lock3"],
		[{"eventType":"alertDelivered","payload":{}}, "relay"],
		[{"eventType":"alertDropped","payload":{}}, "dropped"],
		[{"eventType":"detectionChanged","payload":{"from":"hidden","to":"observed"}}, "escalate_observed"],
		[{"eventType":"detectionChanged","payload":{"from":"observed","to":"tracked"}}, "escalate_tracked"],
		[{"eventType":"detectionChanged","payload":{"from":"tracked","to":"hunted"}}, "escalate_hunted"],
		[{"eventType":"detectionChanged","payload":{"from":"hunted","to":"lockdown"}}, "escalate_lockdown"],
		[{"eventType":"detectionChanged","payload":{"from":"tracked","to":"observed"}}, "recover"],
		[{"eventType":"nodeHit","payload":{"kind":"camera"}}, "nodeHit"],
		[{"eventType":"nodeSuppressed","payload":{"kind":"relay"}}, "suppressed"],
		[{"eventType":"nodeRestored","payload":{"kind":"camera"}}, "restored"],
		[{"eventType":"nodeDestroyed","payload":{"kind":"camera"}}, "destroyed"],
		[{"eventType":"tamperSpike","payload":{"amount":150}}, "tamper"],
		[{"eventType":"networkBlackout","payload":{}}, "blackout"],
		[{"eventType":"transitPriority","payload":{"stripId":"T1","until":190}}, "priority"],
		[{"eventType":"studyEnded","payload":{"result":"death"}}, "runLost"],
		[{"eventType":"studyEnded","payload":{"result":"lockdown"}}, "runLockdown"],
	]
	var table := Soundscape.cues()
	for row in cases:
		var key := Soundscape.cue_key(row[0])
		check(key == row[1] and table.has(key), "Cue for %s is %s, got %s" % [row[0].eventType, row[1], key])
	for kind in Soundscape.ENEMIES:
		check(Soundscape.cue_key({"eventType":"warning","payload":{"kind":kind}}) == "warn_" + kind, "Warning signature " + kind)
		check(Soundscape.cue_key({"eventType":"arrivalWarning","payload":{"kind":kind}}) == "sig_" + kind, "Arrival signature " + kind)
	check(Soundscape.cue_key({"eventType":"warning","payload":{"shape":"line"}}) == "", "Unknown source keeps the generic warning")
	check(Soundscape.cue_key({"eventType":"studyEnded","payload":{"result":"extracted"}}) == "", "Extraction keeps its finish cue")

func _cues():
	var table := Soundscape.cues()
	var seen := {}
	for key in table:
		var clip := Synth.render(table[key])
		var digest := Synth.digest(clip)
		var high := Synth.peak(clip)
		check(high > 1500 and high < 31700, "Audible cue without clipping %s %d" % [key, high])
		check(clip.get_length() <= 1.7, "Short cue " + key)
		check(not seen.has(digest), "Distinct cue %s (same as %s)" % [key, seen.get(digest, "")])
		seen[digest] = key
	var signature := {}
	for kind in Soundscape.ENEMIES:
		signature[Synth.digest(Synth.render(table["sig_" + kind]))] = kind
	check(signature.size() == Soundscape.ENEMIES.size(), "Nine distinct enemy signatures")
	var again := Synth.render(table["warn_cableCarCorrelator"])
	check(Synth.digest(again) == Synth.digest(Synth.render(Soundscape.cues()["warn_cableCarCorrelator"])), "Cue synthesis is deterministic")
	print("Cue count ", table.size())

func _layers():
	var layers := Soundscape.layers()
	for key in ["tension", "siren", "sirenSteady"]:
		var clip := Synth.render(layers[key])
		check(clip.loop_mode == AudioStreamWAV.LOOP_FORWARD and Synth.peak(clip) > 2000 and Synth.peak(clip) < 31000, "Layer " + key)
		check(_seamless(clip, clip.loop_end), "Seamless layer " + key)
		_parts_seamless(layers[key], key)

func _buses():
	Mix.ensure()
	var count := AudioServer.bus_count
	Mix.ensure()
	check(AudioServer.bus_count == count, "Bus creation is idempotent")
	var layout := Mix.layout()
	check(layout.size() == 4 and Mix.BUSES.all(func(b): return layout.has(b) and layout[b].send == &"Master" and layout[b].db == 0.0), "Four buses send to Master at unity %s" % [layout])
	Mix.duck(Mix.AMBIENCE, 1.0)
	Mix.duck(Mix.EFFECTS, 0.5)
	Mix.duck(Mix.ALERTS, 1.0)
	Mix.duck(Mix.MUSIC, 1.0)
	layout = Mix.layout()
	check(layout[Mix.AMBIENCE].db == -10.0 and is_equal_approx(layout[Mix.EFFECTS].db, -3.0), "Ducking lowers ambience and routine effects")
	check(layout[Mix.ALERTS].db == 0.0 and layout[Mix.MUSIC].db == 0.0, "Alerts and music are never bus-ducked")
	check(Mix.depth(Mix.HOLD) == 1.0 and Mix.depth(0.0) == 0.0, "Duck hold then release")
	Mix.duck(Mix.AMBIENCE, 0.0)
	Mix.duck(Mix.EFFECTS, 0.0)
	check(Mix.layout().values().all(func(b): return b.db == 0.0), "Release restores unity")

func _rising(values: Array) -> bool:
	for i in range(1, values.size()):
		if values[i] <= values[i-1]:
			return false
	return true

func _sample(clip: AudioStreamWAV, i: int) -> int:
	return clip.data.decode_s16(2*i)

# Clicks come from continuous tones, drones and low-passed noise, so every whole-loop part is also
# checked on its own. A tremolo on noise is checked through a sine carrier, which shows its envelope.
func _parts_seamless(recipe: Dictionary, name: String):
	for i in recipe.parts.size():
		var part: Dictionary = recipe.parts[i]
		if not part.get("bed", false):
			continue
		var clip := _solo(recipe, part)
		check(_seamless(clip, clip.loop_end), "Seamless part %d of %s" % [i, name])
		_controls.append(clip)
		if part.get("wave", "sine") == "noise" and part.has("am"):
			var carrier := _solo(recipe, {"bed":true, "f":47.3, "level":part.level, "am":part.am})
			check(_seamless(carrier, carrier.loop_end), "Seamless tremolo of part %d of %s" % [i, name])
			_controls.append(carrier)

# The renderer's own guarantee. Every shipped rate already fits its loop, so rates that do not fit
# show whether frequency, vibrato, tremolo, FM ratio, noise crossfade and filter warm-up close it.
func _renderer_closes_loops():
	var recipe := {"seconds":3.0, "rate":16000, "loop":true, "parts":[]}
	for part in [{"bed":true, "f":101.37, "level":0.2}, {"bed":true, "f":233.3, "level":0.2, "vib":[0.77, 1.5]},
			{"bed":true, "f":61.1, "level":0.2, "am":[0.61, 0.7]},
			{"bed":true, "wave":"fm", "f":87.7, "ratio":1.37, "index":2.0, "level":0.2},
			{"bed":true, "wave":"saw", "f":73.9, "lp":0.03, "level":0.3},
			{"bed":true, "wave":"noise", "lp":0.02, "level":0.4, "am":[0.43, 0.6], "seed":7}]:
		var clip := _solo(recipe, part)
		check(_seamless(clip, clip.loop_end), "Renderer closes the loop for %s" % [part])
		_controls.append(clip)

func _solo(recipe: Dictionary, part: Dictionary) -> AudioStreamWAV:
	var solo := recipe.duplicate()
	solo.parts = [part]
	return Synth.render(solo)

# The check must catch broken loops. Cutting a part's loop short at an arbitrary sample makes a
# splice. Where a part's content sits well below Nyquist, so a splice would click, nearly all such
# splices must fail. One that lands inside the local step range passes and is inaudible by the
# same measure. Broadband noise is skipped: a splice there is just another noise sample.
func _splices_rejected():
	var tried := 0
	var caught := 0
	for clip in _controls:
		if _scales(clip, clip.loop_end)[0]*8 >= Synth.peak(clip):
			continue
		for cut in [3001, 17777, 77777]:
			tried += 1
			if not _seamless(clip, cut % clip.loop_end):
				caught += 1
	print("Seam check caught %d of %d splices" % [caught, tried])
	check(tried >= 60 and caught >= 0.9*tried, "Seam check catches splices: %d of %d" % [caught, tried])

# A loop of n samples is seamless when its wrap is a step like the ones around it: the first and
# second differences across the wrap stay within 1.5 times their local 99th percentiles. Comparing
# with the largest step anywhere in the loop let a splice hide behind one transient.
func _seamless(clip: AudioStreamWAV, n: int) -> bool:
	var scale := _scales(clip, n)
	var into := _wrapped(clip, n, 0)
	var after := _wrapped(clip, n, 1)
	return into[0] <= 1.5*scale[0] and maxi(into[1], after[1]) <= 1.5*scale[1]

# 99th percentiles of the first and second differences within 256 samples of the wrap of an
# n-sample loop, the wrap itself excluded.
func _scales(clip: AudioStreamWAV, n: int) -> Array:
	var first := []
	var second := []
	for k in range(-256, 256):
		if k == 0 or k == 1:
			continue
		var d := _wrapped(clip, n, k)
		first.append(d[0])
		second.append(d[1])
	first.sort()
	second.sort()
	return [maxi(1, first[int(0.99*(first.size()-1))]), maxi(1, second[int(0.99*(second.size()-1))])]

# First and second difference arriving at sample k of an n-sample loop.
func _wrapped(clip: AudioStreamWAV, n: int, k: int) -> Array:
	var a := _sample(clip, posmod(k-2, n))
	var b := _sample(clip, posmod(k-1, n))
	var x := _sample(clip, posmod(k, n))
	return [absi(x-b), absi(x-2*b+a)]
