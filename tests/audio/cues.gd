extends SceneTree
## U-16 A02 A03 A05 A14. Every surveillance fact, enemy telegraph and terminal result maps to a
## designed cue with a caption, on the right bus; critical facts duck routine effects and always
## sound on the alerts bus, so no cue ducks itself; mute and a zero level keep captions and play
## nothing; nothing changes the snapshot or events.
const Spatial := preload("res://spatial.gd")
const Soundscape := preload("res://soundscape.gd")
const Mix := preload("res://mix.gd")
var failed := false
var audio
var state := {}
var before := {}

func _initialize():
	_run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)

func voice_for(key: String):
	for v in audio.find_children("*","AudioStreamPlayer3D",false,false):
		if v.playing and v.stream == audio.clips.get(key):
			return v
	return null

func fire(events: Array) -> String:
	state.tick += 1
	for event in events:
		event.tick = state.tick
		event.ordinal = events.find(event)
	var original := var_to_bytes([before,state,events])
	audio.present(before,state,events)
	check(original == var_to_bytes([before,state,events]),"Presentation changed its input")
	return audio.caption()

func _run():
	audio = Spatial.new()
	root.add_child(audio)
	var started := Time.get_ticks_msec()
	while not audio.prepared() and Time.get_ticks_msec()-started < 20000:
		await process_frame
	print("Cue synthesis msec ",Time.get_ticks_msec()-started)
	if not audio.prepared():
		push_error("Cue synthesis timed out")
		audio.shutdown()
		quit(1)
		return
	var enemies := []
	for i in Soundscape.ENEMIES.size():
		enemies.append({"id":str(200+i),"kind":Soundscape.ENEMIES[i],"x":-2048,"y":0,"z":0,"hp":5})
	state = {"tick":100,"terminal":"","player":{"id":"124","x":0,"y":0,"z":0},
		"pulse":{"enemies":enemies},
		"contact":{"cameras":[{"id":"71","x":2048,"y":0,"z":0,"contact":true,"confidence":420,"status":"active"}]},
		"nodes":{"nodes":[{"id":"73","x":2048,"y":0,"z":0}]}}
	before = state.duplicate(true)
	check(audio.players.all(func(v): return v.bus == Mix.EFFECTS),"Movement on the effects bus")
	# Surveillance facts: designed cue, caption and bus.
	var rows := [
		[{"eventType":"cameraContact","primaryId":"71","payload":{"contact":true}},"acquire","CONTACT RIGHT",Mix.ALERTS],
		[{"eventType":"alertEmitted","primaryId":"71","secondaryId":"73","payload":{"threshold":400}},"lock1","ALERT SENT 1/3 RIGHT",Mix.ALERTS],
		[{"eventType":"alertEmitted","primaryId":"71","secondaryId":"73","payload":{"threshold":700}},"lock2","ALERT SENT 2/3 RIGHT",Mix.ALERTS],
		[{"eventType":"alertEmitted","primaryId":"71","secondaryId":"73","payload":{"threshold":900}},"lock3","ALERT SENT 3/3 RIGHT",Mix.ALERTS],
		[{"eventType":"cameraContact","primaryId":"71","payload":{"contact":false}},"release","LOST RIGHT",Mix.ALERTS],
		[{"eventType":"alertDelivered","primaryId":"71","secondaryId":"73","payload":{}},"relay","ALERT RIGHT",Mix.ALERTS],
		[{"eventType":"alertDropped","primaryId":"73","secondaryId":"76","payload":{}},"dropped","ALERT LOST RIGHT",Mix.EFFECTS],
		[{"eventType":"detectionChanged","payload":{"from":"hidden","to":"observed"}},"escalate_observed","OBSERVED",Mix.ALERTS],
		[{"eventType":"detectionChanged","payload":{"from":"observed","to":"tracked"}},"escalate_tracked","TRACKED",Mix.ALERTS],
		[{"eventType":"detectionChanged","payload":{"from":"tracked","to":"hunted"}},"escalate_hunted","HUNTED",Mix.ALERTS],
		[{"eventType":"detectionChanged","payload":{"from":"hunted","to":"tracked"}},"recover","TRACKED",Mix.ALERTS],
		[{"eventType":"detectionChanged","payload":{"from":"hunted","to":"lockdown"}},"escalate_lockdown","LOCKDOWN",Mix.ALERTS],
		[{"eventType":"nodeSuppressed","primaryId":"73","payload":{"kind":"relay"}},"suppressed","SUPPRESSED RIGHT",Mix.EFFECTS],
		[{"eventType":"nodeRestored","primaryId":"73","payload":{"kind":"relay"}},"restored","RESTORED RIGHT",Mix.EFFECTS],
		[{"eventType":"tamperSpike","primaryId":"71","payload":{"amount":150}},"tamper","TAMPER RIGHT",Mix.EFFECTS],
		[{"eventType":"nodeDestroyed","primaryId":"71","payload":{"kind":"camera"}},"destroyed","DESTROYED RIGHT",Mix.EFFECTS],
		[{"eventType":"networkBlackout","primaryId":"71","payload":{}},"blackout","BLACKOUT",Mix.ALERTS],
		[{"eventType":"transitPriority","primaryId":"205","secondaryId":"71","payload":{"stripId":"T1","until":190}},"priority","PRIORITY RIGHT",Mix.EFFECTS],
	]
	var streams := {}
	for row in rows:
		audio.reset()
		var caption := fire([row[0]])
		await physics_frame
		var voice = voice_for(row[1])
		check(voice != null,"Designed cue %s for %s" % [row[1],row[0].eventType])
		check(caption.begins_with(row[2]),"Caption %s for %s, got %s" % [row[2],row[1],caption])
		if voice:
			check(voice.bus == row[3],"Bus %s for %s, got %s" % [row[3],row[1],voice.bus])
			if Soundscape.critical(row[0],"124"):
				check(voice.bus != Mix.EFFECTS,"Critical cue %s is not on the bus it ducks" % row[1])
			streams[voice.stream] = true
	check(streams.size() == rows.size(),"Each surveillance fact sounds different")
	audio.reset()
	await physics_frame
	var node := fire([{"eventType":"nodeHit","primaryId":"73","payload":{"kind":"relay","integrity":2}}])
	await physics_frame
	check(voice_for("nodeHit") != null and node == "","Node hit is feedback without a caption")
	# Enemy identity: each attack telegraph and arrival is distinct by ear, captions unchanged.
	var telegraphs := {}
	for enemy in enemies:
		audio.reset()
		state.pulse.forecasts = [{"id":"f"+enemy.id}]
		var caption := fire([{"eventType":"warning","primaryId":enemy.id,"secondaryId":"124",
			"payload":{"id":"f"+enemy.id,"kind":enemy.kind,"shape":"line","x":0,"z":0}}])
		await physics_frame
		var voice = voice_for("warn_"+enemy.kind)
		check(voice != null and voice.bus == Mix.ALERTS,"Warning signature for "+enemy.kind)
		check(caption == "LINE LEFT","Warning caption unchanged for %s: %s" % [enemy.kind,caption])
		if voice:
			telegraphs[voice.stream] = true
		audio.reset()
		var arrival := fire([{"eventType":"arrivalWarning","primaryId":"900","payload":{"kind":enemy.kind,"x":-2048,"z":0}}])
		await physics_frame
		check(voice_for("sig_"+enemy.kind) != null and arrival == "ARRIVAL LEFT","Arrival signature for "+enemy.kind)
	state.pulse.erase("forecasts")
	check(telegraphs.size() == Soundscape.ENEMIES.size(),"Nine distinct telegraphs")
	# A defeat burst shares one quiet voice; a boss defeat always sounds.
	audio.reset()
	var burst := []
	for enemy in enemies.slice(0,6):
		burst.append({"eventType":"defeated","primaryId":"124","secondaryId":enemy.id,"payload":{}})
	fire(burst)
	await physics_frame
	var defeats: int = audio.find_children("*","AudioStreamPlayer3D",false,false).filter(func(v): return v.playing and v.stream == audio.clips.defeat).size()
	check(defeats == 1,"Defeat burst rate-limited, got %d" % defeats)
	fire([{"eventType":"defeated","primaryId":"124","secondaryId":"207","payload":{}}])
	await physics_frame
	defeats = audio.find_children("*","AudioStreamPlayer3D",false,false).filter(func(v): return v.playing and v.stream == audio.clips.defeat).size()
	check(defeats == 2,"Boss defeat sounds inside the burst window")
	# Ducking: critical facts lower routine effects, never alerts; release after the hold.
	audio.reset()
	await physics_frame
	check(Mix.layout()[Mix.EFFECTS].db == 0.0,"Reset leaves effects at unity")
	fire([{"eventType":"damage","primaryId":"200","secondaryId":"124","payload":{"amount":9}}])
	await process_frame
	check(Mix.layout()[Mix.EFFECTS].db <= -5.0 and Mix.layout()[Mix.ALERTS].db == 0.0,"Player damage ducks effects only")
	await create_timer(1.0).timeout
	check(Mix.layout()[Mix.EFFECTS].db == 0.0,"Effects duck releases")
	fire([{"eventType":"launch","primaryId":"124","secondaryId":"200","payload":{}}])
	await process_frame
	check(Mix.layout()[Mix.EFFECTS].db == 0.0,"A launch never ducks")
	# Terminal results get their own cadence and caption.
	for row in [["death","runLost","COURIER DOWN"],["lockdown","runLockdown","LOCKDOWN"],["extracted","finish","EXTRACTED"]]:
		audio.reset()
		var caption := fire([{"eventType":"studyEnded","payload":{"result":row[0]}}])
		await physics_frame
		check(voice_for(row[1]) != null and caption == row[2],"Terminal %s: %s" % [row[0],caption])
	# Mute: captions survive, nothing plays, nothing ducks.
	audio.reset()
	audio.toggle()
	var muted_caption := fire([{"eventType":"alertEmitted","primaryId":"71","payload":{"threshold":700}},
		{"eventType":"detectionChanged","payload":{"from":"hunted","to":"lockdown"}}])
	await physics_frame
	check(audio.find_children("*","AudioStreamPlayer3D",false,false).all(func(v): return not v.playing),"Mute silences designed cues")
	check("ALERT SENT 2/3 RIGHT" in muted_caption and "LOCKDOWN" in muted_caption and muted_caption.length() <= 42,"Muted captions fit: "+muted_caption)
	check(Mix.layout()[Mix.EFFECTS].db == 0.0,"Muted facts do not duck")
	audio.toggle()
	# Zero Master: captions stay, no designed cue or movement sound starts.
	audio.reset()
	audio.set_gains(0.0,1.0,1.0)
	var silent_caption := fire([{"eventType":"cameraContact","primaryId":"71","payload":{"contact":true}}])
	audio.cue("step")
	await physics_frame
	check(silent_caption == "CONTACT RIGHT","Zero Master keeps captions: "+silent_caption)
	check((audio.find_children("*","AudioStreamPlayer3D",false,false) + audio.players).all(func(v): return not v.playing),"Zero Master plays nothing")
	audio.set_gains(1.0,1.0,1.0)
	audio.shutdown()
	check(audio.find_children("*","AudioStreamPlayer3D",false,false).all(func(v): return v.stream == null),"Shutdown releases streams")
	await create_timer(0.3).timeout
	audio.free()
	if not failed:
		print("PASS audio cues")
	quit(int(failed))
