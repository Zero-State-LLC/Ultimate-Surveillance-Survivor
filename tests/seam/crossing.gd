extends "priority_view.gd"
## Capture through the actual 003 presenter, with an optional ordinary vs reduced visual pass.
## Match the trace and end state from the isolated four-tactic proof.
const GOLD := "06e58a70045dcafd8133f4c1d6a2be79a99b04d1d1edc0e47c1b1c0175f87539"
const EVENTS := "f9fcafe90f9eb5a6580964e85fed53994e08a934ff561ff805362463296598d3"

func _run():
	var args := OS.get_cmdline_user_args()
	var dest := ""
	if args.has("--out") and DisplayServer.get_name()!="headless":
		dest = args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(dest)
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.shooting = true
	if dest:
		g.get_window().set_flag(Window.FLAG_NO_FOCUS,true)
		g.get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	g.operation = "standard"
	g.network = true
	g.patrol = true
	g.contracts = true
	g.captions = true
	if not g.civic_rules or not g.reset():
		quit(2)
		return
	var r = g.course
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var rows := []
	var samples := []
	var timeline := []
	for step in 1490:
		if r.clock()>=1480:
			break
		var t: int = r.clock()
		g._advance(_bait_cmd(r))
		if t==r.clock() and r.state.build.pending:
			break
		g.signals.present(r.state,r.events,false,not r.state.build.pending.is_empty())
		if r.events:
			trace.update(JSON.stringify(r.events).to_utf8_buffer())
		for e in r.events:
			if r.state.player.surface=="22" and e.eventType=="warning" and e.payload.kind=="cableCarCorrelator" and not _first_warn:
				_first_warn = e.tick
				timeline.append(e.tick)
			if (e.eventType=="transitPriority" and e.secondaryId=="74") or (e.eventType=="nodeRestored" and e.primaryId=="74"):
				timeline.append(e.tick)
		if not dest:
			continue
		if r.clock()>=882 and r.clock()<=1146:
			g._show_state()
			var before := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append(Time.get_ticks_usec()-before)
			if r.clock()%4==0 or r.clock() in [946,1010,1011,1130,1131]:
				var file_name := "crossing-%04d.png"%r.clock()
				if g.get_viewport().get_texture().get_image().save_png(dest.path_join(file_name))!=OK:
					failed = true
				rows.append({"tick":r.clock(),"status":r.state.nodes.nodes[3].status,"name":file_name,
					"contact":r.state.contact.cameras[2].contact,"state":r.kernel.digest()})
	var digest: String = r.kernel.digest()
	var ordered := trace.finish().hex_encode()
	if dest:
		var file := FileAccess.open(dest.path_join("manifest.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify({"frames":rows,"events":ordered,"state":digest,"observed":timeline,
			"identity":r.state.identity,"render_wait_us":samples}, "  "))
		file.close()
	check(digest==GOLD and ordered==EVENTS and timeline==[946,1011,1131],"Civic crossing timeline or digests diverged")
	await g.silence()
	if not failed:
		print("PASS Civic crossing ",timeline," ",digest," ",ordered)
	quit(int(failed))
