extends Control
const DISRUPT_TICKS := preload("res://tribunal.gd").DISRUPT_TICKS

# Interrupt resolves before pulse damage, so the impact tick counts.
static func relay_in_time(boss: Dictionary, tick: int) -> bool:
	if not boss.relayOpen:
		return false
	var forecast: Dictionary = boss.get("forecast",{})
	return forecast.is_empty() or forecast.dueTick-tick >= DISRUPT_TICKS-boss.hold

const Study := preload("res://encounter.gd")
## Read-only projection. All world positions are kernel Q8, including field edges.
func field_polygon(cam: Camera3D, rect: Dictionary, y: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for v in [Vector3(rect.x0,y,rect.z0), Vector3(rect.x1,y,rect.z0),
			Vector3(rect.x1,y,rect.z1), Vector3(rect.x0,y,rect.z1)]:
		points.append(cam.unproject_position(v / 256.0))
	return points

func forecast_polygon(cam: Camera3D, f: Dictionary) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in 64:
		var angle := TAU * i / 64.0
		var edge: Vector3 = Vector3(f.x,f.y,f.z) + Vector3(cos(angle),0,sin(angle)) * f.radius
		ring.append(cam.unproject_position(edge / 256.0))
	return ring
const SUN := Color("ffca51")
const MINT := Color("72ffdc")
const WHITE := Color("f0f6f5")
const BLUE := Color("a0bcca")
const SHADOW := Color("07131df0")
const LINE := Color("33505c")
const INK := Color("07131d")
const ROSE := Color("ff627c")
var reduced := false
var enlarged := false
var contrast := false
var caption := ""
var captions := true
var exit_cursor := 0
var mix := [100,100,100]

static func mixer(values: Array, controller: bool) -> String:
	var buttons := ["X","A","RB"] if controller else ["1","2","3"]
	return "%s   Master %d%%       %s   Effects %d%%       %s   Music %d%%" % [buttons[0],values[0],buttons[1],values[1],buttons[2],values[2]]

var quality := ""
var state := {}
var layout := {}
var controls := preload("res://bindings.gd").new()
var lesson := ""
var record := ""
var run_label := ""
var selection := {}
var cursor := 0
const NAMES := ["Civic Pulse","Chorus","Afterimage","Arc Loom"]
const TYPES := {"interceptorDrone":"Drone","autonomousInformant":"Informant",
	"fogAnalyticsCloud":"Fog","victorianVendor":"Vendor","relayWarden":"Warden",
	"sutroSignalWitch":"Witch","cableCarCorrelator":"Cable Car","improperSearchDaemon":"Daemon",
	"algorithmicModerate":"Moderate"}
const TRAITS := ["Land three consecutive hits on one target for +5 damage.",
	"Echo 4 damage to a nearby foe or fold it into the first hit.",
	"Escape a live field or dodge 3 m to prime the next shot.",
	"Disrupt a cluster within 3 m. Mark chain targets on Sync."]
const RANGES := [12,11,12,8]
const BRIEF := ["Stay on target","Group enemies","Dodge to prime","Close the gap"]
var area := ""
var stopped := false
var silent := false
var pad := false
var impacts := {}
var wounds := {}
var arcs := []
var bold := FontVariation.new()

func _ready():
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_view(snapshot: Dictionary, district: String, paused: bool, muted: bool, controller: bool):
	state = snapshot
	area = district
	stopped = paused
	silent = muted
	pad = controller

func _process(_dt):
	queue_redraw()

func clear_feedback():
	impacts.clear()
	wounds.clear()
	arcs.clear()

func consume(events: Array, before: Dictionary):
	var roots := {}
	arcs = arcs.filter(func(arc): return before.tick-arc.tick < 12)
	for id in impacts.keys():
		if before.tick - impacts[id].event.tick >= 18:
			impacts.erase(id)
	for id in wounds.keys():
		if before.tick - wounds[id].tick >= 50:
			wounds.erase(id)
	for event in events:
		if event.eventType == "damage":
			if event.secondaryId == before.player.id:
				wounds[event.primaryId] = event
			else:
				# A defeated Vendor has already left the new snapshot.
				for enemy in before.pulse.enemies:
					if enemy.id == event.secondaryId:
						impacts[enemy.id] = {"point":_point(enemy),"event":event}
						var data: Dictionary = event.payload
						if data.has("secondary"):
							var center := _point(enemy)+Vector3.UP
							if data.has("originX"):
								roots[data.id] = Vector3(data.originX,enemy.y,data.originZ)/256.0+Vector3.UP
							if not data.secondary:
								roots[data.id] = center
							elif roots.has(data.id):
								arcs.append({"from":roots[data.id],"to":center,"tick":event.tick,
									"kind":data.kind,"sync":data.sync})
						break

func links() -> Array:
	return arcs.filter(func(arc): return state.tick >= arc.tick and state.tick-arc.tick < 12)

func hit_labels(cam: Camera3D, tags := {}) -> Array:
	if not impacts:
		return []
	if tags.is_empty() and state.pulse.enemies:
		tags = large_tags(cam,state) if enlarged else standard_tags(cam,state)
	var blocked: Array[Rect2] = []
	if enlarged:
		_reserve_openings(cam,state,blocked)
		var player := cam.unproject_position(_point(state.player))
		blocked.append(Rect2(player-Vector2(70,100),Vector2(140,170)))
		for plate in tags.values():
			blocked.append(plate.grow(5))
	var labels := []
	var defeated_static: Array[Rect2] = []
	var defeated_static_ready := false
	for impact in impacts.values():
		var event: Dictionary = impact.event
		var age: int = state.tick-event.tick
		var head: Vector3 = impact.point+Vector3.UP*2.3
		if age >= 0 and age < 18 and not cam.is_position_behind(head):
			var prefix := "SYNC " if event.payload.sync else ""
			var anchor := cam.unproject_position(head)
			var text := prefix+"−%d" % event.payload.amount
			var px := 52 if enlarged else 26
			var extent := bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
			var center := anchor.x
			var baseline := anchor.y-14
			if not enlarged:
				# Follow a displaced plate, retaining the hit site for defeated actors.
				var top := maxf(334,anchor.y-42)
				if tags.has(event.secondaryId):
					var plate: Rect2 = tags[event.secondaryId]
					top = plate.position.y
					center = plate.get_center().x
				baseline = top-8-bold.get_descent(px)-(0 if reduced else age)
			var bounds := Rect2(Vector2(center-extent.x/2,baseline-bold.get_ascent(px)),extent)
			if enlarged:
				if tags.has(event.secondaryId):
					var plate: Rect2 = tags[event.secondaryId]
					bounds.position = Vector2(plate.get_center().x-extent.x/2,plate.position.y-extent.y-6)
				bounds = _clear_plate(bounds,blocked,LARGE_FIELD,0)
				blocked.append(bounds.grow(4))
				baseline = bounds.position.y+bold.get_ascent(px)
			elif not tags.has(event.secondaryId):
				if not defeated_static_ready:
					defeated_static = _defeated_static_obstacles(cam,tags)
					defeated_static_ready = true
				var obstacles: Array[Rect2] = defeated_static.duplicate()
				for other in labels:
					obstacles.append(other.bounds.grow(4))
				if obstacles.any(func(zone: Rect2): return bounds.intersects(zone)):
					bounds = _clear_plate(bounds,obstacles,STANDARD_FIELD,0)
					baseline = bounds.position.y+bold.get_ascent(px)
			labels.append({"anchor":anchor,"age":age,"text":text,"sync":event.payload.sync,
				"bounds":bounds,"baseline":baseline,"px":px})
	return labels

func _defeated_static_obstacles(cam: Camera3D, tags: Dictionary) -> Array[Rect2]:
	var blocked: Array[Rect2] = []
	for plate in tags.values():
		blocked.append(plate.grow(4))
	var player: Dictionary = state.get("player",{})
	var nodes_info: Dictionary = state.get("nodes",{})
	if player.is_empty() or nodes_info.is_empty():
		return blocked
	var player_pos := cam.unproject_position(_point(player))
	blocked.append(Rect2(player_pos-Vector2(64,90),Vector2(128,154)))
	blocked.append(Rect2(605,190,710,80))
	var player_surface: String = player.get("surface","")
	var target_id: String = nodes_info.get("targetId","")
	var best_dist := INF
	var nearest_node := {}
	var origin := _point(player)
	for node in nodes_info.get("nodes",[]):
		if not node is Dictionary:
			continue
		var pt := _point(node)
		if node.get("status","active") == "active":
			var d := origin.distance_to(pt)
			if d < best_dist:
				best_dist = d
				nearest_node = node
		if node.get("surface","") == player_surface and not cam.is_position_behind(pt):
			var at := cam.unproject_position(pt)
			if STANDARD_FIELD.has_point(at):
				var nc := standard_node_center(at,node.get("id","") == target_id)
				blocked.append(Rect2(nc-Vector2(103,24),Vector2(206,49)).grow(4))
	if not state.has("contracts") and target_id == "" and not nearest_node.is_empty():
		var goal_pt := _point(nearest_node)
		var visible_on_screen: bool = not cam.is_position_behind(goal_pt) \
			and nearest_node.get("surface","") == player_surface \
			and STANDARD_FIELD.has_point(cam.unproject_position(goal_pt))
		if not visible_on_screen:
			var caption := ("CAM " if nearest_node.get("kind","") == "camera" else "RELAY ") + str(nearest_node.get("id",""))
			var guide := standard_guide(cam,state,goal_pt,caption)
			if guide.has("bounds"):
				blocked.append(guide.bounds.grow(4))
	return blocked

func _label(x: float, y: float, value: String, size_px: int, color := WHITE, weight := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0):
	if contrast and color!=INK:
		draw_string_outline(bold if weight else ThemeDB.fallback_font,Vector2(x,y),value,align,width,size_px,6,Color.BLACK)
	draw_string(bold if weight else ThemeDB.fallback_font,Vector2(x,y),value,align,width,size_px,color)

func _panel(x: float, y: float, w: float, h: float, col := SHADOW):
	draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h-12),Vector2(x+w-12,y+h),Vector2(x,y+h)]),Color.BLACK if contrast else col)

