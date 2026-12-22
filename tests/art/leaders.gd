extends SceneTree
## #24/#33 A03/A04/A14. Enemy tag visibility, node clearance and leader-line routing
## at both 100% and 200% text sizes across the native review routes.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
const SCREEN := Rect2(0,0,1920,1080)
var camera := Camera3D.new()
var overlay: Control
var faults := {}
var checked_rings := 0
var checked_nodes := 0

func _initialize():
	run.call_deferred()

func problem(reason: String, tick: int, id: String, detail := ""):
	if not faults.has(reason):
		print("FAIL ",reason," first at ",tick," actor ",id," ",detail)
		faults[reason] = 0
	faults[reason] += 1

func point(actor: Dictionary) -> Vector3:
	return Vector3(actor.x,actor.y,actor.z)/256.0

func seg_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var c := [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a,b,c[i],c[(i+1)%4]) != null:
			return true
	return false

func seg_hits_poly(a: Vector2, b: Vector2, poly: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(a,poly) or Geometry2D.is_point_in_polygon(b,poly):
		return true
	for i in poly.size():
		if Geometry2D.segment_intersects_segment(a,b,poly[i],poly[(i+1)%poly.size()]) != null:
			return true
	return false

func inspect_frame(frame: Dictionary, label: String):
	var before := frame.duplicate(true)
	var origin := point(frame.player)
	camera.position = origin+SHIPPED_VIEW
	camera.look_at(origin)
	var player2d := camera.unproject_position(origin)
	var courier := Rect2(player2d-Vector2(36,60),Vector2(72,88))

	var openings: Array[PackedVector2Array] = []
	for f in frame.pulse.forecasts:
		if f.get("shape")!="ring" or f.get("spent",false) or camera.is_position_behind(point(f)):
			continue
		var poly := PackedVector2Array()
		for i in 24:
			var angle := TAU*i/24.0
			poly.append(camera.unproject_position(point(f)+Vector3(cos(angle),0,sin(angle))*float(f.innerRadius)/256.0))
		openings.append(poly)
		checked_rings += 1

	var node_rects: Array[Rect2] = []
	for node in frame.get("nodes",{}).get("nodes",[]):
		if node.surface != frame.player.surface or camera.is_position_behind(point(node)):
			continue
		var at := camera.unproject_position(point(node))
		if overlay.STANDARD_FIELD.has_point(at):
			var nc: Vector2 = overlay.standard_node_center(at,node.id==frame.nodes.targetId)
			node_rects.append(Rect2(nc-Vector2(103,24),Vector2(206,49)))
			checked_nodes += 1

	for enlarged in [false,true]:
		var mode := "large" if enlarged else "standard"
		var tags: Dictionary = overlay.large_tags(camera,frame) if enlarged else overlay.standard_tags(camera,frame)
		var visible_plates := {}
		for enemy in frame.pulse.enemies:
			if enemy.hp<=0 or camera.is_position_behind(point(enemy)):
				continue
			var foot := camera.unproject_position(point(enemy))
			var on_screen := SCREEN.has_point(foot)
			if not on_screen:
				if tags.has(enemy.id) and tags[enemy.id].intersects(SCREEN):
					problem(mode+" offscreen plate",frame.tick,enemy.id,label+" foot="+str(foot.round())+" plate="+str(tags[enemy.id].position.round()))
				continue
			if not tags.has(enemy.id):
				problem(mode+" missing visible plate",frame.tick,enemy.id,label)
				continue
			var plate: Rect2 = tags[enemy.id]
			if not plate.is_finite() or not SCREEN.encloses(plate):
				problem(mode+" clipped plate",frame.tick,enemy.id,label)
				continue
			visible_plates[enemy.id] = {"foot":foot,"plate":plate}
			if not enlarged:
				for nr in node_rects:
					if plate.intersects(nr):
						problem("standard plate overlaps node",frame.tick,enemy.id,label+" plate="+str(plate)+" node="+str(nr))
		for id in visible_plates:
			var foot: Vector2 = visible_plates[id].foot
			var plate: Rect2 = visible_plates[id].plate
			if not overlay.has_method("tag_leader"):
				problem("missing tag_leader seam",frame.tick,id,label)
				continue
			var seg: PackedVector2Array = overlay.tag_leader(foot,plate,enlarged)
			if seg.is_empty():
				continue
			if seg.size()!=2 or not seg[0].is_finite() or not seg[1].is_finite() \
					or not SCREEN.has_point(seg[0]) or not SCREEN.has_point(seg[1]):
				problem(mode+" offscreen leader",frame.tick,id,label+" seg="+str(seg))
				continue
			if seg[0].is_equal_approx(seg[1]) or seg[0].distance_to(seg[1]) <= 1.0:
				problem(mode+" zero-length leader",frame.tick,id,label+" seg="+str(seg))
				continue
			for poly in openings:
				if not Geometry2D.is_point_in_polygon(foot,poly) and seg_hits_poly(seg[0],seg[1],poly):
					problem(mode+" leader crosses ring opening",frame.tick,id,label+" foot="+str(foot.round())+" plate="+str(plate.position.round()))
			if not courier.has_point(foot) and seg_hits_rect(seg[0],seg[1],courier):
				problem(mode+" leader crosses courier",frame.tick,id,label+" foot="+str(foot.round())+" plate="+str(plate.position.round()))
			for other_id in visible_plates:
				if other_id!=id and seg_hits_rect(seg[0],seg[1],visible_plates[other_id].plate):
					problem(mode+" leader crosses plate",frame.tick,id,label+" other="+str(other_id))

	if before != frame:
		problem("mutated snapshot",frame.tick,"",label)

func check_tag_leader_boundaries():
	var valid_plate := Rect2(200,200,162,43)
	var large_plate := Rect2(200,200,376,62)
	for bad_foot in [Vector2(NAN,100),Vector2(100,NAN),Vector2(INF,100),Vector2(-INF,100),Vector2(-5,100),Vector2(1925,100)]:
		for big in [false,true]:
			var seg: PackedVector2Array = overlay.tag_leader(bad_foot,large_plate if big else valid_plate,big)
			if not seg.is_empty():
				problem("degenerate foot emitted leader",0,"",str(bad_foot)+" big="+str(big)+" seg="+str(seg))
	for bad_plate in [Rect2(200,200,0,0),Rect2(200,200,162,0),Rect2(200,200,-100,-40),Rect2(NAN,200,162,43)]:
		for big in [false,true]:
			var seg: PackedVector2Array = overlay.tag_leader(Vector2(600,600),bad_plate,big)
			if not seg.is_empty():
				problem("degenerate plate emitted leader",0,"",str(bad_plate)+" big="+str(big)+" seg="+str(seg))
	# Foot within actor base clearance of plate edge must not emit zero-length [edge, edge].
	var near_std: PackedVector2Array = overlay.tag_leader(Vector2(250,285),Rect2(100,200,162,43),false)
	if not near_std.is_empty():
		problem("standard within clearance emitted leader",0,"",str(near_std))
	var near_std_far_x: PackedVector2Array = overlay.tag_leader(Vector2(300,250),Rect2(100,200,162,43),false)
	if not near_std_far_x.is_empty():
		problem("standard far-center within clearance emitted leader",0,"",str(near_std_far_x))
	var near_large: PackedVector2Array = overlay.tag_leader(Vector2(300,280),large_plate,true)
	if not near_large.is_empty():
		problem("large within clearance emitted leader",0,"",str(near_large))
	# Valid distant foot emits finite non-zero segment ending on plate edge.
	for pair in [[Vector2(600,600),valid_plate,false],[Vector2(600,600),large_plate,true]]:
		var seg: PackedVector2Array = overlay.tag_leader(pair[0],pair[1],pair[2])
		if seg.size()!=2 or not seg[0].is_finite() or not seg[1].is_finite() \
				or seg[0].is_equal_approx(seg[1]) or seg[0].distance_to(seg[1]) <= 1.0:
			problem("valid distant leader malformed",0,"",str(pair)+" seg="+str(seg))

func run():
	overlay = preload("res://overlay.gd").new()
	root.add_child(camera)
	root.add_child(overlay)
	camera.fov = 43
	check_tag_leader_boundaries()

	# 1. Workshop 1208/1220 (Drone + Vendor enlarged leader crossover)
	var route := preload("res://route.gd").new()
	if not route.workshop("20261212","chorus","assist"):
		quit(1)
		return
	for f in range(1,21):
		if not route.move({"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":f==1,"choiceId":null}):
			quit(1)
			return
		if f in [8,20]:
			inspect_frame(route.state,"workshop")

	# 2. Journey district stops (Civic Plaza 1603/3600, Service Seam 5400, Grid Junction 1604)
	var journey := preload("res://journey.gd").new()
	if not route.extraction("20261212","chorus","assist"):
		quit(1)
		return
	while route.clock()<7750:
		if not journey.advance(route):
			quit(1)
			return
		if route.clock() in [3015,3600,5400,7739]:
			inspect_frame(route.state,"journey")

	# 3. Full extraction route (Daemon 7330..8460, Court 1501..1505, Phoenix Steps 11850..12164)
	var tour := preload("res://tour.gd").new()
	var appeal := preload("res://appeal.gd").new()
	var departure := preload("res://departure.gd").new()
	if not route.extraction("20261212","chorus","assist"):
		quit(1)
		return
	var key_stops := [7330,7640,7720,7740,8180,8460,11850,11902,12031,12097,12164]
	while route.clock()<12164 and not route.complete():
		var t0 := route.clock()
		var ok: bool
		if t0<8460:
			ok = tour.advance(route)
		elif route.state.get("moderate",{}).get("status","")!="defeated":
			ok = appeal.advance(route)
		else:
			ok = departure.sidestep(route)
		if not ok:
			quit(1)
			return
		var t := route.clock()
		if t==t0:
			continue
		var boss: Dictionary = route.state.get("moderate",{})
		var court_p3: bool = boss.get("status")=="active" and boss.get("phase",0)==3 and boss.get("forecast",{}) and t<boss.get("vulnerableUntil",0)
		if t in key_stops or court_p3 or t%10==0:
			inspect_frame(route.state,"route")

	if checked_rings==0 or checked_nodes==0:
		problem("missing coverage",route.clock(),"")
	overlay.free()
	if not faults.is_empty():
		print("FAIL leader routing ",faults)
		quit(1)
		return
	print("PASS leader routing rings=",checked_rings," nodes=",checked_nodes)
	quit()
