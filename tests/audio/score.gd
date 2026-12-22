extends SceneTree
## U-16 A05 A09 A14. Score intensity follows threat, boss phases transpose with a rhythm break,
## a retry restarts from bar one, stems use the music bus, and the snapshot stays unchanged.
## A batch of events is heard once, however many frames present it.
## The silent SDK and Tatami builds omit this module; scripts/sdk/test.py skips this task there.
const Score := preload("res://score.gd")
const Mix := preload("res://mix.gd")
var failed := false
var music := []
var score

func _initialize():
	_run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)

# Every call checks that presentation leaves the snapshot and events exactly as given.
func show(state: Dictionary, events: Array, muted := false, paused := false):
	var given := var_to_bytes([state, events])
	score.present(state, events, muted, paused)
	check(var_to_bytes([state, events]) == given, "Score changed its input at tick %d" % state.tick)

func audible() -> int:
	return music.filter(func(v): return v.playing and v.volume_db > -60).size()

func _run():
	score = Score.new()
	root.add_child(score)
	var deadline := Time.get_ticks_msec()+8000
	music = score.find_children("*","AudioStreamPlayer",false,false)
	while not music.all(func(v): return v.stream) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not music.all(func(v): return v.stream):
		push_error("Score preparation timed out")
		score.shutdown()
		quit(1)
		return
	check(music.size() == 3 and music.all(func(v): return v.bus == Mix.MUSIC),"Three stems on the music bus")
	var state := {"tick":1,"player":{"id":"124","x":0,"z":0},
		"contact":{"detection":"hidden","exposure":0,"cameras":[]},"pulse":{"hp":100,"enemies":[]}}
	show(state,[])
	await create_timer(0.4).timeout
	check(audible() == 1,"Calm street is bed only")
	# Nearby threats bring in the rhythm without any camera.
	for i in 6:
		state.pulse.enemies.append({"id":str(200+i),"kind":"autonomousInformant","hp":3,"x":256*(i+1),"z":0})
	state.tick += 1
	show(state,[])
	await create_timer(0.4).timeout
	check(audible() == 2,"Six nearby threats add rhythm")
	var crowd_db: float = music[1].volume_db
	state.pulse.enemies.clear()
	state.contact.detection = "observed"
	state.tick += 1
	show(state,[])
	await create_timer(0.4).timeout
	check(audible() == 2 and music[1].volume_db < crowd_db - 1,"Rhythm swells with intensity inside its tier")
	state.contact.detection = "hunted"
	state.tick += 1
	show(state,[])
	await create_timer(0.4).timeout
	check(audible() == 3,"Hunted brings the full arrangement")
	# Boss phases: a half-second break, then a semitone per phase.
	state.contact.detection = "hidden"
	state.daemon = {"status":"active","phase":1}
	state.tick += 1
	show(state,[])
	await create_timer(0.4).timeout
	check(audible() == 3 and is_equal_approx(music[0].pitch_scale,1.0),"Phase 1 at home key")
	var playbacks := music.map(func(v): return v.get_stream_playback())
	state.daemon.phase = 2
	state.tick += 1
	show(state,[{"eventType":"daemonPhase","primaryId":"500","payload":{"fact":{"phase":2}}}])
	await process_frame
	check(audible() == 1,"Phase change breaks the rhythm at once")
	await create_timer(1.0).timeout
	check(audible() == 3 and is_equal_approx(music[0].pitch_scale,pow(2.0,1/12.0)),"Phase 2 a semitone up, layers back")
	check(range(3).all(func(i): return music[i].playing and music[i].get_stream_playback() == playbacks[i]),
		"The break changes only levels and pitch; no stem restarts")
	check(music.all(func(v): return is_equal_approx(v.pitch_scale,music[0].pitch_scale)),"Stems share one pitch")
	state.daemon.phase = 3
	state.tick += 1
	show(state,[])
	await create_timer(1.0).timeout
	check(is_equal_approx(music[0].pitch_scale,pow(2.0,2/12.0)),"Phase 3 two semitones up")
	state.daemon.status = "defeated"
	state.tick += 1
	show(state,[])
	await create_timer(1.2).timeout
	check(is_equal_approx(music[0].pitch_scale,1.0) and audible() == 1,"Defeat returns home and calm")
	# A new critical fact ducks the score.
	var normal: float = music[0].volume_db
	show(state,[{"eventType":"alertEmitted","primaryId":"71","payload":{"threshold":400}}])
	check(music[0].volume_db <= normal-9,"An alert sent ducks the music")
	await create_timer(0.9).timeout
	check(is_equal_approx(music[0].volume_db,normal),"Duck releases")
	# The same batch, presented every frame until the next move, ducks only once.
	state.tick += 1
	var batch := [{"tick":state.tick,"ordinal":0,"eventType":"damage","primaryId":"200","secondaryId":"124","payload":{"amount":5}}]
	var until := Time.get_ticks_msec()+1200
	while Time.get_ticks_msec() < until:
		show(state,batch)
		await process_frame
	check(is_equal_approx(music[0].volume_db,normal),"A batch already heard does not re-arm the duck")
	# Retry straight after a hit starts unducked.
	state.tick += 1
	show(state,[{"eventType":"damage","primaryId":"200","secondaryId":"124","payload":{"amount":5}}])
	check(music[0].volume_db <= normal-9,"Player damage ducks the music")
	show({"tick":0,"player":{"id":"124","x":0,"z":0},
		"contact":{"detection":"hidden","exposure":0,"cameras":[]},"pulse":{"hp":100,"enemies":[]}},[])
	check(is_equal_approx(music[0].volume_db,normal),"Retry within the hold starts unducked")
	state.tick = 1
	# Retry: the tick rewinds, every stem restarts together at the calm level.
	state.contact.detection = "hunted"
	state.tick += 1
	show(state,[])
	await create_timer(1.3).timeout
	var retry := {"tick":0,"player":{"id":"124","x":0,"z":0},
		"contact":{"detection":"hidden","exposure":0,"cameras":[]},"pulse":{"hp":100,"enemies":[]}}
	show(retry,[])
	await process_frame
	check(music[0].get_playback_position() < 0.3 and audible() == 1,"Retry restarts from bar one, calm")
	score.shutdown()
	check(music.all(func(v): return not v.playing and not v.stream),"Shutdown releases stems")
	await create_timer(0.2).timeout
	score.free()
	if not failed:
		print("PASS audio score")
	quit(int(failed))