func _meter(x: float, y: float, w: float, fraction: float, color: Color):
	draw_rect(Rect2(x,y,w,8),LINE)
	draw_rect(Rect2(x,y,w*clampf(fraction,0,1),8),color)

static func _point(fact: Dictionary) -> Vector3:
	return Vector3(fact.x,fact.y,fact.z)/256.0

func _outline(points: PackedVector2Array, tint: Color, width: float):
	var path := points.duplicate()
	path.append(points[0])
	draw_polyline(path,Color.BLACK if contrast else INK,width+(10 if contrast else 3),true)
	draw_polyline(path,tint,width+(3 if contrast else 0),true)

# Fields tile the surface with non-overlapping Q8 rectangles. On each grid
# line, sorted endpoints alternate between exposed boundary and shared edge.
func field_perimeter(cam: Camera3D, field: Array, y: int, contact: bool) -> Dictionary:
	var edges := PackedVector2Array()
	var dashes := PackedVector2Array()
	for horizontal in [true,false]:
		var lines := {}
		for rect in field:
			var fixed := [rect.z0,rect.z1] if horizontal else [rect.x0,rect.x1]
			var ends := [rect.x0,rect.x1] if horizontal else [rect.z0,rect.z1]
			for axis in fixed:
				if not lines.has(axis):
					lines[axis] = {}
				for end in ends:
					if not lines[axis].erase(end):
						lines[axis][end] = true
		for axis in lines:
			var stops: Array = lines[axis].keys()
			stops.sort()
			for i in range(0,stops.size(),2):
				var a := Vector3(stops[i],y,axis) if horizontal else Vector3(axis,y,stops[i])
				var b := Vector3(stops[i+1],y,axis) if horizontal else Vector3(axis,y,stops[i+1])
				edges.append(cam.unproject_position(a/256.0))
				edges.append(cam.unproject_position(b/256.0))
				if contact:
					continue
				# World-space marks stay anchored while the camera pans.
				var count := maxi(1,roundi(a.distance_to(b)/256.0))
				for j in count:
					dashes.append(cam.unproject_position(a.lerp(b,(j+0.17)/count)/256.0))
					dashes.append(cam.unproject_position(a.lerp(b,(j+0.83)/count)/256.0))
	return {"edges":edges,"dashes":dashes}

func _fields(cam: Camera3D):
	for sensor in state.contact.cameras:
		if sensor.surface != state.player.surface or sensor.field.is_empty():
			continue
		var tint := SUN if sensor.contact else Color("73d5ff")
		for rect in sensor.field:
			var polygon := field_polygon(cam,rect,sensor.y)
			draw_colored_polygon(polygon,Color(tint,0.21))
		var rim := field_perimeter(cam,sensor.field,sensor.y,sensor.contact)
		draw_multiline(rim.edges,Color.BLACK if contrast else INK,12 if contrast else 7,true)
		draw_multiline(rim.edges,tint,(4 if sensor.contact else 1)+(2 if contrast else 0),true)
		if not rim.dashes.is_empty():
			draw_multiline(rim.dashes,tint,8 if contrast else 4,true)
		var pos := cam.unproject_position(_point(sensor))
		draw_circle(pos,21,INK)
		draw_circle(pos,15,tint,false,3,true)
		draw_circle(pos,7,tint)
		if sensor.contact:
			draw_dashed_line(pos,cam.unproject_position(_point(state.player)),SUN,3,12)

# Reserve the worst-case HUD rows (warnings, side job, perks and captions).
# Keep arrow and distance together, even when the destination is below the HUD.
const SCREEN := Rect2(0,0,1920,1080)
const LARGE_FIELD := Rect2(8,320,1904,426)

static func _actor_anchor(foot: Vector2) -> Vector2:
	var side := 1 if foot.x>=960 else -1
	return Vector2(clampf(foot.x+side*245,192,1728),clampf(foot.y-24,295,750))

static func _segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var c0 := rect.position
	var c1 := Vector2(rect.end.x,rect.position.y)
	var c2 := rect.end
	var c3 := Vector2(rect.position.x,rect.end.y)
	return Geometry2D.segment_intersects_segment(a,b,c0,c1) != null \
		or Geometry2D.segment_intersects_segment(a,b,c1,c2) != null \
		or Geometry2D.segment_intersects_segment(a,b,c2,c3) != null \
		or Geometry2D.segment_intersects_segment(a,b,c3,c0) != null

## Read-only leader segment from an on-screen actor base to the nearest plate edge.
static func tag_leader(foot: Vector2, plate: Rect2, enlarged_mode := false) -> PackedVector2Array:
	if not foot.is_finite() or not plate.is_finite() or not plate.has_area() \
			or not SCREEN.has_point(foot) or not plate.intersects(SCREEN):
		return PackedVector2Array()
	var edge := foot.clamp(plate.position,plate.end)
	if not enlarged_mode:
		var pos := plate.position+Vector2(81,42)
		if absf(pos.x-foot.x) <= 90 and absf(pos.y-foot.y) <= 145:
			return PackedVector2Array()
	var dist := foot.distance_to(edge)
	var clearance := 32.0 if enlarged_mode else 52.0
	if dist <= clearance + 1.0:
		return PackedVector2Array()
	var start := foot+(edge-foot).normalized()*clearance
	if start.is_equal_approx(edge):
		return PackedVector2Array()
	return PackedVector2Array([start,edge])

static func _leader_crossings(foot: Vector2, plate: Rect2, no_cross: Array[Rect2],
		prior_leaders: Array[PackedVector2Array], enlarged_mode: bool) -> int:
	var hits := 0
	for seg in prior_leaders:
		if seg.size() == 2 and _segment_hits_rect(seg[0],seg[1],plate):
			hits += 1
	if not foot.is_finite() or no_cross.is_empty():
		return hits
	var seg := tag_leader(foot,plate,enlarged_mode)
	if seg.size() != 2:
		return hits
	for zone in no_cross:
		if not zone.has_point(foot) and _segment_hits_rect(seg[0],seg[1],zone):
			hits += 1
	return hits

static func _plate_clear(candidate: Rect2, reserved: Array[Rect2], headroom: float,
		foot: Vector2, no_cross: Array[Rect2], prior_leaders: Array[PackedVector2Array], enlarged_mode: bool) -> bool:
	var box := candidate.grow_side(SIDE_TOP,headroom)
	for zone in reserved:
		if box.intersects(zone):
			return false
	return _leader_crossings(foot,candidate,no_cross,prior_leaders,enlarged_mode) == 0

