extends SceneTree
## U-02. These world-space values come from the approved oracle, independent of the adapter.
func _initialize() -> void:
	check.call_deferred()

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func check() -> void:
	var session = load("res://adapter.gd").new()
	if session.start(OS.get_cmdline_user_args()[0]) != "":
		return fail("Unable to verify oracle")
	if not session.has_method("preview"):
		return fail("Missing oracle-backed warnings")
	var before: String = session.digest()
	var s: Dictionary = session.snapshot()
	var actor := {"attack":"query","pos":Vector2(200,200)}
	for key in {"query":1.05,"receiptMine":0.7875,"fogPulse":4.125,"safetyRationale":4.875}:
		actor.attack = key
		var shape: Dictionary = session.preview(actor,s.pos)
		var r: float = {"query":1.05,"receiptMine":0.7875,"fogPulse":4.125,"safetyRationale":4.875}[key]
		if not is_equal_approx(shape.radius*0.01875,r):
			return fail("Incorrect area " + key)
		if key in ["fogPulse","safetyRationale"]:
			if shape.edge.size() < 60:
				return fail("Incomplete range")
			for vertex in shape.edge:
				if vertex.distance_to(actor.pos)*0.01875 > r+0.02:
					return fail("Extended beyond range")
	actor.attack = "narrowTailoring"
	var lanes: Array = session.preview(actor, Vector2(350,200)).lanes
	print("Three lane ends ",lanes)
	# Legacy millidegrees turn clockwise. The first direction points into positive world Y.
	if lanes.size() != 3:
		return fail("Expected both flanks and centre")
	for i in 3:
		var angle := rad_to_deg((Vector2(lanes[i])-Vector2(200,200)).angle())
		if absf(angle-(12.0-12.0*i)) > 0.03:
			return fail("Unexpected fan bearing")
	actor.radius = 20
	actor.aim = Vector2(260,200)
	actor.attack = "charge"
	for x in [260,440]:
		var trail: Array = session.preview(actor,Vector2(x,200)).path
		if not trail.back().is_equal_approx(Vector2(320,200)):
			return fail("Charge must stop at the fixed distance regardless of target")
	actor.attack = "dash"
	if absf(session.preview(actor,s.pos).path.back().x-344.0)>0.05:
		return fail("Dash range differs from pinned timeline")
	actor.attack = "sutroBolt"
	actor.pos = Vector2(260,512)
	if session.preview(actor,Vector2(0,512)).lanes[0].x < 125.0:
		return fail("Unclipped warning behind cover")
	if session.digest() != before:
		return fail("Warning query changed the kernel")
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.position = Vector3(15,25,8)
	eye.look_at(Vector3(8,0,-6))
	var hud = load("res://overlay.gd").new()
	root.add_child(hud)
	s.tick = 8
	s.lethal = true
	var damage := [{"type":"playerDamaged","tick":8,"origin":s.pos+Vector2(80,0),"amount":5,"damageKind":"contact"},
		{"type":"playerDamaged","tick":8,"origin":s.pos-Vector2(80,0),"amount":7,"damageKind":"projectile"},
		{"type":"projectileHit","tick":8,"pos":Vector2(10,12)},
		{"type":"projectileMissed","tick":8,"reason":"cover","pos":Vector2(12,18)}]
	hud.present(s,eye,"running",damage)
	await process_frame
	for expected in ["12 HP","CONTACT","PROJECTILE"]:
		if not hud.get_node("Damage").text.contains(expected):
			return fail("Missing simultaneous hit attribution")
	if hud.impact_positions() != [Vector2(10,12),Vector2(12,18)] or hud.hit_origins().size() != 2:
		return fail("Dropped impact from between frames")
	s.hp = 0
	hud.present(s,eye,"failure")
	if not hud.get_node("Damage").visible or not hud.get_node("Damage").text.contains("12 HP   /   CONTACT + PROJECTILE"):
		return fail("Terminal card lost the sources of the last tick")
	if hud.get_node("Damage").z_index <= 0:
		return fail("Failure card covers the damage summary")
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		if not args[1].is_absolute_path() or FileAccess.file_exists(args[1]) or DisplayServer.get_name() == "headless":
			return fail("Use a fresh absolute failure capture path and a GPU")
		root.content_scale_size = Vector2i(1280,720)
		hud.present(s,eye,"failure")
		for draw in 5:
			await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[1]) != OK:
			return fail("Failed to capture the synthetic damage fixture")
	s.tick += 44
	hud.present(s,eye,"running")
	if hud.get_node("Damage").visible or not hud.impact_positions().is_empty():
		return fail("Stale damage cues")
	print("PASS warnings and retained events")
	quit(0)
