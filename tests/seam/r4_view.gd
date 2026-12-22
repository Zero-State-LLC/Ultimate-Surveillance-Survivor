extends SceneTree
## R4-View · A01–05 A07 A09–10 A12 A14. Probe the visible player decisions.
const View := preload("res://overlay.gd")
const Signals := preload("res://signals.gd")
const Words := preload("res://large.gd")
var failed := false

func check(ok: bool, message: String):
	if not ok:
		print("FAIL ",message)
		failed = true

func _initialize():
	run.call_deferred()

func run():
	var route := preload("res://route.gd").new()
	check(route.operation("standard","20261212","civicPulse","normal",false,true),"start")
	var pin := route.kernel.digest()
	var s: Dictionary = route.state.duplicate(true)
	var cam := Camera3D.new()
	cam.fov = 43
	root.add_child(cam)
	var net := Signals.new()
	var hud := Words.new()
	root.add_child(net)
	root.add_child(hud)
	var feet := View._point(s.player)
	cam.position = feet+preload("res://main.gd").VIEW
	cam.look_at(feet)
	s.tick = 12
	var p: Dictionary = s.player
	var f := {"id":"194","kind":"relayWarden","shape":"disk","sourceId":"53",
		"x":p.x,"y":p.y,"z":p.z,"originX":p.x,"originZ":p.z+102,
		"radius":768,"damage":12,"hitTick":34,"surface":p.surface}
	s.pulse.forecasts = [f]
	var cues := preload("res://spatial.gd").new()
	root.add_child(cues)
	cues.toggle()
	var body := {"id":"53","x":p.x,"y":p.y,"z":p.z+102,"kind":f.kind,"hp":10}
	s.pulse.enemies = [body]
	cues.present(s,s,[{"eventType":"warning","primaryId":"53","payload":f}])
	for big in [false,true]:
		check(View.origin_marker(cam,f,big).get("arrow","")=="NEAR" and "DISK NEAR" in cues.caption(),"close Warden bearing")
	body.z -= 2000
	s.tick += 1
	cues.present(s,s,[])
	check("NEAR" in cues.caption(),"committed origin stays with warning")
	f.originZ = p.z+9000
	check(View.origin_marker(cam,f,true).edge,"distant offscreen source")
	f.originZ = p.z+102
	# A third warning used to evict the one about to hit (Warden case 8133).
	cues.reset()
	var trio := []
	var starts := []
	for i in 3:
		var warning: Dictionary = f.duplicate()
		warning.id = str(400+i)
		warning.originX = p.x+[-1280,0,1280][i]
		warning.originZ = p.z + (-1280 if i==1 else 0)
		warning.hitTick = s.tick+2+i*12
		if i==2: warning.shape = "line"
		trio.append(warning)
		starts.append({"eventType":"warning","primaryId":"53","payload":warning})
	s.pulse.forecasts = trio
	cues.present(s,s,starts)
	check(cues.caption().begins_with("DISK LEFT"),"earliest live warning stays first")
	trio[0].spent = true
	s.tick += 1
	cues.present(s,s,[])
	check("DISK LEFT" not in cues.caption() and "LINE RIGHT" in cues.caption(),"restore following warnings")
	s.pulse.forecasts = [f]
	for boss in ["improperSearchDaemon","algorithmicModerate"]:
		var impact := {"kind":boss,"shape":"disk" if boss=="algorithmicModerate" else "ring","x":p.x-1024,"z":p.z,"y":p.y}
		check(View.origin_marker(cam,impact,false).get("arrow","")=="←","boss impact bearing "+boss)
	for role in View.TYPES:
		var label := View.warning_text({"kind":role,"hitTick":33,"damage":18},"NEAR",0)
		check(net.bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<=304,"near warning "+label)
	var near: Dictionary = s.nodes.nodes[0].duplicate(true)
	near.merge({"x":p.x-360,"z":p.z,"y":p.y,"surface":p.surface,"id":"79","kind":"relay","status":"active"},true)
	var down := near.duplicate()
	down.merge({"id":"77","kind":"camera","status":"destroyed","integrity":0},true)
	s.nodes.nodes = [down,near]
	s.nodes.targetId = near.id
	net.compact = true
	net.enlarged = true
	net.present(s,[],false,false)
	var left: Rect2 = net.marker(cam,near).bounds
	var right: Rect2 = net.marker(cam,down).bounds
	check(not left.intersects(right),"chosen Relay and dead Camera need separate space")
	check(not left.has_point(Vector2(960,540)),"preserve the player")
	# Large text and standard text must teach the same action before harm.
	var guided := preload("res://lessons.gd").new()
	var original: Dictionary = route.state.duplicate(true)
	net.operation = "tutorial"
	net.compact = false
	net.present(original,[],false,false)
	var lesson: String = guided.hint(original,false)
	check("dodge" in lesson.to_lower() and "Space" in lesson and "Camera field" in lesson,"stationary dodge and first step")
	check(net.captions().side=="","no side pitch before the exercise")
	original.tick = 1
	original.pulse.forecasts = [f]
	net.present(original,[],false,false)
	var words := net.captions()
	words.lesson = guided.hint(original,false)
	hud.present(original,false,false,{},0,"",words,false)
	var visible := ""
	for row in hud.get_children():
		if row.visible: visible += row.text
	check("while moving" in visible and "Warden" in visible,"lesson survives warnings")
	original.nodes.targetId = original.nodes.nodes[0].id
	original.nodes.holdTicks = 30
	net.present(original,[],false,false)
	words = net.captions()
	words.lesson = "Use the vent."
	hud.present(original,false,false,{},0,"",words,false)
	check(hud.get_children().any(func(l):return l.visible and "Suppressing 50%" in l.text),"guided hold remains visible")
	net.operation = "standard"
	net.compact = true
	var late: Dictionary = route.state.duplicate(true)
	late.tick = 9510
	late.contracts.sideTarget.x = late.player.x + 259*256
	late.contracts.sideTarget.z = late.player.z
	net.present(late,[],false,false)
	check("Too far" in net.captions().side and "20 s" in net.captions().side,"warn before consent")
	check(not net.confirm_offer(late) and not net.confirm_offer(late),"no instant distant purchase")
	late.tick += 1
	net.present(late,[],false,false)
	check(net.confirm_offer(late),"acknowledge and accept deliberately")
	late.tick += 300
	late.contracts.sideTarget.x = late.player.x+512
	net.present(late,[],true,false)
	check(net.confirm_offer(late) and "Too far" not in net.captions().side,"nearby works with pad")
	var messages := [{"eventType":"alertDelivered","primaryId":"77","secondaryId":"79","tick":2798,"payload":{"hop":1}},
		{"eventType":"alertDelivered","primaryId":"78","secondaryId":"79","tick":2798,"payload":{"hop":1}}]
	late.tick = 2798
	net.present(late,messages,false,false)
	check("77 + 78 → 79" in net.captions().packet,"group first arrivals")
	late.tick = 2810
	var batch := [{"eventType":"alertDelivered","primaryId":"79","secondaryId":"82","tick":2810,"payload":{"hop":2}}]
	net.present(late,batch,false,false)
	net.present(late,batch,false,false)
	check("77 + 78 → 79" in net.captions().packet,"hold first report")
	check(net.has_method("report_page"),"pause report ledger")
	if net.has_method("report_page"):
		var page: Array = net.call("report_page",0)
		check(page.size()==2 and "79 → 82" in page[0] and "77 + 78" in page[1],"idempotent first and forwarded hops")
		net.present(route.state,[],false,false)
		check(net.call("report_page",0).is_empty(),"clear on new operation")
	check(pin==route.kernel.digest(),"renderer changed authority")
	cues.shutdown()
	await process_frame
	if not failed: print("PASS R4 decisions")
	quit(1 if failed else 0)