# Place the label and its floating damage row together. Work outward in
# stable enemy order so changing health never reshuffles nearby labels.
static func _clear_plate(plate: Rect2, reserved: Array[Rect2], field: Rect2, headroom: float,
		foot := Vector2.INF, no_cross: Array[Rect2] = [], prior_leaders: Array[PackedVector2Array] = [],
		enlarged_mode := false) -> Rect2:
	var step := Vector2(plate.size.x+12,plate.size.y+headroom+10)
	var high := field.end-plate.size
	var low := field.position
	var first := plate.position.clamp(low,high)
	var side := 1 if first.x+plate.size.x/2 >= 960 else -1
	var base := Rect2(first,plate.size)
	if _plate_clear(base,reserved,headroom,foot,no_cross,prior_leaders,enlarged_mode):
		return base
	var candidates: Array[Vector2] = []
	for col in [0,side,-side,2*side,-2*side,3*side,-3*side]:
		for row in [0,-1,1,-2,2,-3,3,-4,4]:
			candidates.append((first+Vector2(col,row)*step).clamp(low,high))
	if headroom > 0 and first.y < 276 + headroom:
		for col in [0,side,-side,2*side,-2*side]:
			candidates.append(Vector2(clampf(first.x+col*step.x,low.x,high.x),clampf(276+headroom,low.y,high.y)))
			candidates.append(Vector2(clampf(first.x+col*step.x,low.x,high.x),clampf(184+headroom,low.y,high.y)))
	var best := base
	var best_area := INF
	var best_cross := 999
	var best_dist := INF
	var target := foot if foot.is_finite() else first+plate.size*0.5
	for point in candidates:
		var candidate := Rect2(point,plate.size)
		var box := candidate.grow_side(SIDE_TOP,headroom)
		var area := 0.0
		for zone in reserved:
			area += box.intersection(zone).get_area()
		var cross := _leader_crossings(foot,candidate,no_cross,prior_leaders,enlarged_mode) if area == 0 else 999
		var dist := candidate.get_center().distance_to(target)
		if area < best_area \
				or (area == best_area and cross < best_cross) \
				or (area == best_area and cross == best_cross and dist < best_dist - 0.5):
			best = candidate
			best_area = area
			best_cross = cross
			best_dist = dist
	return best

# Keep the destination visible when a ring closes, including the dashed inset.
static func _reserve_openings(cam: Camera3D, frame: Dictionary, zones: Array[Rect2]):
	for f in frame.pulse.get("forecasts",[]):
		if f.get("shape")!="ring" or f.get("spent",false) or cam.is_position_behind(_point(f)):
			continue
		var center := _point(f)
		var opening := Rect2(cam.unproject_position(center),Vector2.ZERO)
		for x in [-1,1]:
			for z in [-1,1]:
				var edge := center+Vector3(x,0,z)*float(f.innerRadius)/256.0
				opening = opening.expand(cam.unproject_position(edge))
		zones.append(opening.grow(6))

static func large_tags(cam: Camera3D, frame: Dictionary) -> Dictionary:
	var tags := {}
	var player := cam.unproject_position(_point(frame.player))
	var reserved: Array[Rect2] = [Rect2(player-Vector2(78,108),Vector2(156,176))]
	var no_cross: Array[Rect2] = [Rect2(player-Vector2(28,56),Vector2(56,70))]
	var prior_leaders: Array[PackedVector2Array] = []
	_reserve_openings(cam,frame,reserved)
	_reserve_openings(cam,frame,no_cross)
	for enemy in frame.pulse.enemies:
		if enemy.hp<=0 or cam.is_position_behind(_point(enemy)):
			continue
		var foot := cam.unproject_position(_point(enemy))
		if not SCREEN.has_point(foot):
			continue
		var plate := Rect2(_actor_anchor(foot)-Vector2(188,38),Vector2(376,62))
		plate = _clear_plate(plate,reserved,LARGE_FIELD,0,foot,no_cross,prior_leaders,true)
		reserved.append(plate.grow(6))
		no_cross.append(plate)
		var seg := tag_leader(foot,plate,true)
		if seg.size() == 2:
			prior_leaders.append(seg)
		tags[enemy.id] = plate
	return tags

const STANDARD_FIELD := Rect2(32,205,1856,715)

static func standard_node_center(at: Vector2, locked: bool) -> Vector2:
	var center := at + Vector2(0,62 if at.y < 265 else -62)
	center.x = clampf(center.x,142,1778)
	if locked:
		center.x += 160 if at.x >= 960 else -160
	return center

static func _standard_enemy(cam: Camera3D, enemy: Dictionary) -> Vector2:
	var head := _point(enemy)+Vector3.UP*(3.9 if enemy.get("kind")=="algorithmicModerate" else 2.3)
	# An actor can straddle the near plane on the return down a ramp.
	# Project the visible base instead of mirroring a label behind the eye.
	if cam.is_position_behind(head):
		return cam.unproject_position(_point(enemy))-Vector2(0,90)
	var pos := cam.unproject_position(head)
	if pos.y > 951 and pos.y < 1110 and enemy.get("kind") not in ["interceptorDrone","victorianVendor"]:
		pos.y = 951
	return pos

# Keep the flying Drone above its contact and the Vendor beside it. A fixed
# preference order avoids swapping sides as the camera crosses an actor.
static func standard_tags(cam: Camera3D, frame: Dictionary) -> Dictionary:
	var tags := {}
	var player := cam.unproject_position(_point(frame.player))
	var zones: Array[Rect2] = [Rect2(player-Vector2(64,90),Vector2(128,154))]
	zones.append(Rect2(605,190,710,80))
	var occupied: Array[Rect2] = [zones[0],zones[1],Rect2(36,32,450,147),Rect2(1434,32,450,147)]
	var locked_nodes: Array[Rect2] = []
	var no_cross: Array[Rect2] = [Rect2(player-Vector2(28,56),Vector2(56,70))]
	var prior_leaders: Array[PackedVector2Array] = []
	_reserve_openings(cam,frame,occupied)
	_reserve_openings(cam,frame,no_cross)
	for node in frame.get("nodes",{}).get("nodes",[]):
		if node.surface != frame.player.surface or cam.is_position_behind(_point(node)):
			continue
		var at := cam.unproject_position(_point(node))
		if STANDARD_FIELD.has_point(at):
			var is_locked: bool = node.id == frame.nodes.get("targetId","")
			var nc := standard_node_center(at,is_locked)
			var nrect := Rect2(nc-Vector2(103,24),Vector2(206,49)).grow(5)
			if is_locked:
				locked_nodes.append(nrect)
			else:
				occupied.append(nrect)
	for enemy in frame.pulse.enemies:
		if enemy.hp <= 0 or cam.is_position_behind(_point(enemy)):
			continue
		var foot := cam.unproject_position(_point(enemy))
		if not SCREEN.has_point(foot):
			continue
		var tag := Rect2(_standard_enemy(cam,enemy)-Vector2(81,42),Vector2(162,43))
		var fixed_lane: bool = enemy.get("kind") in ["victorianVendor","interceptorDrone"]
		if enemy.get("kind")=="algorithmicModerate" and foot.y>=0 and foot.x>=0 and foot.x<=1920:
			# A charge can carry the boss under the objective and caption rows.
			var shift := clampf((410-tag.position.y)/95,0,1)
			tag.position.x += (235 if foot.x<350 else -235)*shift
			tag.position.y = maxf(334,tag.position.y)
		elif enemy.get("kind")=="improperSearchDaemon":
			# Leave the inner ring and hood clear as the bell passes overhead.
			tag.position.x += 226*clampf((285-foot.distance_to(player))/128,0,1)
		elif enemy.get("kind")=="sutroSignalWitch" and foot.x>1485 and foot.x<=1920 and foot.y>=0 and foot.y<460:
			# Escort the arrival down the gap between captions and the status HUD.
			tag.position = Vector2(1322,maxf(190,foot.y-4))
			for other in tags.values():
				if tag.intersects(other.grow(5)):
					tag.position.x = 1726
		elif fixed_lane:
			if enemy.kind=="interceptorDrone":
				tag.position.y -= 104
				# Ease out beside the actor as the caption squeezes the gap above.
				tag.position.x += clampf(360-tag.position.y,0,135)*1.55
			else:
				tag.position.x += 240
			tag.position.y = maxf(tag.position.y,334 if enemy.kind=="interceptorDrone" else 453)
			if foot.x>=0 and foot.x<=1920:
				tag.position.x = clampf(tag.position.x,32,1726)
			var box := tag.grow_side(SIDE_TOP,64)
			for zone in zones:
				if box.intersects(zone):
					if zone==zones[0]:
						box.position.x = zone.end.x+6
					else:
						box.position.y = zone.end.y+6
			tag.position.x = box.position.x
			tag.position.y = box.position.y+64
			zones.append(box.grow(6))
		# Fixed-lane Drone/Vendor tags skip locked-node shifts so lock snaps do not jump their lane.
		var enemy_occupied := occupied if fixed_lane or locked_nodes.is_empty() else occupied + locked_nodes
		tag = _clear_plate(tag,enemy_occupied,STANDARD_FIELD,64,foot,no_cross,prior_leaders,false)
		occupied.append(tag.grow(5).grow_side(SIDE_TOP,64))
		no_cross.append(tag)
		var seg := tag_leader(foot,tag,false)
		if seg.size() == 2:
			prior_leaders.append(seg)
		tags[enemy.id] = tag
	return tags

