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
