extends "launch.gd"
## A01–A12. Real title and setup events, then commands at the same public seam as live controls.
## No mutation of the simulation. Every source and pack run uses a fresh disposable profile.
const GOLD := "afb8941077aba966420ccfdaff829fef24207ad422f4067270862eac72921d0e"
const ORDERED := "09444a05d3b84b8d3a23214261eb7ed0042829a423dd63646f697cf02819189e"
const TAGS := {30:"01-start",914:"04-correlator",2010:"service",2670:"plaza-entry",
	3015:"plaza-3015",3191:"02-street-fight",3600:"plaza-3600",5026:"05-daemon",
	6956:"06-court",7740:"court-7740",9653:"07-extraction",9831:"last-hold",9832:"08-terminal"}
var directory := ""
var frames := []
var facts := {}
var watched := {}
var trace := HashingContext.new()
var broken := false

func save_frame(tag: String):
	if not directory or watched.has(tag):
		return
	watched[tag] = true
	for i in 5:
		game._show_state()
		await RenderingServer.frame_post_draw
	var path := directory.path_join(tag+".png")
	var s: Dictionary = game.course.state
	if game.get_viewport().get_texture().get_image().save_png(path)!=OK:
		broken = true
		return
	frames.append({"name":tag+".png","tick":s.tick,"surface":s.player.surface,"hp":s.pulse.hp,
		"exposure":s.contact.exposure,"contacts":s.contact.cameras.filter(func(c): return c.contact).map(func(c): return c.id),
		"policy":s.get("moderate",{}).get("policy",""),"hold":s.get("extraction",{}).get("hold",0),
		"enemies":s.pulse.enemies.size(),"forecasts":s.pulse.forecasts.size(),
		"state":game.course.kernel.digest(),"sha256":FileAccess.get_sha256(path)})
	print("FRAME ",tag," ",s.tick)

func decision(offer: Dictionary) -> String:
	if offer.pending=="branch":
		return "ghostStep" if "ghostStep" in offer.options else offer.options[0]
	if offer.pending=="specialization":
		return offer.options[0]
	for pick in ["vitality","heal","kineticCadence","quickRecovery"]:
		if pick in offer.options:
			return pick
	return offer.options.front()

func play() -> bool:
	if not game.home.visible or not game.civic_rules:
		return false
	await save_frame("00-title")
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	await save_frame("setup")
	press(KEY_ENTER)
	if game.operation!="standard" or not game.journal.eligible or game.course.state.identity.rulesetVersion!="uss-rules-003":
		return false
	var path := [[-64,0,"cache"],[-64,64,"walk"],[0,64,"walk"],[0,0,"pulse"],[64,0,"walk"],
		[64,6,"disrupt"],[64,0,"walk"],[72,0,"daemon"],[128,0,"moderate"],[192,0,"exit"]]
	trace.start(HashingContext.HASH_SHA256)
	for frame in 11000:
		if game.course.complete():
			break
		var s: Dictionary = game.course.state
		var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
		if s.build.pending:
			await save_frame("choice-"+s.build.pending)
			cmd.choiceId = decision(s.build)
		else:
			var p: Dictionary = s.player
			var goal: Array = path[0]
			var dx: int = goal[0]*256-p.x
			var dz: int = goal[1]*256-p.z
			if absi(dx)>16:
				cmd.moveX = signi(dx)*127
			elif absi(dz)>16:
				cmd.moveZ = signi(dz)*127
			elif goal[2]=="walk" or goal[2] in s.gates:
				path.pop_front()
			elif goal[2] in ["cache","pulse","disrupt"]:
				if s.contracts.core!=goal[2]:
					path.pop_front()
				elif goal[2]=="disrupt":
					cmd.interact = true
			if goal[2] in ["pulse","daemon","moderate"] and absi(dx)<512 and p.cooldownTicks<=1:
				for f in s.pulse.forecasts:
					if f.surface==p.surface and f.hitTick-s.tick==5:
						cmd.moveX = 0
						cmd.moveZ = -127 if p.z>0 else 127
						cmd.dodge = true
						break
			if goal[2]=="daemon" and s.get("daemon",{}).get("relayOpen",false):
				cmd.interact = true
		game._advance(cmd)
		if game.course.clock()==s.tick and cmd.choiceId==null:
			return false
		s = game.course.state
		game.signals.present(s,game.course.events,false,not s.build.pending.is_empty())
		if game.course.events:
			trace.update(JSON.stringify(game.course.events).to_utf8_buffer())
		for event in game.course.events:
			facts[event.eventType] = facts.get(event.eventType,0)+1
		if not directory:
			# Yield different command batches to the scene tree while retaining integer step order.
			if frame % (31 if game.enlarged else (73 if game.quality=="high" else 127)) == 0:
				await process_frame
			continue
		if s.tick==7514:
			await save_frame("court-preview-safety")
		if s.tick in TAGS:
			await save_frame(TAGS[s.tick])
		if s.player.surface=="23" and s.contact.cameras.filter(func(c):return c.contact).size()>1:
			await save_frame("plaza-overlap")
		var boss: Dictionary = s.get("moderate",{})
		if boss.get("status","")=="active":
			if boss.get("nextPolicy",""):
				await save_frame("court-preview-"+str(boss.nextPolicy))
			if boss.get("policy",""):
				await save_frame("court-"+str(boss.policy))
		if s.get("daemon",{}).get("relayOpen",false):
			await save_frame("interrupt")
		if s.get("extraction",{}).get("hold",0)>0 and s.pulse.forecasts:
			await save_frame("hold-under-fire")
		if s.tick in range(6830,7140,20):
			await save_frame("court-motion-"+str(s.tick))
	game._show_state()
	var state: String = game.course.kernel.digest()
	var events := trace.finish().hex_encode()
	var s: Dictionary = game.course.state
	print("END ",s.terminal," ",s.tick," ",state," ",events)
	if directory:
		var log := FileAccess.open(directory.path_join("manifest.json"),FileAccess.WRITE)
		log.store_string(JSON.stringify({"identity":s.identity,"frames":frames,"tick":s.tick,"terminal":s.terminal,
			"events":events,"facts":facts,"state":state,"large":game.enlarged,"reduced":game.reduced,
			"adapter":RenderingServer.get_video_adapter_name(),"quality":game.quality}, "  "))
		log.close()
	if broken or s.tick!=9832 or s.terminal!="extracted" or state!=GOLD or events!=ORDERED:
		return false
	var incident: Variant = game.info.get("incident")
	if not incident is Dictionary or "Permit granted" not in incident.get("verdict","") or "Phoenix Steps held 5.0 s" not in incident.get("chain","") or not incident.get("tip",""):
		print("FAIL missing incident in result")
		return false
	if game.enlarged:
		var words := ""
		for label in game.large.get_children():
			if label.visible:
				words += label.text
		if incident.chain not in words or incident.tip not in words or incident.verdict not in words:
			return false
	print("PASS Civic journey ",state," ",events)
	return true

func _run():
	var args := OS.get_cmdline_user_args()
	if args.has("--out") and DisplayServer.get_name()!="headless":
		directory = args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(directory)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	if directory:
		game.get_window().set_flag(Window.FLAG_NO_FOCUS,true)
		game.get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	var ok := await play()
	if not ok:
		print("FAIL Civic journey ",game.course.clock()," ",game.operation)
	await game.silence()
	quit(0 if ok else 1)