static func _protected(cam: Camera3D, frame: Dictionary, standard: bool, tags := {}) -> Array[Rect2]:
	var player := cam.unproject_position(_point(frame.player))
	if tags.is_empty():
		tags = standard_tags(cam,frame) if standard else large_tags(cam,frame)
	var zones: Array[Rect2] = [Rect2(player-Vector2(90,125),Vector2(180,195))]
	for enemy in frame.pulse.enemies:
		if enemy.hp <= 0 or cam.is_position_behind(_point(enemy)):
			continue
		var foot := cam.unproject_position(_point(enemy))
		zones.append(Rect2(foot-Vector2(65,145),Vector2(130,200)))
		if not tags.has(enemy.id):
			continue
		if standard:
			# Reserve the impact row even between shots to keep guides stable.
			zones.append(tags[enemy.id].grow(6).grow_side(SIDE_TOP,64))
		else:
			zones.append(tags[enemy.id].grow(8))
	for f in frame.pulse.forecasts:
		if f.get("spent",false) or cam.is_position_behind(_point(f)):
			continue
		# Conservative projected envelope, including the advancing line's front.
		var point := _point(f)
		var area := Rect2(cam.unproject_position(point),Vector2.ZERO)
		var start := Vector3(f.get("frontX",f.x),f.y,f.get("frontZ",f.z))/256.0
		for end in [point,start]:
			for x in [-1,1]:
				for z in [-1,1]:
					area = area.expand(cam.unproject_position(end+Vector3(x,0,z)*f.radius/256.0))
		zones.append(area.grow(8))
	if standard:
		zones.append(Rect2(605,190,710,80)) # Caption
		zones.append(Rect2(745,768,430,160)) # Damage
		for node in frame.get("nodes",{}).get("nodes",[]):
			if node.surface != frame.player.surface or cam.is_position_behind(_point(node)):
				continue
			var at := cam.unproject_position(_point(node))
			if STANDARD_FIELD.has_point(at):
				var locked: bool = node.id == frame.nodes.targetId
				var center := standard_node_center(at,locked)
				zones.append(Rect2(center-Vector2(103,24),Vector2(206,49)).expand(at).grow(24))
				if locked:
					var ring := Rect2(at,Vector2.ZERO)
					for x in [-1,1]:
						for z in [-1,1]:
							var edge := _point(node)+Vector3(x,0,z)*Study.Nodes.RADIUS/256.0
							ring = ring.expand(cam.unproject_position(edge))
					zones.append(ring.grow(6))
	return zones

# Same ordering as visible forecasts. Prefer the original position below
# the warning, then nearby alternatives clear of the Relay and other cues.
static func warning_panels(cam: Camera3D, frame: Dictionary, tags := {}) -> Array[Rect2]:
	if frame.pulse.forecasts.is_empty():
		return []
	return _reserve_warnings(cam,frame,_protected(cam,frame,true,tags))

static func _reserve_warnings(cam: Camera3D, frame: Dictionary, zones: Array[Rect2]) -> Array[Rect2]:
	var panels: Array[Rect2] = []
	for f in frame.pulse.forecasts:
		if f.get("spent",false) or cam.is_position_behind(_point(f)):
			continue
		var at := cam.unproject_position(_point(f))
		var candidates: Array[Rect2] = []
		for offset in [Vector2(-152,125),Vector2(-152,196),Vector2(-152,-196),
				Vector2(156,-22),Vector2(-460,-22),Vector2(156,125),Vector2(-460,125)]:
			var pos: Vector2 = (at+offset).clamp(Vector2(32,220),Vector2(1584,865))
			candidates.append(Rect2(pos,Vector2(304,43)))
		var panel := _least_overlap(candidates,zones)
		panels.append(panel)
		zones.append(panel.grow(6))
	return panels

# Prefer the first clear position. When combat fills every candidate, retain
# the information and minimize overlap instead of losing the guide entirely.
static func _place(cam: Camera3D, frame: Dictionary, candidates: Array[Rect2], standard := false) -> Rect2:
	var zones := _protected(cam,frame,standard)
	if standard:
		_reserve_warnings(cam,frame,zones)
	return _least_overlap(candidates,zones)

static func _least_overlap(candidates: Array[Rect2], zones: Array[Rect2]) -> Rect2:
	var best := INF
	var panel := Rect2()
	for candidate in candidates:
		var overlap := 0.0
		for zone in zones:
			overlap += candidate.intersection(zone).get_area()
		if overlap < best:
			best = overlap
			panel = candidate
		if best == 0:
			break
	return panel

static func node_panel(cam: Camera3D, frame: Dictionary, at: Vector2) -> Rect2:
	# Leave the first and last rows for distance and inbound indicators.
	var candidates: Array[Rect2] = []
	var first := 1 if at.x>=960 else -1
	for side in [first,-first]:
		var x := clampf(at.x+side*295,205,1715)
		for y in [clampf(at.y-62,445,625),445,535,625]:
			candidates.append(Rect2(x-190,y-35,380,70))
	# If both local positions overlap combat, try the outer margins.
	for x in [15,1525]:
		for y in [410,500,590]:
			candidates.append(Rect2(x,y,380,70))
	return _place(cam,frame,candidates)

static func large_guide(cam: Camera3D, frame: Dictionary, goal: Vector3, caption: String, inbound := false) -> Dictionary:
	var origin := _point(frame.player)
	var center := cam.unproject_position(origin)
	var direction := (cam.unproject_position(origin+origin.direction_to(goal))-center).normalized()
	# The two margins leave the courier and central damage captions clear.
	var first := 1440 if direction.x>=0 else 10
	var candidates: Array[Rect2] = []
	for x in [first,1450-first]:
		candidates.append(Rect2(x,680 if inbound else 320,470,66))
	if not inbound:
		for x in [490,970]:
			candidates.append(Rect2(x,320,470,66))
	var panel := _place(cam,frame,candidates)
	var text := "%s   %d m" % [caption,ceili(origin.distance_to(goal))]
	return {"caption":text,"direction":direction,"bounds":panel,"pin":panel.position+Vector2(36,33)}

static func draw_guide(canvas: Control, guide: Dictionary, font: Font, tint: Color):
	var panel: Rect2 = guide.bounds
	canvas.draw_rect(panel,SHADOW)
	if guide.get("standard",false):
		canvas.draw_string(font,panel.position+Vector2(47,31),guide.caption,HORIZONTAL_ALIGNMENT_CENTER,193,20,tint)
	else:
		canvas.draw_string(font,panel.position+Vector2(64,46),guide.caption,HORIZONTAL_ALIGNMENT_CENTER,400,40,tint)
	var pin: Vector2 = guide.pin
	var direction: Vector2 = guide.direction
	var side := direction.orthogonal()
	canvas.draw_colored_polygon(PackedVector2Array([pin+direction*21,pin-direction*16+side*12,
		pin-direction*8,pin-direction*16-side*12]),tint)

