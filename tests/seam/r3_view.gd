extends SceneTree
## R3-View, A02–05 A09–10 A14. HUD layout on the opt-in route.
const Info := preload("res://overlay.gd")
const Signals := preload("res://signals.gd")
var bad := false

func _initialize():
	run.call_deferred()

func check(ok: bool, why: String):
	if not ok:
		print("FAIL ",why)
		bad = true

func run():
	var route := preload("res://route.gd").new()
	check(route.operation("standard","20261212","civicPulse","normal",false,true),"route")
	var before: String = route.kernel.digest()
	var snapshot: Dictionary = route.state.duplicate(true)
	var hud := preload("res://large.gd").new()
	var net := Signals.new()
	var view := Info.new()
	var cam := Camera3D.new()
	root.add_child(hud)
	var lanes := PackedVector2Array([Vector2(700,1100),Vector2(700,500),Vector2(1400,1100),Vector2(1400,500)])
	var dock := hud.street_dock(970,510,lanes)
	check(dock.y==0 and (dock.x+510<700 or (dock.x>700 and dock.x+510<1400)), "two simultaneous lines")
	check(hud.street_dock(970,848,lanes).y==1,"full-width conflict requires reflow")
	root.add_child(net)
	root.add_child(cam)
	cam.fov = 43
	var feet := Info._point(snapshot.player)
	cam.position = feet+preload("res://main.gd").VIEW
	cam.look_at(feet)
	net.compact = true
	snapshot.tick = 3423
	var attack := {"id":"44","kind":"interceptorDrone","sourceId":"199","shape":"line",
		"originX":snapshot.player.x,"originZ":snapshot.player.z-8000,"y":snapshot.player.y,
		"hitTick":3453,"damage":9,"projectile":true}
	snapshot.pulse.forecasts = [attack]
	net.present(snapshot,[{"tick":3423,"eventType":"syncGranted","payload":{"kind":"evasion"}}],false,false)
	var prompt := net.captions()
	hud.present(snapshot,false,false,{},0,"LINE UP",prompt,false)
	var words := ""
	var rects := []
	var area := 0.0
	for l in hud.get_children():
		if not l.visible: continue
		var rect: Rect2 = l.get_global_rect()
		for other: Rect2 in rects:
			check(not other.intersects(rect),"overlap "+l.text)
		check(Rect2(0,0,1920,1080).encloses(rect) and l.get_theme_font_size("font_size")>=36,"bounds "+l.text)
		check(not rect.has_point(Vector2(858,296)) and not rect.has_point(Vector2(1482,269)), "protected sightline "+l.text)
		area += rect.get_area()
		rects.append(rect)
		words += l.text+" "
	check(area<1920*1080*0.4,"compact combat layout")
	check("Drone" in words and "0.50 s" in words and "LINE UP" in words and "Cache" in words,"essential information")
	check("Dodge" in words and "Sync" in words and "evade" in words.to_lower(),"earned Sync")
	check(view.has_method("origin_marker"),"missing edge indicator")
	if view.has_method("origin_marker"):
		var cue: Dictionary = view.call("origin_marker",cam,attack,true)
		check(cue.has("at") and Rect2(0,200,1920,560).has_point(cue.at),"on-screen source bearing")
		if cue.has("at"):
			for rect: Rect2 in rects:
				check(not rect.has_point(cue.at),"bearing clear of HUD")
	check(view.has_method("hold_rim"),"project hold onto the pad")
	if view.has_method("hold_rim"):
		var pad := {"x":snapshot.player.x,"z":snapshot.player.z,"y":snapshot.player.y,"radius":512,"required":300}
		var rim: PackedVector2Array = view.call("hold_rim",cam,pad,150)
		var edge := cam.unproject_position(feet+Vector3(0,0,-2))
		var far_edge := cam.unproject_position(feet+Vector3(0,0,2))
		check(rim.size()>=32 and rim[0].distance_to(edge)<0.01 and rim[-1].distance_to(far_edge)<0.01,"half hold")
		check(view.call("hold_rim",cam,pad,0).is_empty(),"reset hold")
		var last: PackedVector2Array = view.call("hold_rim",cam,pad,299)
		check(last[-1].distance_to(edge)>0.1,"299 is not full")
	snapshot.tick += 1
	net.present(snapshot,[{"tick":3424,"eventType":"syncSpent","payload":{"id":"2"}}],false,false)
	check("spent" in net.captions().get("payoff","").to_lower(),"Sync spent")
	snapshot.build.branch = "signalJammer"
	snapshot.build.specialization = "shortMemory"
	snapshot.build.perks = ["kineticCadence","tacticalReserve","fieldDiscipline","quickRecovery"]
	snapshot.pulse.guardedUntil = snapshot.tick+20
	snapshot.contact.jammer = {"attenuated":551}
	for on_attack in [true,false]:
		if not on_attack: snapshot.pulse.forecasts = []
		net.present(snapshot,[],false,false)
		hud.present(snapshot,false,false,{},0,"LINE UP",net.captions(),true)
		words = ""
		for l in hud.get_children():
			if not l.visible: continue
			check(Rect2(0,0,1920,1080).encloses(l.get_global_rect()),"perk row overflow "+l.text)
			words += l.text
		check("Guard" in words,"Guard survives Jammer")
		if not on_attack:
			check("Quick Recovery" in words and "Short Memory" in words,"quiet build summary")
	check(before==route.kernel.digest(),"read-only")
	var pair := {"x0":-256,"x1":512,"z0":-768,"z1":768}
	check(view.has_method("sight_hatch"),"contact directions missing")
	if view.has_method("sight_hatch"):
		for flip in [false,true]:
			var lines: PackedVector2Array = view.call("sight_hatch",pair,flip)
			check(lines.size()>=4,"overlap needs two independent patterns")
			for j in range(0,lines.size(),2):
				var diff := lines[j+1]-lines[j]
				check(diff.y>0 and signf(diff.x)==(-1.0 if flip else 1.0),"opposed hatch")
				for point in [lines[j],lines[j+1]]:
					check(-256<=point.x and point.x<=512 and -768<=point.y and point.y<=768,"clip hatch")
	view.consume([{"tick":3,"eventType":"alertDelivered","primaryId":"71","secondaryId":"73","payload":{}},
		{"tick":3,"eventType":"alertDropped","primaryId":"72","secondaryId":"71","payload":{}}],{"tick":2})
	check(view.has_method("delivery_marker"),"recipient signal")
	if view.has_method("delivery_marker"):
		check(view.call("delivery_marker",3)=="73" and view.call("delivery_marker",70)=="","delivery survives a drop then expires")
	view.free()
	hud.free()
	net.free()
	cam.free()
	if not bad: print("PASS R3 sightlines")
	quit(1 if bad else 0)
