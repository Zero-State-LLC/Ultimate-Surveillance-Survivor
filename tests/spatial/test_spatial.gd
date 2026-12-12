extends SceneTree
## U-16 / A02, A03, A05, A14. Exercise accepted events through the practice presenter.
const Spatial := preload("res://spatial.gd")
var failed := false

func _initialize():
	_run.call_deferred()

func check(condition: bool, message: String):
	if not condition:
		failed = true
		push_error(message)

func _run():
	var audio := Spatial.new()
	root.add_child(audio)
	var state := {"tick":10, "terminal":"", "player":{"id":"1","x":1024,"y":0,"z":512},
		"pulse":{"enemies":[{"id":"12","x":0,"y":0,"z":512}]}}
	var before := state.duplicate(true)
	before.tick -= 1
	var warning := {"eventType":"warning","primaryId":"12","secondaryId":"1",
		"payload":{"x":1024,"z":512,"originX":0,"originZ":512,"shape":"line"}}
	var original := var_to_bytes([before,state,warning])
	audio.toggle()
	audio.present(before,state,[warning])
	check(audio.caption() == "LINE LEFT","Muted warning must point to source, not target")
	check(original == var_to_bytes([before,state,warning]),"Presentation changed input")
	audio.toggle()
	state.tick += 1
	var hits := []
	for index in 24:
		hits.append({"eventType":"damage","primaryId":"1","secondaryId":"12","payload":{"amount":10}})
	audio.present(before,state,hits + [warning] + hits)
	var sources := audio.find_children("*","AudioStreamPlayer3D",false,false)
	var ears := audio.find_children("*","AudioListener3D",false,false)
	check(sources.size() > 0 and sources.size() <= 8,"Bounded spatial pool")
	check(ears.size() == 1 and ears[0].is_current() and ears[0].global_position == Vector3(4,0,2),"Listener anchored to courier")
	await physics_frame
	await physics_frame
	check(sources.any(func(v): return v.playing and v.stream == audio.clips.warning and v.global_position == Vector3(0,0,2)),"Critical source survives hit burst")
	await create_timer(0.45).timeout
	state.tick += 1
	var camera := {"id":"77","x":2048,"y":256,"z":512}
	state.contact = {"cameras":[camera]}
	var contact := {"eventType":"cameraContact","primaryId":"77","secondaryId":"1","payload":{"contact":true}}
	audio.present(before,state,[contact,warning])
	audio.cue("dash",-10)
	await physics_frame
	await physics_frame
	check(audio.caption().contains("CONTACT RIGHT") and audio.caption().contains("LINE LEFT"),"Two distinct captions")
	check(sources.any(func(v): return v.playing and v.global_position == Vector3(8,1,2)),"Camera contact emitted in place")
	audio.set_gains(0.5,0.5,1.0)
	check(is_equal_approx(audio.players[0].volume_db,-10 + linear_to_db(0.5)),"Separate movement gain")
	check(sources.any(func(v): return v.playing and is_equal_approx(v.volume_db,-7 + linear_to_db(0.25))),"Master and effects gains")
	audio.toggle()
	check(sources.all(func(v): return not v.playing) and not audio.players[0].playing,"Mute stops both channels")
	check(audio.caption().contains("LINE LEFT"),"Mute preserves warning")
	audio.reset()
	check(audio.caption().is_empty() and audio.muted,"Reset discards old events and retains preferences")
	state.pulse.enemies.clear()
	state.tick += 1
	var hurt := {"eventType":"damage","primaryId":"12","secondaryId":"1","payload":{"amount":7}}
	audio.present(before,state,[hurt,{"eventType":"syncGranted","primaryId":"1","secondaryId":"1","payload":{}}])
	check(audio.caption() == "HURT 7 LEFT  /  SYNC READY","Retired source and Sync captions")
	state.tick += 80
	audio.present(before,state,[])
	check(audio.caption().is_empty(),"Expired caption")
	var relay := {"eventType":"alertDelivered","primaryId":"33","secondaryId":"77","payload":{}}
	var detection := {"eventType":"detectionChanged","payload":{"from":"hidden","to":"observed"}}
	audio.present(before,state,[relay,detection])
	check(audio.caption() == "OBSERVED  /  ALERT RIGHT","Escalation and receiving relay are distinct")
	var next := detection.duplicate(true)
	next.payload.to = "tracked"
	audio.present(before,state,[next])
	check("TRACKED" in audio.caption() and "OBSERVED" not in audio.caption(),"Only current detection remains")
	audio.reset()
	var disrupted := {"eventType":"disrupted","primaryId":"1","secondaryId":"12","payload":{}}
	audio.present(before,state,[disrupted])
	check(audio.caption() == "DISRUPTED LEFT","Status points to affected actor")
	audio.present(before,state,[warning,relay,disrupted,detection])
	check(audio.caption().begins_with("LINE LEFT") and audio.caption().length() <= 42,"Caption priority and width")
	audio.reset()
	audio.present(before,state,[{"eventType":"syncGranted","tick":state.tick,"ordinal":0}])
	state.tick += 1
	var spent := {"eventType":"syncSpent","tick":state.tick,"ordinal":0}
	audio.present(before,state,[spent])
	check(audio.caption() == "SYNC USED","Consumption retires the ready caption")
	audio.toggle()
	audio.present(before,state,[spent])
	check(sources.all(func(v): return not v.playing),"Redelivery after unmute does not replay")
	var timbres := []
	for loadout in ["civicPulse","chorus","arcLoom","afterimage"]:
		audio.reset()
		state.pulse.loadout = loadout
		state.tick += 1
		audio.present(before,state,[{"eventType":"launch","primaryId":"1","secondaryId":"12","payload":{}}])
		await physics_frame
		await physics_frame
		for source in sources:
			if source.playing and source.stream.data not in timbres:
				timbres.append(source.stream.data)
	check(timbres.size() == 4,"Four distinct launch sounds")
	await create_timer(0.1).timeout
	audio.shutdown()
	check(sources.all(func(v): return v.stream == null),"Shutdown releases spatial streams")
	await create_timer(0.35).timeout
	audio.free()
	if not failed:
		print("U-16 spatial presentation passed")
	quit(int(failed))
