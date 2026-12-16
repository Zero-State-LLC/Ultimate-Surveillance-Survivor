extends SceneTree
## U-16 A02 A05 A14. The exit rhythm must never outrank an attack.
func _initialize():
	run.call_deferred()

func run():
	var cues := preload("res://spatial.gd").new()
	root.add_child(cues)
	var s := {"player":{"x":0,"z":0,"id":"1"},"tick":1,"pulse":{},
		"extraction":{"active":"phoenixSteps","hold":1,"routes":[{"kind":"phoenixSteps","required":300}]}}
	cues.toggle()
	cues.present({},s,[{"eventType":"exitEntered","tick":1,"ordinal":0}])
	var ok := cues.caption()=="HOLD STARTED" and cues._voices.all(func(v): return not v.playing)
	s.tick = 2
	s.extraction.active = ""
	s.extraction.hold = 0
	cues.present({},s,[{"eventType":"exitReset","tick":2,"ordinal":0}])
	ok = ok and cues.caption()=="HOLD RESET"
	s.tick = 3
	s.extraction.active = "phoenixSteps"
	s.extraction.hold = 1
	cues.present({},s,[{"eventType":"exitEntered","tick":3,"ordinal":0}])
	ok = ok and cues.caption()=="HOLD STARTED"
	cues.toggle()
	s.tick = 242
	s.extraction.hold = 240
	var saved := var_to_bytes(s)
	cues.present({},s,[])
	cues.present({},s,[])
	ok = ok and cues._voices.filter(func(v): return v.playing and v.stream==cues.clips.get("boarding")).size()==1
	ok = ok and saved == var_to_bytes(s)
	cues.reset()
	s.tick = 302
	s.extraction.hold = 300
	cues.present({},s,[{"eventType":"studyEnded","tick":302,"ordinal":0,"payload":{"result":"extracted"}}])
	ok = ok and cues.caption()=="EXTRACTED" and cues._voices.any(func(v): return v.playing and v.stream==cues.clips.finish)
	cues.shutdown()
	await create_timer(0.4).timeout
	print("PASS boarding" if ok else "FAIL boarding")
	quit(0 if ok else 1)
