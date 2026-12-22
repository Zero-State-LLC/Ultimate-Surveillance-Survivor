extends SceneTree
## R5-Warnings · A02 A05 A07 A09 A10 A14 A15. Read the same truth at either scale.
const View := preload("res://overlay.gd")
var failed := false

func check(ok: bool, what: String):
	if not ok:
		print("FAIL ",what)
		failed = true

func _initialize():
	run.call_deferred()

func run():
	var route := preload("res://route.gd").new()
	check(route.operation("standard","20261212","civicPulse","normal",false,true),"start")
	var s: Dictionary = route.state.duplicate(true)
	var cues := preload("res://spatial.gd").new()
	var net := preload("res://signals.gd").new()
	var hud := preload("res://large.gd").new()
	var cam := Camera3D.new()
	for item in [cam,cues,net,hud]:
		root.add_child(item)
	cues.toggle()
	cam.fov = 43
	var ground := View._point(s.player)
	cam.position = ground+preload("res://main.gd").VIEW
	cam.look_at(ground)
	var arc_zones:Array[Rect2]=[]
	var actor_origin:Vector3=ground+Vector3(-2,0,-2)
	var arc:={"shape":"arc","x":s.player.x,"y":s.player.y,"z":s.player.z,"originX":s.player.x-512,"originZ":s.player.z-512,"radius":512}
	View._guard_extent(cam,arc,arc_zones)
	check(arc_zones[0].has_point(cam.unproject_position(actor_origin+Vector3(-1,0,1))),"arc mask centered at the Informant")
	net.operation = "standard"
	net.compact = true
	net.enlarged = true
	s.tick = 5686
	var p: Dictionary = s.player
	var fog := {"id":"222","kind":"fogAnalyticsCloud","shape":"ring","sourceId":"186",
		"x":p.x+512,"y":p.y,"z":p.z,"originX":p.x+2048,"originZ":p.z,
		"radius":512,"innerRadius":128,"damage":8,"hitTick":5730,"surface":p.surface}
	var bell := fog.duplicate()
	bell.merge({"id":"219","sourceId":"187","kind":"improperSearchDaemon",
		"radius":1024,"innerRadius":256,"damage":16,"hitTick":5687},true)
	s.pulse.forecasts = [fog,bell]
	var batch := [{"eventType":"warning","primaryId":"186","payload":fog,"tick":5686,"ordinal":0},
		{"eventType":"warning","primaryId":"187","payload":bell,"tick":5686,"ordinal":1}]
	var pin := var_to_bytes(s)
	cues.present(s,s,batch)
	var text := cues.caption()
	check(text.begins_with("RING RIGHT") and "Bell" in text and text.find("Fog")>text.find("Bell"),
		"both rings, nearest deadline first, same direction · "+text)
	net.present(s,[],false,false)
	hud.present(s,false,false,{},0,text,net.captions(),false)
	var rows := []
	for item in hud.get_children():
		if item.visible and item.position.y in [69.0,124.0]:
			rows.append(item.text)
	check(rows.size()==2 and "Bell" in rows[0] and "0.02" in rows[0] and "Fog" in rows[1],
		"enlarged warnings before payoff · "+str(rows))
	check(var_to_bytes(s)==pin,"presentation mutated snapshot")
	# Two equal clocks must keep attack identity through redelivery, cancellation and travel.
	cues.reset()
	s.tick = 9697
	var shot := fog.duplicate()
	shot.merge({"id":"99","kind":"sutroSignalWitch","shape":"line","hitTick":9733,
		"endTick":9764,"frontX":p.x+2048,"frontZ":p.z,"projectile":true},true)
	var second := shot.duplicate()
	second.id = "100"
	s.pulse.forecasts = [second,shot]
	var starts := []
	for f in s.pulse.forecasts:
		starts.append({"eventType":"warning","primaryId":"186","payload":f,"tick":s.tick,"ordinal":starts.size()})
	cues.present(s,s,starts)
	check("99" in cues.caption() and cues.caption().find("100")>cues.caption().find("99"),"numeric deadline tie")
	net.present(s,[],false,false)
	hud.present(s,false,false,{},0,cues.caption(),net.captions(),false)
	rows.clear()
	for item in hud.get_children():
		if item.visible and item.position.y in [69.0,124.0]: rows.append(item.text)
	check(rows.size()==2 and "99" in rows[0] and "100" in rows[1],"distinct duplicate rows")
	cues.toggle()
	cues.present(s,s,starts)
	check(cues.find_children("*","AudioStreamPlayer3D",false,false).all(func(v):return not v.playing),"refresh replayed sound")
	s.tick = 9740
	second.hitTick = 9734
	second.endTick = 9742
	var incoming := fog.duplicate()
	incoming.hitTick = 9741
	s.pulse.forecasts = [incoming,shot,second]
	cues.present(s,s,[])
	check(cues.caption().find("100")<cues.caption().find("99"),"shortest remaining flight first")
	check("Fog" not in cues.caption(),"queued windup displaces live shot")
	s.pulse.forecasts = [shot,second]
	second.spent = true
	s.tick = 9763
	cues.present(s,s,[])
	check("LINE" in cues.caption() and "100" not in cues.caption(),"live after 66 ticks, spent retired")
	check("0.02" in View.attack_clock(shot,s.tick) and "Shot" in View.attack_clock(shot,s.tick),"remaining travel")
	s.terminal = "death"
	cues.present(s,s,[])
	check(not "LINE" in cues.caption(),"no stale warning on exit")
	s.terminal = ""
	s.tick = 9800
	bell.x = p.x
	bell.radius = 1536
	bell.hitTick = 9850
	s.pulse.forecasts = [bell]
	var enemy := {"x":p.x,"y":p.y,"z":p.z,"id":"187","kind":"improperSearchDaemon","hp":210}
	s.pulse.enemies = [enemy]
	var view := View.new()
	root.add_child(view)
	for big in [true,false]:
		var first: Rect2 = (View.large_tags(cam,s) if big else View.standard_tags(cam,s))[enemy.id]
		var edge := view.forecast_polygon(cam,bell)
		check(not Array(edge).any(func(point):return first.grow(4).has_point(point)),"name on live outer edge")
		s = s.duplicate(true)
		s.tick += 1
		s.pulse.enemies[0].x -= 6
		var next: Rect2 = (View.large_tags(cam,s) if big else View.standard_tags(cam,s))[enemy.id]
		check(first.position.distance_to(next.position)<25,"name jumped on crossing center")
	var partial := bell.duplicate()
	partial.z = p.z+2560
	check(view.has_method("ring_continuation"),"missing viewport continuation")
	if view.has_method("ring_continuation"):
		check(view.call("ring_continuation",cam,bell).is_empty(),"contained ring")
		var tip: Dictionary = view.call("ring_continuation",cam,partial)
		check(tip and View.SCREEN.has_point(tip.at) and tip.direction.y>0,"lower viewport continuation")
	s = s.duplicate(true)
	s.tick += 30
	var judge: Dictionary = s.pulse.enemies[0]
	judge.kind = "algorithmicModerate"
	judge.x = p.x-3*256
	s.pulse.forecasts = []
	var foot := cam.unproject_position(View._point(judge))
	var silhouette := Rect2(foot-Vector2(136,230),Vector2(272,256))
	check(not View.standard_tags(cam,s)[judge.id].intersects(silhouette),"Court slip tip")
	var old := s.duplicate(true)
	old.erase("strips")
	old.identity.rulesetVersion = "uss-rules-002"
	old.pulse.forecasts = [bell,fog]
	check(View.active_warnings(old)==old.pulse.forecasts,"legacy order")
	cues.shutdown()
	await process_frame
	if not failed: print("PASS R5 warnings")
	quit(int(failed))
