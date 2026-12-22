extends SceneTree
## R4-Tactics A02/A06/A14. A real kit selection and the first credited benefit.
const View := preload("res://overlay.gd")
const Large := preload("res://large.gd")
const Signals := preload("res://signals.gd")
const Arsenal := preload("res://arsenal.gd")
var failed := false

func check_clock(net: Signals, start: Dictionary):
	var frame := start.duplicate(true)
	var font := ThemeDB.fallback_font
	for kind in ["focus","distinctHits","relayDisable","contactBreak","evasion","signalJammer","ghostStep","ricochetPulse"]:
		net.present(start,[],false,false)
		frame.tick = 70
		frame.pulse.sync = true
		frame.pulse.syncUntil = 250
		net.present(frame.duplicate(true),[{"tick":70,"eventType":"syncGranted","payload":{"kind":kind}}],false,false)
		var initial: String = net.captions().payoff
		check("3.0 s" in initial and "Sync" in initial,"fresh timer "+kind)
		if kind=="relayDisable":
			# A 2 s shutter reopens a full second before the earned slot expires.
			frame.tick = 190
			net.present(frame.duplicate(true),[],false,false)
			var restored: String = net.captions().payoff
			check("Relay" in restored and "shut" not in restored and "1.0 s" in restored,"restored Relay grant")
		frame.tick = 249
		net.present(frame.duplicate(true),[],false,false)
		check("0.1 s" in net.captions().payoff,"timer survives first toast "+kind)
		frame.tick = 250
		net.present(frame.duplicate(true),[],false,false)
		var last: String = net.captions().payoff
		check("expired" not in last and "0.0 s" not in last,"last eligible instant "+kind)
		for line in [initial,last,Signals.EARN[kind]+" → Sync spent",Signals.EARN[kind]+" → Sync missed"]:
			check(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,36).x<622,"timer width "+line)
			check(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<340,"normal width "+line)
		frame.tick = 251
		frame.pulse.sync = false
		net.present(frame.duplicate(true),[],false,false)
		check(net.captions().payoff=="Sync expired","expiry "+kind)
		frame.tick = 350
		net.present(frame.duplicate(true),[],false,false)
		check(net.captions().payoff.is_empty(),"expiry clears "+kind)
		net.present(start,[],false,false)
		frame.tick = 249
		frame.pulse.sync = true
		net.present(frame.duplicate(true),[],false,false)
		frame.tick = 250
		frame.pulse.sync = false
		net.present(frame.duplicate(true),[{"tick":250,"eventType":"syncSpent","payload":{"id":"70"}}],false,false)
		frame.tick = 251
		net.present(frame.duplicate(true),[],false,false)
		check("spent" in net.captions().payoff,"last legal spend must not expire")


func check(ok: bool, why: String):
	if not ok:
		print("FAIL ",why)
		failed = true


func _initialize():
	run.call_deferred()


func run():
	var font := ThemeDB.fallback_font
	var panel := Large.new()
	root.add_child(panel)
	var route := preload("res://route.gd").new()
	var expected := [["third","foe"],["Ricochet","3 foes"],["contact","shot"],["Relay","3 foes"]]
	var net := Signals.new()
	net.compact = true
	root.add_child(net)
	for i in Arsenal.LOADOUTS.size():
		var kit: String = Arsenal.LOADOUTS[i]
		check(route.operation("standard","20261212",kit,"normal",false,true),"operation "+kit)
		var pick := {"kit":i,"mode":"standard","difficulty":1,"seed":"20261212"}
		for controller in [false,true]:
			panel.present({},false,controller,pick,0,"",{},false)
			var cue := ""
			var bounds := []
			for label in panel.get_children():
				if not label.visible:
					continue
				var r: Rect2 = label.get_rect()
				check(Rect2(0,0,1920,1080).encloses(r),"picker overflow "+label.text)
				for other: Rect2 in bounds:
					check(not r.intersects(other),"picker collision "+label.text)
				bounds.append(r)
				if "Sync" in label.text and not "Auto-fire" in label.text:
					cue = label.text
			for token in expected[i]:
				check(token in cue,"kit "+kit+" lacks "+token)
			check(font.get_string_size(cue,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x<=980,"normal slot "+kit)
		if kit=="chorus":
			for id in ["ricochetPulse","closedCircuit"]:
				var action: String = View.Notes.offer(route.state,id)[1]
				check("Sync" in action and "two" in action,"explain two neighbors "+id)
				check(font.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,42).x<=1880,"offer width "+id)
		var frame := route.state.duplicate(true)
		net.present(frame,[],false,false)
		var reasons := ["focus","distinctHits","contactBreak","relayDisable"]
		var examples := ["foe","foes","Sight","Relay"]
		frame.tick = 10
		net.present(frame,[{"tick":10,"eventType":"syncGranted","payload":{"kind":reasons[i]}}],false,false)
		var grant: String = net.captions().payoff
		check(examples[i] in grant and "Sync" in grant,"grant "+kit)
		frame.tick = 11
		net.present(frame,[{"tick":11,"eventType":"syncSpent","payload":{"id":"47"}}],false,false)
		var spent: String = net.captions().payoff
		check(examples[i] in spent and "Sync spent" in spent,"spend "+kit)
		frame.tick = 12
		net.present(frame,[{"tick":12,"eventType":"miss","payload":{"id":"48"}}],false,false)
		check(net.captions().payoff==spent,"different miss must keep source")
		frame.tick = 13
		net.present(frame,[{"tick":13,"eventType":"miss","payload":{"id":"47"}}],false,false)
		var missed: String = net.captions().payoff
		check("missed" in missed and examples[i] in missed,"miss keeps cause "+kit)
		for msg in [grant,spent,missed]:
			check(font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,36).x<=622,"200% "+msg)
			check(font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=340,"100% "+msg)
		net.present(route.state,[],false,false)
		check(net.captions().payoff.is_empty(),"clear on restart")
	check_clock(net,route.state)
	print("FAIL R4 Sync" if failed else "PASS R4 Sync cards and credited shots")
	quit(1 if failed else 0)