static func standard_guide(cam: Camera3D, frame: Dictionary, goal: Vector3, caption: String, inbound := false) -> Dictionary:
	var center := cam.unproject_position(_point(frame.player))
	var delta := goal-_point(frame.player)
	var direction := (cam.unproject_position(_point(frame.player)+delta.normalized())-center).normalized()
	var reach := minf(777/maxf(0.001,absf(direction.x)),300/maxf(0.001,absf(direction.y)))
	var pin := center + direction*reach
	if not cam.is_position_behind(goal):
		pin = center+(cam.unproject_position(goal)-center).limit_length(reach)
	# Keep the arrow and distance together. Reserve a separate row for arrivals.
	var candidates: Array[Rect2] = []
	var x := clampf(pin.x-122,12,1664)
	if not inbound:
		var y := clampf(pin.y-76,220,814)
		for offset in [Vector2.ZERO,Vector2(0,104),Vector2(0,-104),Vector2(252,0),Vector2(-252,0)]:
			var panel := Rect2(Vector2(x,y)+offset,Vector2(244,48))
			if Rect2(12,220,1896,642).encloses(panel):
				candidates.append(panel)
	var first := 1664 if direction.x>=0 else 12
	for edge in [first,1676-first]:
		if inbound:
			candidates.append(Rect2(edge,870,244,48))
			candidates.append(Rect2(edge+(-256 if edge==1664 else 256),870,244,48))
		else:
			candidates.append(Rect2(edge,220,244,48))
			candidates.append(Rect2(edge,814,244,48))
	var panel := _place(cam,frame,candidates,true)
	return {"standard":true,"pin":panel.position+Vector2(24,24),"direction":direction,
		"caption":"%s   %d m" % [caption,ceili(delta.length())],"bounds":panel}

func _guide(cam: Camera3D, goal: Vector3, caption: String, tint: Color, inbound := false):
	if goal.distance_to(_point(state.player)) < 2.1:
		return
	var guide := large_guide(cam,state,goal,caption,inbound) if enlarged else standard_guide(cam,state,goal,caption,inbound)
	draw_guide(self,guide,bold,tint)

func signal_goal() -> Vector3:
	var distance := INF
	var goal := Vector3.INF
	var player := _point(state.player)
	for sensor in state.contact.cameras:
		for rect in sensor.field:
			var nearest := Vector3(clampi(state.player.x,rect.x0,rect.x1),sensor.y,
				clampi(state.player.z,rect.z0,rect.z1)) / 256.0
			var d := player.distance_squared_to(nearest)
			if d < distance:
				distance = d
				goal = nearest
	return goal


func guidance(in_field: bool) -> String:
	if state.traceTicks < Study.TRACE_TICKS:
		return "Hold the signal" if in_field else "Stay in a Camera field for half a second"
	if in_field:
		return "Signal acquired   /   Leave the field"
	if not state.pulse.enemies.is_empty():
		return "Auto-fire active   /   Keep moving" if state.pulse.targetId else "Move into view of a Vendor"
	if state.contact.detection != "hidden":
		return "Stay clear until Hidden"
	return "Return home while Hidden"


const Contracts := preload("res://contracts.gd")

static func wave_guard(snapshot: Dictionary) -> Dictionary:
	var id: String = snapshot.director.get("wave",{}).get("id","")
	for enemy in snapshot.pulse.enemies:
		if enemy.id == id and enemy.hp > 0:
			return enemy
	return {}

const ENTRY_METRES := 5

func contract_goal() -> Dictionary:
	var c: Dictionary = state.contracts
	var goal: Dictionary = c.sideTarget if c.side and c.sideState == "active" else c.target
	if state.get("extraction",{}).get("routes",[]) and (state.extraction.active or goal.is_empty()):
		goal = state.extraction.routes[exit_cursor]
	elif goal.is_empty() and state.get("moderate",{}):
		var court: Dictionary = state.moderate
		goal = court.target
		if court.status == "active":
			return {} if goal.surface == state.player.surface else _ramp_to(goal.surface)
	elif goal.is_empty() and state.get("daemon",{}):
		var boss: Dictionary = state.daemon
		if boss.status == "active":
			if not relay_in_time(boss,state.tick):
				return {} if boss.relay.surface == state.player.surface else _ramp_to(boss.relay.surface)
			goal = boss.relay.duplicate()
			goal.kind = "relay"
		else:
			goal = boss.target
	if goal.is_empty():
		return {}
	if goal.surface == state.player.surface:
		if goal.kind == "pulse" and c.waves:
			if c.waveActive:
				var guard := wave_guard(state)
				if guard:
					return {"kind":"wave","x":guard.x,"y":guard.y,"z":guard.z}
			return {}
		return goal.duplicate()
	return _ramp_to(goal.surface)

func _ramp_to(surface: String) -> Dictionary:
	# Walk backward over open links. The first edge reaching the player's
	# district is the next ramp on a shortest route by district count.
	var queue := [surface]
	var visited := {surface:true}
	while queue:
		var district: String = queue.pop_front()
		for link in layout.links:
			if link.gate not in state.gates or district not in [link.from,link.to]:
				continue
			var forward: bool = district == link.to
			var other: String = link.from if forward else link.to
			if state.player.surface in [other,link.id]:
				var start: Array = link.a if forward else link.b
				var end: Array = link.b if forward else link.a
				var at: Array = end if state.player.surface == link.id else start
				if _point(state.player).distance_to(Vector3(at[0],at[1],at[2])/256.0) < 2.1:
					at = end
				return {"kind":"ramp","surface":link.id,"x":at[0],"y":at[1],"z":at[2]}
			if not visited.has(other):
				visited[other] = true
				queue.append(other)
	return {}

func _contract_marker(cam: Camera3D):
	var goal := contract_goal()
	if goal.is_empty():
		return
	var point := _point(goal)
	if goal.kind == "wave" and point.distance_to(_point(state.player)) < 8:
		return
	var entry: bool = goal.kind == "daemon" or (goal.kind == "moderate" and state.get("moderate",{}))
	if (entry or goal.kind not in ["ramp","wave","moderate"]) and not cam.is_position_behind(point) and point.distance_to(_point(state.player)) < 20:
		goal.radius = ENTRY_METRES*256 if entry else goal.get("radius",Contracts.RADIUS)
		_outline(forecast_polygon(cam,goal),MINT,4)
	var title: String = {"disrupt":"RELAY","moderate":"COURT","phoenixSteps":"PHOENIX","serviceGate":"SERVICE","transitExit":"TRANSIT"}.get(goal.kind,goal.kind.to_upper())
	if goal.kind=="relay" and state.get("daemon",{}).get("hold",0)>0:
		var center := cam.unproject_position(_point(state.player))
		var ratio: float = float(state.daemon.hold)/DISRUPT_TICKS
		draw_arc(center,42,-PI/2,TAU-PI/2,60,INK,10,true)
		draw_arc(center,42,-PI/2,ratio*TAU-PI/2,60,MINT,6,true)
	elif state.get("extraction",{}).get("active",""):
		var center := cam.unproject_position(_point(state.player))
		var ratio: float = float(state.extraction.hold)/goal.required
		draw_arc(center,61,-PI/2,TAU-PI/2,60,INK,10,true)
		draw_arc(center,61,-PI/2,ratio*TAU-PI/2,60,MINT,7,true)
	else:
		_guide(cam,point,title,MINT)

func _objective(cam: Camera3D, remaining: int):
	if state.traceTicks < Study.TRACE_TICKS:
		if not state.traceTicks:
			var goal := signal_goal()
			if goal.is_finite():
				_guide(cam,goal,"SIGNAL",SUN)
	elif remaining == 0:
		var home := _point(state.home)
		if home.distance_to(_point(state.player)) < 20:
			var zone: Dictionary = state.home.duplicate()
			zone.radius = Study.HOME_RADIUS
			_outline(forecast_polygon(cam,zone),MINT,4)
		_guide(cam,home,"HOME",MINT)
	elif not state.pulse.targetId:
		for enemy in state.pulse.enemies:
			if enemy.hp > 0:
				_guide(cam,_point(enemy),"VENDOR",ROSE)
				break

func actor_label(enemy: Dictionary) -> String:
	var marks := ""
	if enemy.get("disruptedUntil",0)>state.tick:
		marks += "×"
	if enemy.get("markedUntil",0)>state.tick:
		marks += "+"
	if enemy.get("guardedUntil",0)>state.tick:
		marks += "◇"
	return TYPES[enemy.kind] + ("  "+marks if marks else "")

