extends SceneTree
## R3-Boss · A05 A09 A14. Inspect actual visible vertices at the game camera.
var failures := 0

func expect(ok: bool, reason: String):
	if not ok:
		failures += 1
		printerr("FAIL ", reason)

func _initialize():
	check.call_deferred()

# Project into camera-right, camera-up and world height in metres.
func bounds(joint: Node3D) -> AABB:
	var box := AABB()
	var fresh := true
	var right := Vector3(2,0,-1).normalized()
	var up := Vector3(-1,sqrt(5.0),-2).normalized()
	for part: MeshInstance3D in joint.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree():
			continue
		for v in part.mesh.get_faces():
			var p: Vector3 = part.global_transform * v
			var projected := Vector3(right.dot(p),up.dot(p),p.y)
			if fresh:
				box = AABB(projected,Vector3.ZERO)
				fresh = false
			else:
				box = box.expand(projected)
	return box

func check():
	var bell := preload("res://daemon_view.gd").new()
	root.add_child(bell)
	var state := {"tick":100,"daemon":{"phase":3,"transitionUntil":0,"vulnerableUntil":0,
		"forecast":{},"relayOpen":false,"hold":0}}
	var before := state.duplicate(true)
	bell.present(state,true)
	var profile := bounds(bell)
	print("Bell at 45 degrees ",profile)
	expect(profile.end.z >= 2.53 and profile.size.x > 2.72 and profile.size.y >= 2.35,
		"Bell and seal unit read above the 1.95 m Courier")
	expect(profile.position.z > 0.0, "Bell clears the floor")
	expect(state == before,"Bell projection is read-only")
	check_cutoff(bell)
	check_clearance(bell)
	check_court()
	if not failures:
		print("PASS Civic boss silhouettes")
	quit(int(failures > 0))

func check_cutoff(bell: Node3D):
	var state := {"tick":270,"daemon":{"phase":2,"transitionUntil":0,"vulnerableUntil":0,
		"forecast":{"shape":"ring","dueTick":300},"relayOpen":true,"hold":0}}
	bell.present(state,true)
	var raised := bounds(bell).end.y
	state.tick += 1
	bell.present(state,true)
	expect(bounds(bell).end.y < raised-0.10,"lower the key at first missed hold tick")
	state.daemon.hold = 1
	bell.present(state,true)
	expect(is_equal_approx(bounds(bell).end.y,raised),"continue an existing hold through the cutoff")
	state.daemon.relayOpen = false
	bell.present(state,true)
	expect(bounds(bell).end.y < raised-0.10,"retire a spent interrupt")

func check_clearance(bell: Node3D):
	var frame := {"tick":0,"daemon":{"phase":3,"transitionUntil":0,"vulnerableUntil":0,"ready":0,
		"forecast":{},"relayOpen":false,"hold":0}}
	var lowest := 10.0
	for tick in range(0,361,6):
		frame.tick = tick
		bell.rotation.y = tick*0.1
		bell.present(frame,false)
		lowest = minf(lowest, bounds(bell).position.z)
		frame.daemon.vulnerableUntil = tick+120
		frame.daemon.ready = tick+120
		bell.present(frame,false)
		lowest = minf(lowest, bounds(bell).position.z)
		frame.daemon.vulnerableUntil = 0
		frame.daemon.ready = 0
	expect(lowest > 0.0,"animated gyros stay above the floor, lowest %f" % lowest)

func check_court():
	var court := preload("res://moderate_view.gd").new()
	root.add_child(court)
	var frame := {"tick":100,"moderate":{"phase":3,"policy":"","transitionUntil":0,"vulnerableFrom":0,
		"vulnerableUntil":0,"forecast":{}}}
	var before := frame.duplicate(true)
	court.present(frame,true)
	var profile := bounds(court)
	print("Court at 45 degrees ",profile)
	expect(profile.end.z >= 3.05 and profile.size.x > 4.5 and profile.size.y >= 3.20,
		"commissioner and scales project as one monumental silhouette")
	expect(frame == before,"Court presentation is read-only")
	for policy in ["safety","liberties"]:
		frame.moderate.merge({"phase":2,"nextPolicy":policy,"changeTick":160},true)
		court.present(frame,true)
		var paper := bounds(court.pans[0])
		var lenses := bounds(court.pans[1])
		var drop := paper.position.y-lenses.position.y
		expect((drop if policy=="safety" else -drop) > 0.72,"visible policy weight at 45 degrees")
		expect(paper.end.x < -1.0 and lenses.position.x > 1.0,"negative space around each pan")
		expect(paper.position.z>0.3 and lenses.position.z>0.3,"hanging pans clear the plaza")
	# The two line attacks have the same shape on the ground. For an
	# immobile viewer the emitter must distinguish them from a disk and
	# from each other without a color change or moving pose.
	frame.moderate.merge({"phase":1,"nextPolicy":"","changeTick":0},true)
	var spans := []
	for move in ["charge","volley","disk"]:
		frame.moderate.forecast = {"shape":"disk" if move=="disk" else "line","charge":move=="charge","dueTick":160}
		court.present(frame,true)
		var span: float = court.shutters[0].global_position.distance_to(court.shutters[1].global_position)
		for prior in spans:
			expect(absf(prior-span)>0.2,"reduced emitter spacing identifies "+move)
		spans.append(span)
		frame.tick = 159
		court.present(frame,true)
		expect(is_equal_approx(span,court.shutters[0].global_position.distance_to(court.shutters[1].global_position)),
			"no decorative movement during a reduced warning")
		frame.tick = 100
	# At the two side bearings the presenter's wind-up leans across the
	# entire screen-right axis. Check the full phase-one charge warning.
	frame.moderate.forecast = {"shape":"line","charge":true,"dueTick":160}
	var clearance := INF
	for heading in [atan2(7,14)+PI/2,atan2(7,14)-PI/2]:
		court.rotation.y = heading
		for tick in range(100,160):
			frame.tick = tick
			court.present(frame,false)
			clearance = minf(clearance,minf(-bounds(court.pans[0]).end.x,bounds(court.pans[1]).position.x))
	expect(clearance>0.75,"pan clearance during side-on windup %f" % clearance)
	print("Court minimum side-on clearance ", clearance)
