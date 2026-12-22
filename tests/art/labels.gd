extends SceneTree
## #25 U-16 A03 A05 A14. Check combat geometry independently of raster quality.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
var failed := false

func _initialize():
	call_deferred("_test")

func check(ok: bool, reason: String):
	if not ok:
		print("FAIL ",reason)
		failed = true

func _test():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 43
	camera.position = SHIPPED_VIEW
	camera.look_at(Vector3.ZERO)
	var overlay := preload("res://overlay.gd").new()
	root.add_child(overlay)
	var boss := {"id":"262","kind":"algorithmicModerate","x":-256,"y":0,"z":512,"hp":189}
	var frame := {"tick":20,"player":{"id":"1","x":0,"y":0,"z":0,"surface":"court"},
		"pulse":{"enemies":[boss],"forecasts":[]}}
	overlay.consume([{"eventType":"damage","tick":20,"primaryId":"1","secondaryId":"262",
		"payload":{"amount":18,"sync":false}}],frame)
	overlay.set_view(frame,"",false,false,false)
	var plate := Rect2(camera.unproject_position(Vector3(-1,3.9,2))-Vector2(81,42),Vector2(162,43))
	for reduced in [false,true]:
		overlay.reduced = reduced
		for tick in [20,37]:
			frame.tick = tick
			var hit: Dictionary = overlay.hit_labels(camera)[0]
			check(hit.text=="−18" and hit.has("bounds") and hit.bounds.has_area()
				and not hit.bounds.intersects(plate.grow(4)),"Moderate impact obscures health")
	overlay.consume([{"eventType":"damage","tick":37,"primaryId":"1","secondaryId":"262",
		"payload":{"amount":0,"sync":false}}],frame)
	check(overlay.hit_labels(camera)[0].text=="BLOCKED","Blocked hits need a word, not a negative zero")
	# Court motion, after the boss charges through the centre towards the HUD.
	var original := boss.duplicate()
	for z in range(-4,-10,-1):
		boss.x = -5*256
		boss.z = z*256
		var marker: Rect2 = overlay.standard_tags(camera,frame)[boss.id]
		var feet := camera.unproject_position(Vector3(-5,0,z))
		check(marker.position.y>=overlay.STANDARD_TAG_FLOOR and not marker.grow(70).has_point(feet),"Court label under HUD or on actor")
	boss.merge(original,true)
	# A03. The locked Relay has both a leader and a projected 2 m circle.
	var relay := {"id":"88","kind":"relay","surface":"court","x":0,"y":0,"z":512}
	frame.nodes = {"nodes":[relay],"targetId":"88"}
	var attack := {"x":0,"y":0,"z":0,"radius":256,"shape":"disk","damage":14,"hitTick":97}
	frame.pulse.forecasts = [attack]
	if not overlay.has_method("warning_panels"):
		check(false,"missing warning geometry")
	else:
		for depth in [512,1024]:
			relay.z = depth
			var at := camera.unproject_position(Vector3(0,0,depth/256.0))
			var center := overlay.standard_node_center(at,true)
			var caption := Rect2(center-Vector2(103,24),Vector2(206,49))
			var before := frame.duplicate(true)
			var panels: Array = overlay.warning_panels(camera,frame)
			check(panels.size()==1 and panels[0].size==Vector2(304,43),"one full warning")
			var panel: Rect2 = panels[0]
			check(overlay.STANDARD_FIELD.encloses(panel) and not panel.intersects(caption.grow(4)),
				"warning overlaps Relay or HUD")
			check(not panel.grow(4).intersects(Rect2(at,Vector2.ZERO).expand(center)),"Relay leader crosses warning")
			for point in overlay.forecast_polygon(camera,{"x":0,"y":0,"z":depth,"radius":512}):
				check(not panel.grow(4).has_point(point),"Relay ring crosses warning")
			check(frame==before,"projection mutated snapshot")
	# A clustered pack must leave the courier visible at either text size.
	var crowd := frame.duplicate(true)
	crowd.pulse.enemies = []
	for i in 6:
		crowd.pulse.enemies.append({"id":str(i),"kind":"relayWarden","x":i*8,"y":0,"z":0,"hp":1})
	for big in [false,true]:
		if big and not overlay.has_method("large_tags"):
			check(false,"missing enlarged placement")
			continue
		var plates: Dictionary = overlay.large_tags(camera,crowd) if big else overlay.standard_tags(camera,crowd)
		# The courier at the 45 degree view (65 px tall, 49.6 px at 58 degrees).
		var occupied := [Rect2(894,429,132,169)]
		check(plates.size()==6,"crowd labels lost")
		for rect in plates.values():
			for zone in occupied:
				check(not rect.grow(3).intersects(zone),"crowd obscures player or other label")
			occupied.append(rect)
	overlay.clear_feedback()
	overlay.enlarged = true
	overlay.set_view(crowd,"",false,false,false)
	overlay.consume([{"eventType":"damage","tick":crowd.tick,"primaryId":"1","secondaryId":"0",
		"payload":{"amount":19,"sync":true}}],crowd)
	var hit_rows := overlay.hit_labels(camera)
	check(hit_rows.size()==1,"enlarged impact missing")
	if hit_rows:
		check(not hit_rows[0].bounds.intersects(Rect2(881,421,158,198)),"impact covers courier")
		for plate_rect in overlay.large_tags(camera,crowd).values():
			check(not hit_rows[0].bounds.intersects(plate_rect),"impact covers plate")
	# Todo 14: red-before-green regressions — defeated-actor floating damage numeral must clear
	# both (a) a visible CAM/RELAY plate and (b) an off-screen nearest_guide (RELAY 73).
	var raw_hit_bounds := func(pt: Vector3, text: String) -> Rect2:
		var a := camera.unproject_position(pt + Vector3.UP * 2.3)
		var ext: Vector2 = overlay.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		var t := maxf(overlay.STANDARD_TAG_FLOOR, a.y - 42.0)
		var base: float = t - 8.0 - overlay.bold.get_descent(26)
		return Rect2(Vector2(a.x - ext.x / 2.0, base - overlay.bold.get_ascent(26)), ext)
	var world_for_screen_head := func(screen_pt: Vector2) -> Vector3:
		var ro := camera.project_ray_origin(screen_pt)
		var rd := camera.project_ray_normal(screen_pt)
		var hit := ro + rd * ((2.3 - ro.y) / rd.y)
		return Vector3(hit.x, 0.0, hit.z)

	# (a) Visible CAM 72 plate overlap -> raw numeral collides, hit_labels() clears it.
	overlay.clear_feedback()
	overlay.enlarged = false
	overlay.reduced = true
	var vis_cam := {"id":"72","kind":"camera","status":"active","surface":"street","x":0,"y":0,"z":512}
	var vis_at := camera.unproject_position(Vector3(0,0,2))
	var vis_nc: Vector2 = overlay.standard_node_center(vis_at,false)
	var vis_plate := Rect2(vis_nc-Vector2(103,24),Vector2(206,49))
	var pt_plate: Vector3 = world_for_screen_head.call(vis_plate.get_center() + Vector2(0, 62))
	var raw_plate_box: Rect2 = raw_hit_bounds.call(pt_plate, "−9")
	check(raw_plate_box.intersects(vis_plate),"test setup: raw numeral must intersect visible CAM plate")
	var plate_frame := {
		"tick":702,
		"player":{"id":"1","x":0,"y":0,"z":0,"surface":"street"},
		"nodes":{"nodes":[vis_cam],"targetId":""},
		"pulse":{"enemies":[{"id":"91","kind":"victorianVendor","x":roundi(pt_plate.x*256),"y":0,"z":roundi(pt_plate.z*256),"hp":9}],"forecasts":[]},
	}
	overlay.consume([{"eventType":"damage","tick":702,"primaryId":"1","secondaryId":"91",
		"payload":{"amount":9,"sync":false}}],plate_frame)
	plate_frame.pulse.enemies = []
	overlay.set_view(plate_frame,"",false,false,false)
	var plate_hits := overlay.hit_labels(camera)
	check(plate_hits.size()==1,"defeated plate hit missing")
	if plate_hits:
		check(not plate_hits[0].bounds.intersects(vis_plate),"defeated numeral overlaps visible CAM/RELAY plate")

	# (b) Off-screen nearest active RELAY 73 guide overlap (no closer visible active node) -> raw collides, hit_labels() clears it.
	overlay.clear_feedback()
	var off_relay := {"id":"73","kind":"relay","status":"active","surface":"street","x":0,"y":0,"z":7680}
	var guide_frame := {
		"tick":702,
		"player":{"id":"1","x":0,"y":0,"z":0,"surface":"street"},
		"nodes":{"nodes":[off_relay],"targetId":""},
		"pulse":{"enemies":[],"forecasts":[]},
	}
	var expected_guide: Dictionary = overlay.standard_guide(camera,guide_frame,Vector3(0,0,30),"RELAY 73")
	check(expected_guide.has("bounds"),"test setup: expected RELAY 73 guide bounds")
	if expected_guide.has("bounds"):
		var g_rect: Rect2 = expected_guide.bounds
		var pt_guide: Vector3 = world_for_screen_head.call(g_rect.get_center() + Vector2(0, 62))
		var raw_guide_box: Rect2 = raw_hit_bounds.call(pt_guide, "−9")
		check(raw_guide_box.intersects(g_rect),"test setup: raw numeral must intersect RELAY 73 guide")
		var before_guide := guide_frame.duplicate(true)
		before_guide.pulse.enemies = [{"id":"92","kind":"victorianVendor","x":roundi(pt_guide.x*256),"y":0,"z":roundi(pt_guide.z*256),"hp":9}]
		overlay.consume([{"eventType":"damage","tick":702,"primaryId":"1","secondaryId":"92",
			"payload":{"amount":9,"sync":false}}],before_guide)
		overlay.set_view(guide_frame,"",false,false,false)
		var guide_hits := overlay.hit_labels(camera)
		check(guide_hits.size()==1,"defeated guide hit missing")
		if guide_hits:
			check(not guide_hits[0].bounds.intersects(g_rect),"defeated numeral overlaps RELAY 73 guide")

	# Choice/picker/terminal modal gating: suppress world markers/guides and CHOOSE caption behind full-width modals.
	var modal_frame := {
		"tick":391,
		"terminal":"",
		"player":{"id":"1","x":0,"y":0,"z":0,"surface":"street"},
		"pulse":{"enemies":[],"forecasts":[]},
		"build":{"pending":"specialization","options":["longFade","slipstream"]},
	}
	overlay.set_view(modal_frame,"",false,false,false)
	overlay.caption = "CHOOSE"
	overlay.selection = {}
	check(overlay.has_method("_draws_world_markers") and overlay.has_method("_draws_caption"),
		"overlay exposes modal draw predicates")
	if overlay.has_method("_draws_world_markers") and overlay.has_method("_draws_caption"):
		check(not overlay._draws_world_markers(),"pending choice modal suppresses world markers/guides")
		check(not overlay._draws_caption(),"pending choice modal suppresses CHOOSE caption strip")
		overlay.set_view(modal_frame,"",true,false,false)
		check(overlay._draws_world_markers(),"pause modal keeps world markers visible")
		check(not overlay._draws_caption(),"pause modal hides caption")
		modal_frame.build.pending = ""
		overlay.set_view(modal_frame,"",false,false,false)
		check(overlay._draws_world_markers(),"live play draws world markers")
		check(overlay._draws_caption(),"live play draws caption")
		overlay.selection = {"mode":"quick","kit":0,"difficulty":1}
		check(not overlay._draws_world_markers(),"setup picker suppresses world markers")
		check(not overlay._draws_caption(),"setup picker suppresses caption")
		overlay.selection = {}
		modal_frame.terminal = "extracted"
		overlay.set_view(modal_frame,"",false,false,false)
		check(not overlay._draws_world_markers(),"terminal modal suppresses world markers")
		check(not overlay._draws_caption(),"terminal modal suppresses caption")
	overlay.free()
	if not failed:
		print("PASS combat labels")
	quit(int(failed))