func _combat(cam: Camera3D):
	var center := cam.unproject_position(_point(state.player))
	if state.has("director") and state.director.pending:
		var incoming: Dictionary = state.director.pending.duplicate()
		incoming.radius = 256
		if not cam.is_position_behind(_point(incoming)):
			_outline(forecast_polygon(cam,incoming),SUN,4)
		_guide(cam,_point(incoming),"INBOUND",SUN,true)
	var tags := large_tags(cam,state) if enlarged else standard_tags(cam,state)
	var panels := [] if enlarged else warning_panels(cam,state,tags)
	var stack := 0
	for f in state.pulse.forecasts:
		if f.get("spent",false) or cam.is_position_behind(_point(f)):
			continue
		_danger(cam,f)
		if enlarged:
			continue
		var panel: Rect2 = panels[stack]
		_panel(panel.position.x,panel.position.y,panel.size.x,panel.size.y)
		var warning := "%s    −%d HP    %s" % [TYPES[f.get("kind","victorianVendor")],f.damage,
			"NOW" if state.tick>=f.hitTick else "%.2f s" % ((f.hitTick-state.tick)/60.0)]
		_label(panel.position.x,panel.position.y+29,warning,19,ROSE,true,HORIZONTAL_ALIGNMENT_CENTER,panel.size.x)
		stack += 1
	# DENSITY-3: Ground lane telegraphs, crisp in-flight pattern orbs, and deduplicated volley warning panels.
	var pshots: Array = state.pulse.get("patternProjectiles", [])
	if not pshots.is_empty():
		var lane_tint := Color("ffe37a") if contrast else SUN
		var lane_w := 4.0 if contrast else 2.5
		var volleys := {}
		var orb_tint := Color("ffe37a") if contrast else ROSE
		var drawn_orbs := 0
		for ps in pshots:
			var src_pt := _point(ps)
			if state.tick < int(ps.get("hitTick", 0)):
				var vid: String = String(ps.get("volleyId", ""))
				if vid and not volleys.has(vid):
					volleys[vid] = ps
				if cam.is_position_behind(src_pt):
					continue
				var end_pt := src_pt + Vector3(float(ps.vx), 0.0, float(ps.vz)) * (12.0 / 256.0)
				if cam.is_position_behind(end_pt):
					continue
				var a2 := cam.unproject_position(src_pt)
				var b2 := cam.unproject_position(end_pt)
				draw_dashed_line(a2, b2, INK, lane_w + 3.0, 10.0)
				draw_dashed_line(a2, b2, lane_tint, lane_w, 10.0)
			elif drawn_orbs < 128:
				var bolt_pt := src_pt + Vector3(0.0, 1.15, 0.0)
				if not cam.is_position_behind(bolt_pt):
					var bpos := cam.unproject_position(bolt_pt)
					draw_circle(bpos, 14, Color(orb_tint, 0.30))
					draw_circle(bpos, 9, INK)
					draw_circle(bpos, 7, orb_tint)
					draw_circle(bpos, 3.5, WHITE)
					drawn_orbs += 1
		if not enlarged:
			var v_slot := 0
			for ps in volleys.values():
				var banner_y := 272 + v_slot * 48
				_panel(788, banner_y, 344, 42)
				var vlabel := "%s    −%d HP    %.2f s" % [String(ps.get("pattern", "volley")).to_upper(),
					int(ps.get("damage", 8)), (int(ps.hitTick) - state.tick) / 60.0]
				_label(788, banner_y + 29, vlabel, 19, ROSE, true, HORIZONTAL_ALIGNMENT_CENTER, 344)
				v_slot += 1
				if v_slot >= 2:
					break
	var visible_enemies := []
	for enemy in state.pulse.enemies:
		if enemy.hp <= 0 or cam.is_position_behind(_point(enemy)):
			continue
		var locked: bool = enemy.id == state.pulse.targetId
		var tint := SUN if locked else ROSE
		var foot := cam.unproject_position(_point(enemy))
		if locked:
			draw_arc(foot,37,0.25,PI-0.25,28,SUN,4,true)
			draw_arc(foot,37,PI+0.25,TAU-0.25,28,SUN,4,true)
		if not tags.has(enemy.id):
			continue
		var plate: Rect2 = tags[enemy.id]
		# Very distant panels lose their corner precision during triangulation.
		if not plate.is_finite() or not plate.intersects(Rect2(Vector2.ZERO,size)):
			continue
		if enemy.get("disruptedUntil",0) > state.tick:
			tint = MINT
		var leader := tag_leader(foot,plate,enlarged)
		if leader.size() == 2:
			draw_line(leader[0],leader[1],INK,5,true)
			draw_line(leader[0],leader[1],tint,2,true)
		visible_enemies.append({"enemy":enemy,"plate":plate,"locked":locked,"tint":tint})
	for item in visible_enemies:
		var enemy: Dictionary = item.enemy
		var plate: Rect2 = item.plate
		var locked: bool = item.locked
		var tint: Color = item.tint
		var label := actor_label(enemy)
		if enlarged:
			var anchor: Vector2 = plate.position+Vector2(188,38)
			_panel(anchor.x-188,anchor.y-38,376,62)
			_label(anchor.x-188,anchor.y-3,label,32,tint,true,HORIZONTAL_ALIGNMENT_CENTER,376)
			_meter(anchor.x-111,anchor.y+6,222,float(enemy.hp)/enemy.maxHp,tint)
			continue
		var pos: Vector2 = plate.position+Vector2(81,42)
		_panel(pos.x-81,pos.y-42,162,43)
		_label(pos.x-81,pos.y-19,("◆ " if locked else "")+label,16,tint,true,HORIZONTAL_ALIGNMENT_CENTER,162)
		_meter(pos.x-46,pos.y-13,92,float(enemy.hp)/enemy.maxHp,tint)
	for arc in links():
		if cam.is_position_behind(arc.from) or cam.is_position_behind(arc.to):
			continue
		var start := cam.unproject_position(arc.from)
		var end := cam.unproject_position(arc.to)
		var fade: float = 0.85 if reduced else 1.0-(state.tick-arc.tick)/12.0
		var side := (end-start).normalized().orthogonal()
		var color := SUN if arc.sync else (Color("a8dbff") if arc.kind=="arcLoom" else MINT)
		var line := PackedVector2Array([start])
		for i in range(1,6):
			var distance := 7.0 if i%2 else -7.0
			if arc.kind=="chorus":
				distance = sin(PI*i/6.0)*15.0
			line.append(start.lerp(end,i/6.0) + side*distance*fade)
		line.append(end)
		draw_polyline(line,Color(INK,fade),10,true)
		draw_polyline(line,Color(color,fade),6,true)
		draw_polyline(line,Color(WHITE,fade),2,true)
		draw_circle(end,9+17*(1-fade),Color(color,fade),false,4,true)
	for hit in hit_labels(cam,tags):
		_label(hit.bounds.position.x,hit.baseline,hit.text,hit.px,SUN if hit.sync else MINT,true)
	for shot in state.pulse.projectiles:
		if not cam.is_position_behind(_point(shot)):
			var pos := cam.unproject_position(_point(shot))
			var tint := SUN if shot.sync else MINT
			draw_circle(pos,18,Color(tint,0.28))
			draw_circle(pos,10,INK)
			draw_circle(pos,8,tint)
			draw_circle(pos,4,WHITE)
	if state.player.invulnerableTicks:
		draw_arc(center,49,0,TAU,48,MINT,4,true)
	var row := 0
	for hit in wounds.values():
		if state.tick-hit.tick < 50:
			if row == 0 and not reduced:
				draw_rect(Rect2(Vector2.ZERO,size),ROSE,false,10)
			if enlarged:
				var baseline := 685-row*67
				_panel(650,baseline,620,65)
				_label(650,baseline+49,"%s    −%d HP" % [TYPES[hit.payload.kind],hit.payload.amount],48,ROSE,true,HORIZONTAL_ALIGNMENT_CENTER,620)
				row += 1
				continue
			var y := 876-row*54
			_panel(745,y,430,52)
			_label(745,y+34,"%s %s    /    −%d HP" % [TYPES[hit.payload.kind],hit.primaryId,hit.payload.amount],24,ROSE,true,HORIZONTAL_ALIGNMENT_CENTER,430)
			row += 1

