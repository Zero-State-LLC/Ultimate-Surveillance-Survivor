extends "attempt.gd"
## Job route #115. The return from Service puts the Courier on the far side of P1.
## Check both edges of the shutter and continue through the Service Gate hold.
var game
var folder := ""
var seen := []
var armed := false

func frame(tag: String):
	if folder.is_empty():
		return
	for i in 4:
		game._show_state()
		await RenderingServer.frame_post_draw
	if game.get_viewport().get_texture().get_image().save_png(folder.path_join(tag+".png"))!=OK:
		push_error("Missing return frame "+tag)

func _initialize():
	play.call_deferred()

func play():
	civic = true
	policy = "jobs"
	branch = "ricochetPulse"
	specialization = "longWire"
	var args := OS.get_cmdline_user_args()
	if args.has("--out") and DisplayServer.get_name()!="headless":
		folder = args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(folder)
		game = load("res://main.tscn").instantiate()
		root.add_child(game)
		game.set_physics_process(false)
		game.shooting = true
		game.get_window().set_flag(Window.FLAG_NO_FOCUS,true)
		game.get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		game.operation = "standard"
		game.network = true
		game.patrol = true
		game.contracts = true
		game.run_seed = "20261213"
		game.kit = game.KITS.find("afterimage")
		if not game.reset():
			quit(2)
			return
		route = game.course
	elif not route.operation("standard","20261213","afterimage","normal",false,true):
		quit(2)
		return
	var ok := await check_return()
	if game:
		await game.silence()
	quit(0 if ok else 1)

func check_return() -> bool:
	plan()
	trace.start(HashingContext.HASH_SHA256)
	for frame_id in 15000:
		if route.complete():
			break
		var before := route.state
		if not advance():
			return false
		measure(before)
		var s := route.state
		if game:
			game._review_feedback(before)
			game.signals.present(s,route.events,false,not s.build.pending.is_empty())
		for e in route.events:
			if e.eventType=="warning" and e.tick==5849 and e.payload.kind=="cableCarCorrelator":
				armed = true
			if e.eventType=="transitPriority":
				if not armed or e.tick!=5892 or e.secondaryId!="77" or e.payload.stripId!="P1" or e.payload.until!=6012:
					return false
				seen.append(e.tick)
			if e.eventType=="nodeRestored" and e.primaryId=="77" and e.tick==6012:
				seen.append(e.tick)
		if s.tick>=5891 and s.tick<=6012:
			var closed: bool = s.tick>=5892 and s.tick<6012
			var node: Dictionary = s.nodes.nodes.filter(func(n):return n.id=="77")[0]
			var camera: Dictionary = s.contact.cameras.filter(func(c):return c.id=="77")[0]
			if node.integrity!=3 or (node.status=="suppressed")!=closed or camera.field.is_empty()!=closed:
				return false
		if game and (s.tick in [5849,5891,5892,5951,6011,6012,14540,14541] or (s.tick>5849 and s.tick<5920 and s.tick%6==0)):
			await frame("return-"+str(s.tick))
	var state := route.kernel.digest()
	var events := trace.finish().hex_encode()
	var ok: bool = seen==[5892,6012] and route.state.terminal=="extracted" and route.state.extraction.active=="serviceGate" \
		and state=="8cd01187e958a0c2acb20c76c6d19d73705fa4b282d9caba911aa21fd5b5a99d" \
		and events=="81ca8f084dc8386ed9547ef70d2d6251385bc9c048777d506dd1da4cc78635fc"
	print("PASS Civic Service return " if ok else "FAIL Service return ",seen," ",state," ",events)
	return ok
