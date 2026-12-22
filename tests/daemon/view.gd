extends SceneTree
## U-12 A03/A05/A09. Read the same route markers and captions as the HUD.
var failed := false
var net := preload("res://signals.gd").new()
var overlay := preload("res://overlay.gd").new()

func _initialize():
	call_deferred("_test")

func check(ok: bool, why: String):
	if not ok:
		print("FAIL ",why)
		failed = true

func _test():
	var route := preload("res://route.gd").new()
	check(route.contracts("20261212","chorus","assist"),"practice")
	var slots := {}
	for slot in route.world.recipe.slots:
		slots[slot.kind] = slot
	var frame := route.state
	frame.contracts.merge({"core":"done","target":{},"side":""},true)
	frame.player.surface = slots.daemon.surface
	frame.daemon = {"status":"waiting","target":slots.daemon,"relay":slots.daemon}
	overlay.layout = route.world.recipe
	overlay.set_view(frame,"",false,false,false)
	net.present(frame,[],false,false)
	check(overlay.contract_goal() == slots.daemon,"route to Daemon")
	check("5 m" in net.captions().checkpoint,"entry distance")
	frame.tick = 180
	frame.player.merge({"x":slots.daemon.x,"y":slots.daemon.y,"z":slots.daemon.z},true)
	frame.daemon.merge({"status":"active","phase":1,"transitionUntil":270,"ready":300,
		"vulnerableUntil":0,"hp":455,"maxHp":650,"relayOpen":false,"hold":0},true)
	var before := frame.duplicate(true)
	var text := net.captions()
	check("Phase 1" in text.target and "455/650" in text.target,"first phase health")
	check("Phase 2" in text.checkpoint and "1.5 s" in text.checkpoint,"warn before changing phase")
	check(overlay.contract_goal().is_empty(),"no stale approach marker during combat")
	check(frame == before,"read-only cues")
	frame.tick = 270
	frame.daemon.merge({"phase":2,"relayOpen":true,"hold":15},true)
	net.present(frame,[],true,false)
	text = net.captions()
	check("Phase 2" in text.target and "50%" in text.action and "Hold RB" in text.action,"controller hold")
	check(overlay.contract_goal().get("kind") == "relay","open relay marker")
	frame.daemon.hold = 0
	frame.player.x += 513
	net.present(frame,[],false,false)
	check("2 m" in net.captions().action and "Hold E" not in net.captions().action,"outside relay")
	frame.player.x -= 1
	check("Hold E" in net.captions().action,"on boundary")
	var ring := {"surface":frame.player.surface,"x":frame.player.x-256,"z":frame.player.z,
		"innerRadius":256,"radius":1024,"dueTick":300}
	frame.daemon.forecast = ring
	check("Hold E" in net.captions().action,"last possible start")
	frame.tick = 271
	check("Hold E" not in net.captions().action and "center" in net.captions().action,"too late, inner edge")
	check(overlay.contract_goal().is_empty(),"no expired relay marker")
	frame.daemon.hold = 1
	check("Hold E" in net.captions().action and overlay.contract_goal().kind=="relay","partial channel counts")
	frame.daemon.hold = 0
	ring.x = frame.player.x-1024
	check("outward" in net.captions().action,"outer edge")
	ring.x -= 1
	check("Outside" in net.captions().action,"beyond outer edge")
	ring.x = frame.player.x-255
	check("Inside" in net.captions().action,"inside clear center")
	frame.tick = 299
	frame.daemon.hold = 29
	check("Hold E" in net.captions().action,"final tick interrupt")
	frame.daemon.hold = 0
	frame.daemon.forecast = {}
	frame.tick = 270
	frame.daemon.merge({"phase":3,"relayOpen":false,"vulnerableUntil":390},true)
	check("Vulnerable" in net.captions().checkpoint and "2.0 s" in net.captions().checkpoint,"vulnerability")
	frame.tick = 390
	check("Vulnerable" not in net.captions().checkpoint,"window over")
	frame.daemon.merge({"status":"defeated","target":slots.moderate},true)
	frame.gates.append("daemon")
	check("Court" in net.captions().checkpoint and overlay.contract_goal().kind == "ramp","Court unlocked")
	frame.player.surface = slots.moderate.surface
	check(overlay.contract_goal() == slots.moderate,"Court destination")
	frame.contracts.merge({"side":"token","sideState":"active","sideTarget":slots.token,"remaining":60},true)
	frame.player.surface = slots.token.surface
	check(overlay.contract_goal() == slots.token and "Token" in net.captions().side,"keep accepted side guidance")
	# Check visible geometry without relying on names or the mesh hierarchy.
	var bell: Node3D = preload("res://daemon_view.gd").new()
	root.add_child(bell)
	bell.position = Vector3(72,4,0)
	var active := {"tick":300,"daemon":{"status":"active","phase":1,"transitionUntil":0,"vulnerableUntil":0}}
	bell.present(active,false)
	var pose := geometry(bell)
	active.tick += 30
	bell.present(active,false)
	check(not pose.is_empty() and pose != geometry(bell),"animated silhouette")
	bell.present(active,true)
	pose = geometry(bell)
	active.tick += 30
	bell.present(active,true)
	check(pose == geometry(bell),"static reduced motion")
	for phase in [2,3]:
		active.daemon.phase = phase
		bell.present(active,true)
		check(pose != geometry(bell),"visible phase change without motion or color")
		pose = geometry(bell)
	check(bell.position == Vector3(72,4,0),"ground anchor")
	toll(bell)
	kernel_toll()
	net.free()
	overlay.free()
	if not failed:
		print("PASS Daemon presentation")
	quit(int(failed))