func _draw():
	if state.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var p: Dictionary = state.pulse
	var c: Dictionary = state.contact
	var remaining: int = p.enemies.size()
	if cam:
		_fields(cam)
		if not state.has("nodes"):
			_objective(cam,remaining)
		elif state.has("contracts"):
			_contract_marker(cam)
		_combat(cam)
	if enlarged:
		return
	if caption and not stopped and not selection and state.terminal=="":
		var top := 219 if state.has("contracts") else 197
		_panel(605,top,710,44)
		_label(605,top+30,caption,22,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,710)
	_panel(36,32,450,147)
	draw_rect(Rect2(36,32,5,147),MINT)
	var index := Study.Arsenal.LOADOUTS.find(state.identity.loadout)
	_label(61,69,NAMES[index].to_upper(),23,MINT,true)
	_label(345,69,"%d HP" % p.hp,25,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,113)
	_meter(61,86,397,float(p.hp)/p.get("maxHp",100),MINT if p.hp>30 else ROSE)
	var trait_label: String = ["FOCUS    %d" % p.focus,"ECHO",
		"PRIMED" if p.get("primeUntil",0)>0 else "UNPRIMED","DISRUPT"][index]
	_label(61,122,trait_label,18,WHITE,true)
	_label(212,122,"SYNC   READY" if p.sync else "SYNC   —",18,SUN if p.sync else BLUE,true)
	var target := "Searching"
	for enemy in p.enemies:
		if enemy.id == p.targetId:
			target = TYPES[enemy.kind]+" "+enemy.id
	_label(61,157,"TARGET    "+target,20,WHITE,true)
	_panel(1434,32,450,147)
	var sensor := {}
	for row in c.cameras:
		if row.contact or sensor.is_empty() or (not sensor.contact and row.confidence > sensor.confidence):
			sensor = row
	var tint := SUN if sensor.contact else MINT
	_label(1458,69,c.detection.to_upper(),24,ROSE if c.exposure >= Study.Contact.HUNTED else tint,true)
	_label(1658,69,"EXPOSURE    %d" % c.exposure,19,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,200)
	_meter(1458,86,400,c.exposure/1000.0,SUN)
	if c.get("recoveryFloor",0):
		var edge: float = 1458+400*c.recoveryFloor/1000.0
		for i in range(1458,int(edge)-4,8):
			draw_line(Vector2(i,94),Vector2(i+4,86),INK,3)
		draw_rect(Rect2(edge-1,82,3,16),WHITE)
	draw_rect(Rect2(1818,82,3,16),ROSE)
	var active: String = ("CAM "+sensor.id) if sensor.contact else ("LOST "+sensor.id if sensor.confidence else "CLEAR")
	_label(1458,129,active,19,tint,true)
	_label(1610,129,"CONFIDENCE    %d" % sensor.confidence,19,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,248)
	_meter(1458,146,400,sensor.confidence/1000.0,tint)
	if not state.has("nodes"):
		_panel(617,32,686,116)
		_label(617,71,"%s    /    SIGNAL  %d/%d    •    VENDORS  %d/2" % [area.to_upper(),state.traceTicks,Study.TRACE_TICKS,2-remaining],18,BLUE,true,HORIZONTAL_ALIGNMENT_CENTER,686)
		var instruction := guidance(sensor.contact)
		_label(617,118,instruction,26,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,686)
	_panel(36,958,376,86)
	var cooldown: int = state.player.cooldownTicks
	_label(61,998,"»   DODGE",24,MINT,true)
	var key := controls.label("dodge",pad)+("" if pad else " / RMB")
	_label(230,998,"%.1f s" % (ceilf(cooldown/6.0)/10.0) if cooldown else key,21,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,153)
	_meter(61,1016,322,1.0-float(cooldown)/Study.Movement.COOLDOWN,MINT)
	if not state.has("nodes"):
		_panel(536,966,848,70)
		var hints := controls.movement(pad)+"   Move      "+controls.label("target",pad)+("   Cycle      START   Pause      Y   Retry" if pad else " / LMB   Cycle      ESC   Pause      R   Retry")
		_label(536,1010,hints,22,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,848)
	if not state.has("build"):
		_panel(1510,958,374,86)
		var mode_hint := "LB" if pad else "N"
		mode_hint += "    Trace" if state.has("nodes") else "    Network"
		_label(1535,995,mode_hint if state.tick == 0 else ("AUDIO OFF" if silent else "CIVIC SEAM   /   STUDY"),18,BLUE,true)
		_label(1535,1026,("R3" if pad else "P")+"    Choose run",20,MINT,true)
	if selection:
		_picker()
		return
	if state.has("build") and state.build.pending and not stopped:
		_offer()
		return
	if stopped or state.terminal != "":
		_result()
	elif lesson:
		var box := lesson_bounds(cam,state)
		var x := int(box.position.x)
		var y := int(box.position.y)
		_panel(x,y,768,84)
		draw_rect(Rect2(x,y,5,84),MINT)
		var lines := lesson.split("\n")
		for i in lines.size():
			_label(x+24,y+34+i*33,lines[i],24,MINT if i==0 else WHITE,true)

static func lesson_bounds(cam: Camera3D, frame: Dictionary) -> Rect2:
	# Reserve the caption strip at y 219–263 even between voice cues.
	var boxes: Array[Rect2] = [Rect2(576,274,768,84),Rect2(36,274,768,84),Rect2(1116,274,768,84)]
	return _place(cam,frame,boxes,true) if cam else boxes.front()

static func retry_hint(kind: String) -> String:
	match kind:
		"interceptorDrone": return "Move sideways as the Drone marks its line."
		"sutroSignalWitch": return "Step across the line before the Witch fires."
		"cableCarCorrelator": return "Clear the lane sideways and let the car pass."
		"autonomousInformant": return "Slip behind the Informant to escape its arc."
		"relayWarden": return "Leave the wide circle before the Warden strikes."
		"victorianVendor": return "Keep moving out of the Vendor’s marked circle."
		"fogAnalyticsCloud": return "Escape the Fog ring to avoid extra Exposure."
		"improperSearchDaemon": return "Aim for the clear center or get outside the ring."
		"algorithmicModerate": return "Sidestep the line or dodge out of the circle."
	return "Leave the marked zone before impact."

func _result():
	draw_rect(Rect2(Vector2.ZERO,size),Color("04152187"))
	if stopped:
		_panel(504,774,912,158)
		var keys := ["↑","↓","←","→"] if pad else ["T","F","C","H"]
		_label(550,818,keys[0]+"   Text 100%           "+keys[1]+"   Motion and flashes   "+("Reduced" if reduced else "Full"),25,WHITE,true)
		_label(550,862,keys[2]+"   Captions "+("On" if captions else "Off")+"           "+keys[3]+"   Quality   "+quality.capitalize(),25,WHITE,true)
		_label(550,906,mixer(mix,pad),25,WHITE,true)
	_panel(504,315,912,450)
	var title := "Run paused"
	var help := "Release movement before resuming."
	var detail := "Keep moving to avoid red attack circles."
	var tint := SUN
	match state.terminal:
		"extracted":
			title = "Extracted"
			help = state.extraction.active.capitalize()+"   •   Both bosses defeated"
			detail = "Time   %.2f s      HP   %d      Exposure   %d" % [state.tick/60.0,state.pulse.hp,state.contact.exposure]
			tint = MINT
		"clear":
			title = "Signal delivered"
			help = "Both Vendors defeated. You returned Hidden."
			detail = "Time   %.2f seconds" % (state.tick/60.0)
			tint = MINT
		"death":
			title = "Courier down"
			var hit: Dictionary = state.pulse.lastDamage
			help = "%s %s dealt the final %d damage." % [TYPES[hit.kind],hit.sourceId,hit.amount]
			detail = retry_hint(hit.kind)
			tint = ROSE
		"lockdown":
			title = "Lockdown"
			help = "Exposure reached %d." % state.contact.exposure
			detail = "Leave the field after half a second to recover."
			tint = ROSE
	draw_rect(Rect2(504,315,912,5),tint)
	_label(560,388,NAMES[Study.Arsenal.LOADOUTS.find(state.identity.loadout)].to_upper()+run_label,20,tint,true)
	_label(560,475,title,58,WHITE,true)
	_label(560,541,help,27,WHITE)
	_label(560,589,detail,24,BLUE)
	var actions := "Y   Retry      BACK   Sound      B   Quit" if pad else "R   Retry       M   Sound       Q   Quit"
	if state.terminal == "":
		actions = ("START   Resume      " if pad else "ESC   Resume      ")+actions
	_label(560,705,actions,23,MINT,true)
	_label(560,744,record,21,SUN,true)
	_label(560,623,("R3" if pad else "P")+"   Loadout and run modes",20,BLUE,true)
	_label(560,656,("LB" if pad else "N") + ("   Start Residential trace" if state.has("nodes") else "   Start network practice"),21,BLUE,true)

static func heading(setup: Dictionary, _controller: bool) -> String:
	var scope := "LOCAL" if setup.get("eligible",false) else "UNRANKED"
	match setup.get("mode",""):
		"tutorial": return "FIELD TRAINING     /     GUIDED RUN     /     NO SAVE"
		"daily":
			return "DAILY     /     "+setup.date+" UTC     /     "+scope
		"quick","standard":
			return scope+"     /     SEED "+setup.seed
	return "SQUAD PRACTICE     /     NO SAVE OR UNLOCKS"

