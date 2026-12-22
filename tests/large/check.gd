extends SceneTree
## #25 A02/A03/A05. Check the visible typography and bounds at the design
## resolution. These checks cannot establish legibility during native play.
var failed := false
var view: Control

func _initialize():
	call_deferred("_test")

func check(ok: bool, message: String):
	if not ok:
		failed = true
		print("FAIL ",message)

func screen(expected: Array):
	var text := ""
	var occupied := []
	for label in view.find_children("*","Label",true,false):
		if not label.is_visible_in_tree():
			continue
		var bounds: Rect2 = label.get_global_rect()
		var px: int = label.get_theme_font_size("font_size")
		var font: Font = label.get_theme_font("font")
		check(px >= 36, "small text "+label.text)
		var measured := font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,bounds.size.x,px)
		check(measured.x <= bounds.size.x and measured.y <= bounds.size.y,
			"clipping "+label.text)
		check(Rect2(0,0,1920,1080).encloses(bounds), "offscreen "+label.text+str(bounds))
		for previous in occupied:
			check(not bounds.intersects(previous),"overlap "+label.text+str(bounds)+str(previous))
		occupied.append(bounds)
		text += label.text+"\n"
	for word in expected:
		check(word in text, "missing "+word)

func _test():
	var route := preload("res://route.gd").new()
	check(route.begin("20261212"),"trace")
	if not ResourceLoader.exists("res://large.gd"):
		print("FAIL missing large layout")
		quit(1)
		return
	view = load("res://large.gd").new()
	root.add_child(view)
	var before := route.state.duplicate(true)
	view.present(route.state,false,false,{},0,"Signal acquired",{"target":"Stay in a Camera field for half a second"},true)
	screen(["100 HP","HIDDEN","Exposure 0","Confidence 0","SYNC","Stay in a Camera field","Signal acquired","Dodge"])
	check(route.state == before,"snapshot mutated")
	# C1 / A03. Breaking local contact cannot end a latched Lockdown.
	check(route.operation("standard","20261212","chorus","normal",false,true),"Civic operation")
	var civic := route.state
	var status := preload("res://signals.gd").new()
	civic.contact.detection = "lockdown"
	for after_daemon in [false,true]:
		if after_daemon:
			civic.gates.append("daemon")
		status.present(civic,[],false,false)
		view.present(civic,false,false,{},0,"",status.captions(),false)
		screen(["LOCKDOWN","Exposure 0","CLEAR","Until exit" if after_daemon else "Beat Daemon"])
		for label in view.get_children():
			if label.visible and "LOCKDOWN" in label.text:
				check(label.get_theme_color("font_color")==view.ALERT,"Lockdown stays urgent at zero Exposure")
	# At the Plaza Relay both lenses watch. Each reading belongs to its own Camera.
	var sensors: Array = civic.contact.cameras.filter(func(c): return c.surface=="23")
	check(sensors.size()==2,"Plaza pair")
	civic.player.merge({"x":0,"z":1536,"surface":"23"},true)
	sensors[0].merge({"contact":true,"confidence":1000},true)
	sensors[1].merge({"contact":true,"confidence":108},true)
	civic.contact.exposure = 1000
	for amount in [108,1000]:
		sensors[1].confidence = amount
		status.present(civic,[],false,false)
		view.present(civic,false,false,{},0,"",status.captions(),false)
		screen(["CAM 77+78","1000/"+str(amount),"Until exit","Exposure 1000"])
	sensors[0].contact = false
	sensors[1].confidence = 120
	status.present(civic,[],false,false)
	view.present(civic,false,false,{},0,"",status.captions(),false)
	screen(["CAM 78","Confidence 120"])
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_BRACKETRIGHT
	check(view.controls.capture("dodge",key),"long dodge remap")
	view.present(civic,false,false,{},0,"",status.captions(),false)
	screen(["Dodge",view.controls.label("dodge",false)])
	view.controls.reset()
	status.free()
	check(route.workshop("20261212","afterimage","normal"),"workshop")
	var frame := route.state
	frame.tick = 90
	frame.player.cooldownTicks = 70
	frame.contact.cameras[0].merge({"confidence":1000,"contact":true},true)
	frame.contact.exposure = 1000
	frame.contact.detection = "lockdown"
	frame.pulse.targetId = "12345"
	frame.pulse.enemies = [{"kind":"autonomousInformant","id":"12345"}]
	frame.pulse.sync = true
	frame.pulse.forecasts = [
		{"kind":"autonomousInformant","damage":18,"hitTick":110},
		{"kind":"cableCarCorrelator","damage":20,"hitTick":90},
		{"kind":"relayWarden","damage":15,"hitTick":92}]
	frame.contact.ghost = {"concealedUntil":120,"decoy":{"expiresTick":150}}
	frame.pulse.guardedUntil = 130
	frame.nodes.targetId = frame.nodes.nodes[0].id
	frame.nodes.nodes[0].status = "suppressed"
	frame.nodes.nodes[0].until = 130
	frame.nodes.ready = 120
	var net := preload("res://signals.gd").new()
	net.present(frame,[{"tick":90,"primaryId":"102","secondaryId":"103","eventType":"alertDelivered"},
		{"tick":90,"primaryId":"102","eventType":"tamperSpike","payload":{"amount":150}}],false,false)
	view.present(frame,false,false,{},0,"Informant 12345   −18 HP",net.captions(),true)
	screen(["LOCKDOWN","Exposure 1000","Confidence 1000","SYNC READY","Informant 12345",
		"0.33 s","−20 HP","NOW","Warden","Delivered","Tamper","Suppressed","Concealed","Guard","0/2","Hold E"])
	frame.pulse.forecasts.clear()
	frame.nodes.targetId = ""
	net.present(frame,[],true,false)
	view.present(frame,false,true,{},0,"",net.captions(),false)
	screen(["Cycle","Hold RB","START"])
	frame.build.branch = "ricochetPulse"
	frame.build.specialization = "closedCircuit"
	frame.build.perks = ["quickRecovery","fieldDiscipline","tacticalReserve","kineticCadence"]
	net.present(frame,[],false,false)
	view.present(frame,false,false,{},0,"",net.captions(),false)
	screen(["LIVE CAMERAS","Ricochet Pulse","Closed Circuit","Tactical Reserve","Kinetic Cadence"])
	net.free()
	for index in 4:
		view.present(frame,false,index%2 == 0,{"kit":index,"difficulty":1,"workshop":true},0,"",{},false)
		screen(["Workshop","Normal","Start","Back","› "+["Civic Pulse","Chorus","Afterimage","Arc Loom"][index]])
	for preset in ["quick","standard","daily","tutorial"]:
		var setup := {"mode":preset,"locked":true,"kit":1,"difficulty":1,"seed":"18446744073709551615","date":"2026-12-13"}
		for pad in [true,false]:
			view.present(frame,false,pad,setup,0,"",{},false)
			screen(["Field training" if preset=="tutorial" else preset.capitalize(),"Controls"])
			var editor := {"row":4,"listening":false,"notice":"Choosing an assigned input swaps the two actions"}
			view.present(frame,false,pad,editor,0,"",{},false)
			screen(["Dodge","Select exit","Defaults"])
	var choices := preload("res://choices.gd").new()
	choices.reset("20261212","standard")
	for kind in ["branch","specialization","perk","optional"]:
		check(choices.offer(kind),"offer "+kind)
		frame.build = choices.snapshot()
		var expected := ["Confirm","Browse","› "+choices.title(frame.build.options[1])]
		for option in frame.build.options:
			expected.append(choices.title(option))
			expected.append(choices.description(option))
		view.present(frame,false,true,{},1,"",{},false)
		screen(expected)
		check(choices.pick(frame.build.options[0]),"pick "+kind)
	frame.build = choices.snapshot()
	var settings := {"reduced":true,"captions":false,"quality":"High"}
	for pad in [false,true]:
		view.present(frame,true,pad,{},0,"",settings,true)
		screen(["Resume","Retry","Quit","200%","Reduced motion","flashes","Captions","High","Muted",
			"Up" if pad else "T   Text","Down" if pad else "F   Reduced","Left" if pad else "C   Captions","Right" if pad else "H   Quality"])
	frame.pulse.lastDamage = {"kind":"cableCarCorrelator","sourceId":"12345","amount":17}
	for outcome in ["death","clear","lockdown"]:
		frame.terminal = outcome
		view.present(frame,false,false,{},0,"",{},false)
		screen(["Retry","Quit",{"death":"Cable Car 12345 dealt the final 17 damage","clear":"Signal delivered","lockdown":"Exposure reached 1000"}[outcome]])
	if not failed:
		print("PASS large")
	quit(int(failed))