func geometry(model: Node3D) -> Array:
	var pose := []
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if mesh.is_visible_in_tree() and mesh.mesh:
			pose.append(mesh.global_transform)
	return pose

func triangles(model: Node3D) -> int:
	var total := 0
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh:
			total += mesh.mesh.get_faces().size()/3
	return total

func fresh_bell() -> Node3D:
	var view: Node3D = preload("res://daemon_view.gd").new()
	root.add_child(view)
	return view

# Toll telegraph: within budget, anticipation depends only on the forecast, and the slam plays only for a
# resolution the snapshot or the kernel events confirm.
func toll(bell: Node3D):
	check(triangles(bell) == 1380 and triangles(bell) <= 2500,"Daemon stays at 1,380 triangles: "+str(triangles(bell)))
	var ring := {"shape":"ring","dueTick":400,"x":0,"z":0,"innerRadius":256,"radius":1536}
	var state := {"tick":370,"daemon":{"status":"active","phase":2,"transitionUntil":0,"vulnerableUntil":0,"ready":340,"forecast":ring}}
	var seen := fresh_bell()
	for t in [341,355,399,360]:
		state.tick = t
		seen.present(state,false)
	state.tick = 370
	seen.present(state,false)
	var direct := fresh_bell()
	direct.present(state,false)
	check(geometry(seen) == geometry(direct),"toll anticipation depends only on the forecast")
	# Resolved on the due tick (phase 2: no recovery window opens) slams the bell.
	var resolved := fresh_bell()
	state.tick = 399
	resolved.present(state,false)
	state.tick = 400
	state.daemon.merge({"forecast":{},"ready":520},true)
	resolved.present(state,false)
	check(resolved.bell.scale.y < 0.95,"a resolved toll slams on its due tick")
	# Interrupted on the due tick: daemon.gd checks the relay first and opens the vulnerable window instead.
	var cut := fresh_bell()
	state.tick = 399
	state.daemon.merge({"forecast":ring,"ready":340,"vulnerableUntil":0},true)
	cut.present(state,false)
	state.tick = 400
	state.daemon.merge({"forecast":{},"ready":520,"vulnerableUntil":521},true)
	cut.present(state,false)
	check(cut.bell.scale.y > 0.999,"a toll interrupted on its due tick does not slam")
	# With kernel events, the event decides even where the snapshot is ambiguous (phase three).
	for interrupted in [true,false]:
		var wired := fresh_bell()
		state.tick = 399
		state.daemon.merge({"phase":3,"forecast":ring,"ready":340,"vulnerableUntil":0},true)
		wired.consume([])
		wired.present(state,false)
		state.tick = 400
		state.daemon.merge({"forecast":{},"ready":520,"vulnerableUntil":521},true)
		var fact := {"kind":"vulnerable","until":521,"reason":"interrupt"} if interrupted else {"kind":"resolved","hit":false}
		wired.consume([{"tick":400,"eventType":"daemonVulnerable" if interrupted else "daemonResolved","primaryId":"77","payload":{"sourceId":"77","fact":fact}}])
		wired.present(state,false)
		check((wired.bell.scale.y > 0.999) == interrupted,"kernel events decide the phase-three slam: interrupted="+str(interrupted))
	# Unwired phase three fallback (what main.gd runs until consume is wired):
	# (a) an aborted interact tap (hold=1 at due-29, released to hold=0 before due) must NOT suppress a real slam;
	var aborted := fresh_bell()
	state.tick = 371
	state.daemon.merge({"phase":3,"forecast":ring,"ready":340,"vulnerableUntil":0,"hold":1},true)
	aborted.present(state,false)
	state.tick = 372
	state.daemon.merge({"hold":0},true)
	aborted.present(state,false)
	state.tick = 399
	aborted.present(state,false)
	state.tick = 400
	state.daemon.merge({"forecast":{},"ready":520,"vulnerableUntil":521,"hold":0},true)
	aborted.present(state,false)
	check(aborted.bell.scale.y < 0.95,"unwired phase-three toll still slams after an aborted relay tap")
	# (b) a completed relay hold (hold=29 at due-1, cleared at due) interrupts the toll and must NOT slam.
	var disrupted := fresh_bell()
	state.tick = 399
	state.daemon.merge({"phase":3,"forecast":ring,"ready":340,"vulnerableUntil":0,"hold":29},true)
	disrupted.present(state,false)
	state.tick = 400
	state.daemon.merge({"forecast":{},"ready":520,"vulnerableUntil":521,"hold":0},true)
	disrupted.present(state,false)
	check(disrupted.bell.scale.y > 0.999,"unwired phase-three toll interrupted by completed hold does not slam")

# The same outcomes from the real kernel model, so the view's recovery timers follow daemon.gd. The phase is
# seeded; a fight reaches it through hits and a transition.
func kernel_toll():
	var actor := {"id":"77","x":0,"y":0,"z":0,"surface":"plaza"}
	var player := {"x":256,"y":0,"z":0,"surface":"plaza"}
	for interrupted in [false,true]:
		var model: RefCounted = load("res://daemon.gd").new()
		model.reset("normal")
		model._state.phase = 2 if interrupted else 1
		var events := []
		model.step(100,player,actor,false,events)
		var view := fresh_bell()
		var due: int = model.snapshot().forecast.dueTick
		for t in range(100,due):
			view.present({"tick":t,"daemon":model.snapshot()},false)
		# daemon.gd checks the relay before the due tick: an interruption on the due tick wins.
		model.step(due,player,actor,interrupted,events)
		view.present({"tick":due,"daemon":model.snapshot()},false)
		check((view.bell.scale.y > 0.999) == interrupted,"kernel toll: slam only when resolved, interrupted="+str(interrupted))