static func level_text(setup: Dictionary) -> String:
	if setup.get("mode")=="tutorial":
		return "Chorus    •    Assist"
	if setup.get("mode")=="daily":
		return "Normal    •    Fixed for Daily"
	return "↑ ↓    "+["Assist","Normal","Hard"][setup.difficulty]

static func practice_mode(setup: Dictionary) -> String:
	match setup.get("mode",""):
		"tutorial": return "Tutorial   •   Learn to dodge, break contact and extract"
		"quick": return "Quick   •   Take the shortcut to Civic Plaza"
		"standard": return "Standard   •   Cross seven districts and extract"
		"daily": return "Daily   •   Seven districts on today's shared route"
	if setup.get("contracts",false):
		return "Contracts   •   Core and timed side objectives"
	return "Workshop   •   Earn upgrades" if setup.workshop else "Patrol   •   Fixed kit"

# Shared design-space rectangles for painting and pointer input. The viewport
# already maps window pixels into the 1920 x 1080 canvas.
const FOOTER := [KEY_RIGHT, KEY_ENTER, KEY_K, KEY_ESCAPE]

static func picker_rect(key: int, big: bool) -> Rect2:
	if key >= KEY_1 and key <= KEY_4:
		var i := key-KEY_1
		return Rect2(i*480,164,480,110) if big else Rect2(464+i*250,359,240,64)
	if key in FOOTER:
		var i := FOOTER.find(key)
		return Rect2(i*480+4,950,472,120) if big else Rect2(464+i*250,767,240,60)
	match key:
		KEY_G:
			return Rect2(1400,16,500,132) if big else Rect2(1204,262,250,62)
		KEY_DOWN:
			return Rect2(0,550,1920,170) if big else Rect2(464,596,490,72)
		KEY_TAB:
			return Rect2(0,720,1920,140) if big else Rect2(464,672,990,46)
		KEY_HOME:
			return Rect2(0,860,480,80) if big else Rect2(464,721,200,42)
	return Rect2()

static func picker_key(setup: Dictionary, point: Vector2, big: bool) -> int:
	var mode: String = setup.get("mode","")
	for key in [KEY_ENTER,KEY_K,KEY_ESCAPE,KEY_HOME,KEY_TAB]:
		if picker_rect(key,big).has_point(point):
			return key
	if mode == "tutorial":
		return -1
	if mode in ["quick","standard"] and picker_rect(KEY_G,big).has_point(point):
		return KEY_G
	if mode != "daily" and picker_rect(KEY_DOWN,big).has_point(point):
		return KEY_DOWN
	for i in (3 if setup.get("locked",false) else 4):
		if picker_rect(KEY_1+i,big).has_point(point):
			return KEY_1+i
	return KEY_RIGHT if picker_rect(KEY_RIGHT,big).has_point(point) else -1

static func footer_text(controller: bool) -> Array:
	if controller:
		return ["D-pad   Kit","A   Start","BACK   Controls","B   Back"]
	return ["← →   Kit","Enter   Start","K   Controls","Esc   Back"]

func _picker_button(key: int, text: String, px: int, tint: Color, active := false):
	var box := picker_rect(key,false)
	draw_rect(box,MINT if active else LINE)
	var font_y := (bold.get_ascent(px)-bold.get_descent(px))*0.5
	_label(box.position.x,box.get_center().y+font_y,text,px,INK if active else tint,true,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)

func _picker():
	draw_rect(Rect2(Vector2.ZERO,size),Color("041521be"))
	_panel(400,225,1120,630)
	draw_rect(Rect2(400,225,1120,6),MINT)
	_label(464,305,heading(selection,pad),24,MINT,true)
	if selection.get("mode") in ["quick","standard"]:
		_picker_button(KEY_G,("Y" if pad else "G")+"   New seed",24,MINT)
	var index: int = selection.kit
	for i in 4:
		var locked: bool = i==3 and selection.get("locked",false)
		_picker_button(KEY_1+i,"Loom locked" if locked else NAMES[i],26,BLUE if locked else WHITE,index==i)
	_label(464,499,TRAITS[index],28,WHITE,true)
	_label(464,550,"Auto-fire    •    %d m range    •    %s" % [RANGES[index],BRIEF[index]],24,BLUE)
	_picker_button(KEY_DOWN,level_text(selection),32,SUN)
	_picker_button(KEY_TAB,("X" if pad else "TAB")+"   Mode     /     "+practice_mode(selection),24,MINT)
	_picker_button(KEY_HOME,"LB   Title" if pad else "Home   Title",22,BLUE)
	if selection.get("locked",false):
		_label(700,749,"Extract on Standard to unlock Arc Loom",22,BLUE,true)
	var labels := footer_text(pad)
	for i in FOOTER.size():
		_picker_button(FOOTER[i],labels[i],24,MINT,FOOTER[i]==KEY_ENTER)

func _danger(cam: Camera3D, f: Dictionary):
	var shape: String = f.get("shape","disk")
	if shape == "ring":
		var outer := forecast_polygon(cam,f)
		var core := f.duplicate()
		core.radius = f.innerRadius
		var inner := forecast_polygon(cam,core)
		for i in outer.size():
			var j := (i+1)%outer.size()
			draw_colored_polygon(PackedVector2Array([outer[i],outer[j],inner[j],inner[i]]),Color(ROSE,0.26))
		_outline(outer,ROSE,4)
		_outline(inner,ROSE,4)
		if f.get("kind")=="improperSearchDaemon":
			# Keep both inclusive damage edges red. A dashed inset marks the
			# clear center without implying protection from other actors.
			core.radius = f.innerRadius*0.78
			var inset := forecast_polygon(cam,core)
			for i in range(0,inset.size(),8):
				var dash := inset.slice(i,i+5)
				draw_polyline(dash,INK,8,true)
				draw_polyline(dash,MINT,4,true)
		return
	var points := PackedVector2Array()
	if shape == "disk":
		points = forecast_polygon(cam,f)
	else:
		var a := Vector2(f.frontX,f.frontZ) if shape=="line" else Vector2(f.originX,f.originZ)
		var b := Vector2(f.x,f.z)
		var heading := (b-a).angle()
		for side in (2 if shape == "line" else 1):
			for i in 33:
				var angle := heading+PI*(side-0.5+i/32.0)
				var point := (b if shape == "line" and side == 0 else a)+Vector2.from_angle(angle)*float(f.radius)
				points.append(cam.unproject_position(Vector3(point.x,f.y,point.y)/256.0))
		if shape == "line" and state.tick >= f.hitTick and f.has("frontX"):
			var tip := Vector3(f.frontX,f.y,f.frontZ)/256.0
			draw_circle(cam.unproject_position(tip),10,SUN)
	draw_colored_polygon(points,Color(ROSE,0.26))
	_outline(points,ROSE,4)

static func offer_rect(row: int, big: bool) -> Rect2:
	return Rect2(0,214+row*244,1920,232) if big else Rect2(302,346+row*143,1316,132)

func _offer():
	draw_rect(Rect2(Vector2.ZERO,size),Color("041521bd"))
	_panel(245,178,1430,720)
	var build: Dictionary = state.build
	var title: String = {"branch":"Pick a countermeasure","specialization":"Choose a specialization",
		"perk":"Choose a perk","optional":"Choose a reward"}[build.pending]
	_label(301,260,title,46,WHITE,true)
	_label(301,309,"CHECKPOINT   %02d     /     TIME FROZEN" % state.checkpoint.clears,22,BLUE,true)
	for i in build.options.size():
		var id: String = build.options[i]
		var box := offer_rect(i,false)
		var y := box.position.y
		var active: bool = i == cursor
		draw_rect(box,MINT if active else LINE)
		var tint := INK if active else WHITE
		_label(330,y+46,Study.Choices.title(id),30,tint,true)
		draw_multiline_string(ThemeDB.fallback_font,Vector2(330,y+83),Study.Choices.description(id),
			HORIZONTAL_ALIGNMENT_LEFT,1255,23,-1,tint)
	var hints := "D-PAD   Browse       A   Equip       B   Pause" if pad else "↑ ↓   Browse       ENTER   Equip       ESC   Pause"
	_label(302,834,hints,25,MINT,true)
