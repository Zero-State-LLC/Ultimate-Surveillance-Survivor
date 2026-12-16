extends SceneTree
## #25 U-16 / M09, A02 A03 A05 A14. Observe actual playback nodes and PCM.
const Score := preload("res://score.gd")
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		failed = true

func run():
	var score := Score.new()
	root.add_child(score)
	var state := {"contact":{"detection":"hidden","cameras":[{"contact":false}]}}
	score.present(state,[],true,false)
	var deadline := Time.get_ticks_msec()+5000
	var music := score.find_children("*","AudioStreamPlayer",false,false)
	while not music.any(func(v): return v.stream) and Time.get_ticks_msec()<deadline:
		await process_frame
		music = score.find_children("*","AudioStreamPlayer",false,false)
	if not music.any(func(v): return v.stream):
		push_error("Score preparation timed out")
		score.shutdown()
		quit(1)
		return
	check(music.all(func(v): return not v.playing),"Cold completion respects mute")
	score.present(state,[],false,false)
	check(music.any(func(v): return v.playing and v.volume_db > -60 and v.stream.get_length() >= 8),"Idle street needs a sustained score")
	check(audible(music)==1,"Calm starts without percussion")
	state.contact.cameras[0].contact = true
	score.present(state,[],false,false)
	await create_timer(0.32).timeout
	check(audible(music)==2,"Camera contact adds rhythm")
	state.contact.cameras[0].contact = false
	for boss in ["daemon","moderate"]:
		state[boss] = {"status":"active"}
		var frozen := var_to_bytes(state)
		score.present(state,[],false,false)
		await create_timer(0.32).timeout
		check(music.size()==3 and audible(music)==3,"Active "+boss+" brings full arrangement")
		check(var_to_bytes(state)==frozen,"Snapshot remains unchanged")
		state.erase(boss)
	var peak := 0.0
	var tracks := []
	for voice in music:
		var clip: AudioStreamWAV = voice.stream
		var pcm := clip.data
		check(clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_end*2==pcm.size(),"Gapless loop region")
		var high := 0
		for i in clip.loop_end:
			high = maxi(high,absi(pcm.decode_s16(2*i)))
		check(high>1000 and high<32767 and not pcm in tracks,"Distinct non-silent stem without clipping")
		tracks.append(pcm)
		peak += voice.volume_linear*high/32768
	check(peak<0.4,"Music leaves peak headroom for spatial cues")
	var normal: float = music[0].volume_db
	for kind in ["warning","damage"]:
		var events := [{"eventType":kind,"secondaryId":"1"}]
		state.player = {"id":"1"}
		var saved := var_to_bytes(events)
		score.present(state,events,false,false)
		check(music[0].volume_db<=normal-9,"Duck immediately for "+kind)
		check(saved==var_to_bytes(events),"Events remain unchanged")
		await create_timer(0.9).timeout
		check(is_equal_approx(music[0].volume_db,normal),"Release after cue")
	score.set_level(-6.0)
	check(is_equal_approx(music[0].volume_db,normal-6),"Independent music attenuation")
	score.set_level(-80.0)
	check(music.all(func(v): return not v.playing),"Zero gain stops all loops")
	score.set_level(0.0)
	for silent in [[true,false],[false,true]]:
		score.present(state,[],silent[0],silent[1])
		check(music.all(func(v): return not v.playing),"Mute and pause stop all loops")
		score.present(state,[],false,false)
		check(audible(music)==1,"Resume at current pressure")
	score.shutdown()
	check(music.all(func(v): return not v.playing and not v.stream),"No streams survive shutdown")
	var retry := Score.new()
	root.add_child(retry)
	retry.present(state,[],false,false)
	retry.shutdown()
	await create_timer(0.15).timeout
	check(retry.find_children("*","AudioStreamPlayer",false,false).all(func(v): return not v.stream),"Cancel pending synthesis on scene change")
	if not failed:
		print("PASS score")
	quit(int(failed))

func audible(voices: Array) -> int:
	return voices.filter(func(v): return v.playing and v.volume_db>-60).size()
