extends Control
var custom := false
const DISRUPT_TICKS := preload("res://tribunal.gd").DISRUPT_TICKS

# Interrupt resolves before pulse damage, so the impact tick counts.
static func relay_in_time(boss: Dictionary, tick: int) -> bool:
	if not boss.relayOpen:
		return false
	var forecast: Dictionary = boss.get("forecast",{})
	return forecast.is_empty() or forecast.dueTick-tick >= DISRUPT_TICKS-boss.hold

const Study := preload("res://encounter.gd")
const Notes := preload("res://field_notes.gd")
## Read-only projection. All world positions are kernel Q8, including field edges.
static func visible_strips(snapshot: Dictionary) -> Array:
	var out := []
	var surface: String = snapshot.get("player",{}).get("surface","")
	if not surface:
		return out
	var node_map := {}
	for node in snapshot.get("nodes",{}).get("nodes",[]):
		node_map[node.id] = node
	for strip in snapshot.get("strips",[]):
		if strip.get("surface","") != surface:
			continue
		var row: Dictionary = strip.duplicate()
		var reader_id: String = strip.get("reader","")
		var reader_node: Dictionary = node_map.get(reader_id,{})
		row["reader"] = reader_id
		row["status"] = reader_node.get("status","active")
		row["until"] = reader_node.get("until",0)
		if reader_node.has("x") and reader_node.has("z"):
			row["reader_pos"] = Vector3(reader_node.x,reader_node.get("y",strip.get("y",0)),reader_node.z)
		out.append(row)
	return out

# Offer a crossing lesson on approach, while the linked Camera can still shut.
static func nearby_reader(snapshot: Dictionary) -> String:
	if not snapshot.has("strips"):
		return ""
	for strip in visible_strips(snapshot):
		if strip.status != "active" or not strip.has("reader_pos"):
			continue
		var feet := Vector2(snapshot.player.x,snapshot.player.z)
		var nearest := Vector2(clampi(snapshot.player.x,strip.x0,strip.x1),strip.z)
		if feet.distance_to(nearest) <= 14 * 256:
			return strip.reader
	return ""

func strip_quad(cam: Camera3D, strip: Dictionary, half_z := 64) -> PackedVector2Array:
	if half_z <= 0 or not (strip.has("x0") and strip.has("x1") and strip.has("y") and strip.has("z")) or strip.x0 == strip.x1:
		return PackedVector2Array()
	var quad := PackedVector2Array()
	for v in [Vector3(strip.x0,strip.y,strip.z-half_z), Vector3(strip.x1,strip.y,strip.z-half_z),
			Vector3(strip.x1,strip.y,strip.z+half_z), Vector3(strip.x0,strip.y,strip.z+half_z)]:
		if cam.is_position_behind(v / 256.0):
			return PackedVector2Array()
		var pt := cam.unproject_position(v / 256.0)
		if not pt.is_finite():
			return PackedVector2Array()
		quad.append(pt)
	if quad.size() < 4 or Geometry2D.triangulate_polygon(quad).is_empty():
		return PackedVector2Array()
	return quad

# Only a forecast or an already announced, live car may supply a bearing.
# A projected intersection guides steering. Only transitPriority confirms it.
# The crossing plane may be exactly on an endpoint. The car moves through
# integer Q8 positions, so test only the adjacent pair that spans the plane.
@warning_ignore("integer_division")
static func _axle(a: Dictionary, b: Dictionary, strip: Dictionary, locked: bool) -> Dictionary:
	if a.z==b.z or (a.z<strip.z and b.z<strip.z) or (a.z>strip.z and b.z>strip.z) or a.z==strip.z:
		return {"aligned":false}
	if locked and b.has("endTick") and b.has("hitTick") and b.has("originZ") and b.has("originX"):
		var span:=absi(b.z-b.originZ)
		var steps: int=b.endTick-b.hitTick+1
		if span<=0 or steps<=0:return {"aligned":false}
		var k: int=(absi(strip.z-b.originZ)*steps+span-1)/span
		if k<1 or k>steps:return {"aligned":false}
		var next: Dictionary
		for step in [k-1,k]:
			var at:={"surface":b.surface,"x":b.originX+(b.x-b.originX)*int(step)/steps,
				"z":b.originZ+(b.z-b.originZ)*int(step)/steps}
			if step==k:next=at
			else:a=at
		b=next
	if a.z==b.z:return {"aligned":false}
	var ratio:=float(strip.z-a.z)/float(b.z-a.z)
	return {"aligned":preload("res://roles.gd").crossed(a,b,strip),
		"point":Vector3(lerpf(a.x,b.x,ratio),strip.y,strip.z)/256.0}

static func car_path(frame: Dictionary, strip: Dictionary) -> Dictionary:
	if strip.status!="active" or strip.surface!=frame.player.surface or not strip.reader:return {}
	var origin: Dictionary
	var target: Dictionary=frame.player
	var committed:=false
	var stopped:={}
	for shot in frame.pulse.get("forecasts",[]):
		if shot.get("kind")!="cableCarCorrelator" or shot.get("surface")!=strip.surface:continue
		if shot.has("sourceId"):stopped[shot.sourceId]=true
		if shot.get("spent",false) or shot.get("tripped",false):continue
		if not shot.has("frontX") or not shot.has("frontZ") or not shot.has("x") or not shot.has("z"):continue
		origin={"surface":shot.surface,"x":shot.frontX,"z":shot.frontZ}
		target=shot
		committed=true
		break
	if origin.is_empty():
		var announced: Dictionary=frame.get("director",{}).get("pending",{})
		if announced.get("kind")=="cableCarCorrelator" and announced.surface==strip.surface:
			origin=announced
		else:
			for actor in frame.pulse.get("enemies",[]):
				if actor.get("kind")!="cableCarCorrelator" or actor.id in stopped or actor.hp<=0:continue
				if actor.get("surface")==strip.surface and frame.tick>=actor.get("disruptedUntil",0) and frame.tick>=actor.get("stillUntil",0):
					origin=actor
					break
	if origin.is_empty() or not origin.has("x") or not origin.has("z"):return {}
	# Sight along one walking step of the present heading. This is a
	# conditional sight, never a simulation of terrain or of future AI.
	# A warning replaces it completely, including its swept integer edge.
	if not committed and target.has("facingX") and target.has("facingZ") and not target.get("dodgeTicks",0):
		var heading:=Vector2(target.facingX,target.facingZ).limit_length(127.0)/127.0
		var step:=heading*float(Study.Movement.SPEED)/Study.Movement.HZ
		target={"surface":target.surface,"x":target.x+roundi(step.x),"z":target.z+roundi(step.y)}
	var path:=_axle(origin,target,strip,committed)
	if not committed:
		var side:float=path.point.x*256.0 if path.has("point") else target.x
		path["correction"]="left" if side>strip.x1 else ("right" if side<strip.x0 else "across")
	path.merge({"from":Vector3(origin.x,strip.y,origin.z)/256.0,"to":Vector3(target.x,strip.y,target.z)/256.0,
		"locked":committed,"id":strip.id})
	return path

static func coached(frame:Dictionary, mode:String) -> bool:
	return frame.has("strips") and (frame.player.surface=="22" or mode in ["tutorial","quick"])

var operation:=""
func _alignment(cam: Camera3D, strip: Dictionary):
	var cue:=car_path(state,strip)
	if cue.is_empty() or cam.is_position_behind(cue.from) or cam.is_position_behind(cue.to):return
	var a:=cam.unproject_position(cue.from)
	var b:=cam.unproject_position(cue.to)
	if a.distance_squared_to(b)<400:return
	var dye:=WHITE if cue.aligned else SUN
	# Keep a headlamp in the play area when the car leaves the frame.
	var play:=Rect2(48,211 if enlarged else 166,1824,610 if enlarged else 689)
	if not play.has_point(a):
		var d:=(a-Vector2(960,540)).normalized()
		var t:=minf(912.0/maxf(0.001,absf(d.x)),(play.end.y-540 if d.y>=0 else 540-play.position.y)/maxf(0.001,absf(d.y)))
		var hub:=Vector2(960,540)+d*t
		var rim:=d.orthogonal()*20
		draw_circle(hub,19,INK)
		draw_circle(hub,13,SUN,false,4,true)
		draw_circle(hub,6,WHITE)
		var rake:=PackedVector2Array([hub-rim-d*12,hub-d*29,hub+rim-d*12])
		draw_polyline(rake,INK,10,true)
		draw_polyline(rake,dye,4,true)
	# A dashed conditional axis becomes a solid axle line only at lock.
	if cue.locked:
		draw_line(a,b,INK,5,true)
		draw_line(a,b,dye,2,true)
	else:
		draw_dashed_line(a,b,INK,5,11)
		draw_dashed_line(a,b,dye,2,11)
	if not cue.has("point"):return
	var mark:=cam.unproject_position(cue.point)
	# The receiver sits on the strip. A missed axis ends beside it,
	# separated from the broad damage capsule even without color.
	var receive:=cue.point as Vector3
	receive.x=clampf(receive.x,strip.x0/256.0,strip.x1/256.0)
	var notch:=cam.unproject_position(receive)
	var along:=(cam.unproject_position(receive+Vector3.RIGHT)-notch).normalized()
	var normal:=along.orthogonal()
	for k in [-1,1]:
		var lip:Vector2=notch+along*k*22
		var bracket:=PackedVector2Array([lip-along*k*9-normal*14,lip-normal*14,lip+normal*14,lip-along*k*9+normal*14])
		draw_polyline(bracket,INK,8,true)
		draw_polyline(bracket,MINT,3,true)
	if cue.aligned:
		var pin:=PackedVector2Array([mark+Vector2.UP*12,mark+Vector2.RIGHT*12,mark+Vector2.DOWN*12,mark+Vector2.LEFT*12,mark+Vector2.UP*12])
		draw_polyline(pin,INK,8,true)
		draw_polyline(pin,dye,3,true)
	else:
		if not cue.locked and coached(state,operation) and mark.distance_to(notch)>38:
			var toward:=(notch-mark).normalized()
			var tip:=notch-toward*26-normal*24
			var arrow:=PackedVector2Array([tip-toward*11+normal*8,tip,tip-toward*11-normal*8])
			draw_polyline(arrow,INK,8,true)
			draw_polyline(arrow,SUN,4,true)
		for sign_x in [-1,1]:
			var arm:=Vector2(sign_x*9,9)
			draw_line(mark-arm,mark+arm,INK,7,true)
			draw_line(mark-arm,mark+arm,dye,3,true)

func _strips(cam: Camera3D):
	for strip in visible_strips(state):
		var status: String = strip.status
		var tint := SUN if status == "suppressed" else (MINT if status == "active" else LINE)
		var quad := strip_quad(cam,strip)
		if quad.size() == 4:
			draw_colored_polygon(quad,Color(INK,0.74 if contrast else 0.54))
			_outline(quad,tint,2.5)
			var a := Vector3(strip.x0,strip.y,strip.z) / 256.0
			var b := Vector3(strip.x1,strip.y,strip.z) / 256.0
			if not cam.is_position_behind(a) and not cam.is_position_behind(b):
				var sa := cam.unproject_position(a)
				var sb := cam.unproject_position(b)
				draw_line(sa,sb,Color.BLACK if contrast else INK,7 if contrast else 5,true)
				draw_line(sa,sb,tint,4 if contrast else 2.5,true)
				for i in range(1,5):
					var t := float(i) / 5.0
					var c := a.lerp(b,t)
					var w0 := c + Vector3(0.0,0.0,-0.22)
					var w1 := c + Vector3(0.0,0.0,0.22)
					if not cam.is_position_behind(w0) and not cam.is_position_behind(w1):
						draw_line(cam.unproject_position(w0),cam.unproject_position(w1),tint,3 if contrast else 2,true)
				for end_pt in [sa,sb]:
					draw_circle(end_pt,6,Color.BLACK if contrast else INK)
					draw_circle(end_pt,3.5,tint)
		if status == "destroyed" or not (strip.has("x0") and strip.has("x1") and strip.has("y") and strip.has("z")):
			continue
		if status=="active": _alignment(cam,strip)
		var mid_world := Vector3((strip.x0+strip.x1)*0.5,strip.y,strip.z) / 256.0
		var has_target := false
		var target_world := Vector3.ZERO
		var reader_id: String = strip.get("reader","")
		if reader_id and lenses.has(reader_id):
			target_world = lenses[reader_id]
			has_target = true
		elif strip.has("reader_pos"):
			target_world = strip.reader_pos / 256.0
			has_target = true
		if has_target and not cam.is_position_behind(mid_world) and not cam.is_position_behind(target_world):
			var p0 := cam.unproject_position(mid_world)
			var p1 := cam.unproject_position(target_world)
			if status == "suppressed":
				draw_line(p0,p1,Color.BLACK if contrast else INK,6 if contrast else 4.5,true)
				draw_line(p0,p1,SUN,3.5 if contrast else 2.2,true)
				draw_circle(p1,11,Color.BLACK if contrast else INK)
				draw_circle(p1,8,SUN,false,3,true)
				draw_line(p1-Vector2(10,0),p1+Vector2(10,0),INK,8,true)
				draw_line(p1-Vector2(10,0),p1+Vector2(10,0),SUN,4,true)
			else:
				draw_dashed_line(p0,p1,Color.BLACK if contrast else INK,6.0 if contrast else 4.5,10)
				draw_dashed_line(p0,p1,Color(MINT,0.95 if contrast else 0.80),3.0 if contrast else 2.0,10)
			draw_circle(p0,5,Color.BLACK if contrast else INK)
			draw_circle(p0,3,tint)
			# A physical stamp on each end is paired with a directional link.
			# Only a real Priority event can send the bright confirmation.
			var link := (p1-p0).normalized()
			if p0.distance_to(p1)>72:
				var travel := 0.5
				if not reduced and _trip.get("id")==reader_id and state.tick>=_trip.tick and state.tick<_trip.tick+18:
					travel = lerpf(0.10,0.94,(state.tick-_trip.tick)/18.0)
				var head := p0.lerp(p1,travel)
				var span := link.orthogonal()*9
				var arrow := PackedVector2Array([head-link*6+span,head+link*6,head-link*6-span])
				draw_polyline(arrow,INK,9,true)
				draw_polyline(arrow,tint,4,true)
			# Identify the real switch on the tread. A dashed link is idle.
			# Only a recorded sweep changes it to a timed acknowledgement.
			var is_trip: bool = _trip.get("id")==reader_id and state.tick>=_trip.tick and state.tick<_trip.until and strip.until==_trip.until
			var shield := p0+Vector2(-1 if p0.x<960 else 1,0)*49+Vector2(0,-26)
			var stamp: String = strip.get("id","")
			if is_trip:
				stamp += "  %.1f s" % (ceilf((_trip.until-state.tick)/6.0)/10.0)
			var px := 32 if enlarged else 18
			var size_px := Vector2(bold.get_string_size(stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+20,px+12)
			var tile := Rect2(shield-size_px/2,size_px)
			var lane := LARGE_FIELD if enlarged else STANDARD_FIELD
			var safe := lane.encloses(tile) and not tile.grow(54).has_point(cam.unproject_position(_point(state.player)))
			for shot in state.pulse.forecasts:
				if not safe or shot.get("spent",false) or not shot.has("x"): continue
				var point := cam.unproject_position(_point(shot))
				var front := Vector3(shot.get("frontX",shot.x),shot.y,shot.get("frontZ",shot.z))/256.0
				if _segment_hits_rect(cam.unproject_position(front),point,tile.grow(21)): safe = false
			if safe and stamp:
				_panel(tile.position.x,tile.position.y,tile.size.x,tile.size.y,INK)
				_label(tile.position.x,shield.y+px*0.34,stamp,px,tint,true,HORIZONTAL_ALIGNMENT_CENTER,tile.size.x)
			if status=="suppressed" and _trip.get("id")==reader_id and state.tick>=_trip.tick and state.tick<_trip.until:
				var remaining: float = float(_trip.until-state.tick)/maxi(1,_trip.until-_trip.tick)
				draw_arc(p1,20,-PI*0.5,PI*1.5,36,INK,8,true)
				draw_arc(p1,20,-PI*0.5,TAU*remaining-PI*0.5,36,SUN,5,true)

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
var lenses := {}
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
var incident := {}
var run_label := ""
var selection := {}
var cursor := 0
const NAMES := ["Civic Pulse","Chorus","Afterimage","Arc Loom"]
const TYPES := {"interceptorDrone":"Drone","autonomousInformant":"Informant",
	"fogAnalyticsCloud":"Fog","victorianVendor":"Vendor","relayWarden":"Warden",
	"sutroSignalWitch":"Witch","cableCarCorrelator":"Cable Car","improperSearchDaemon":"Daemon",
	"algorithmicModerate":"Moderate"}
const TRAITS := ["Hit one foe 3 times in a row for +5 damage.",
	"Echo 4 damage to an alerted foe within 4 m.",
	"Dodge 3 m or leave all fields after 0.2 s of contact.",
	"Disrupt up to 2 more alerted foes within 3 m."]
const RANGES := [12,11,12,8]
const BRIEF := ["Focus expires after 3 s","Unused echoes hit the first foe","Next shot at an enemy within 1.5 s gets +4","Sync marks chained foes"]
var area := ""
var district_names := []

# Creator labels stay out of the WorldRecipe. Bound long labels in the HUD
# so the adjacent threat counts and time remaining retain their space.
static func district_label(names: Array, index: int, fallback: String, width := 300) -> String:
	if index < 0 or index >= names.size():
		return fallback
	var title: String = names[index]
	var font := ThemeDB.fallback_font
	if font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x <= width:
		return title
	while title and font.get_string_size(title+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,20).x > width:
		title = title.left(title.length()-1)
	return title+"…"

static func exit_label(names: Array, kind: String) -> String:
	return district_label(names,{"phoenixSteps":6,"serviceGate":3,"transitExit":1}.get(kind,-1),kind.capitalize())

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

var _received := {}
var _trip := {}

func delivery_marker(tick: int) -> String:
	return _received.id if _received and tick>=_received.tick and tick<_received.tick+48 else ""

func clear_feedback():
	_received.clear()
	_trip.clear()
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
		if event.eventType=="alertDelivered":
			var first: bool = event.payload.get("hop",1)==1
			if first or not _received.get("first",false) or delivery_marker(event.tick)=="":
				_received = {"id":event.secondaryId,"tick":event.tick,"first":first}
		if event.eventType=="transitPriority":
			_trip = {"id":event.secondaryId,"tick":event.tick,"until":event.payload.until}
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
	if state.has("strips"):
		var ui := _street_layout(cam,state,enlarged)
		blocked.append_array(ui.occupied)
		blocked.append_array(ui.guides.values())
		if state.has("nodes"):
			blocked.append_array(device_panels(cam,state,enlarged,true).values())
		if not enlarged:
			blocked.append_array(warning_panels(cam,state,tags))
	elif enlarged:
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
			var text := prefix+("BLOCKED" if event.payload.amount==0 else "−%d" % event.payload.amount)
			var px := 52 if enlarged else 26
			var extent := bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
			var center := anchor.x
			var baseline := anchor.y-14
			if not enlarged:
				# Follow a displaced plate, retaining the hit site for defeated actors.
				var top := maxf(STANDARD_TAG_FLOOR,anchor.y-42)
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
				if state.has("strips"):
					var place := _street_slot(bounds,LARGE_FIELD,blocked)
					if place.has_area(): bounds = place
				else:
					bounds = _clear_plate(bounds,blocked,LARGE_FIELD,0)
				blocked.append(bounds.grow(4))
				baseline = bounds.position.y+bold.get_ascent(px)
			elif state.has("strips"):
				if not _vacant(bounds,blocked):
					var alternative := _street_slot(bounds,STANDARD_FIELD,blocked)
					if alternative.has_area():
						bounds = alternative
						baseline = bounds.position.y+bold.get_ascent(px)
				blocked.append(bounds.grow(4))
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
	blocked.append(STANDARD_CAPTION)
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

var lure_at:=Vector3.INF

func _reports(cam: Camera3D):
	var p: Dictionary = state.player
	var ghost: Dictionary = state.contact.get("ghost",{})
	if p.get("invulnerableTicks",0) > 0 and not state.has("strips"):
		draw_circle(cam.unproject_position(_point(p)),44,WHITE,false,4,true)
	if state.tick < ghost.get("concealedUntil",0):
		var center := cam.unproject_position(_point(p))
		for i in 8:
			draw_arc(center,54,PI*i/4,PI*(i+0.54)/4,7,INK,8,true)
			draw_arc(center,54,PI*i/4,PI*(i+0.54)/4,7,MINT,4,true)
	var decoy: Dictionary = ghost.get("decoy",{})
	if decoy and decoy.surface == p.surface and state.tick < decoy.expiresTick:
		var foot := cam.unproject_position(lure_at if lure_at.is_finite() else Vector3(decoy.x,p.y,decoy.z)/256.0)
		_outline(PackedVector2Array([foot+Vector2.UP*51,foot+Vector2.RIGHT*23,foot+Vector2.DOWN*14,foot+Vector2.LEFT*23]),MINT,3)
		for dot in [-1,1]:
			draw_circle(foot+Vector2(dot*6,-10),4,WHITE)
	var recipient := delivery_marker(state.tick)
	if recipient and lenses.has(recipient) and not cam.is_position_behind(lenses[recipient]):
		var rx := cam.unproject_position(lenses[recipient])
		var check := PackedVector2Array([rx+Vector2(-10,-19),rx+Vector2(0,-10),rx+Vector2(18,-32)])
		draw_polyline(check,INK,10,true)
		draw_polyline(check,SUN,5,true)
	for packet in state.contact.get("alerts",{}).get("pending",[]):
		if packet.hop != 1 or not lenses.has(packet.from) or not lenses.has(packet.to):
			continue
		if not state.contact.cameras.any(func(c): return c.id==packet.from and c.surface==p.surface):
			continue
		var start := cam.unproject_position(lenses[packet.from])
		var end := cam.unproject_position(lenses[packet.to])
		draw_dashed_line(start,end,Color(SUN,0.7),2,8)
		var pos := start.lerp(end,0.50 if reduced else clampf(1.0-(packet.dueTick-state.tick)/Study.Contact.Alerts.DELAY,0,1))
		draw_rect(Rect2(pos-Vector2(7,7),Vector2(14,14)),INK)
		draw_rect(Rect2(pos-Vector2(5,5),Vector2(10,10)),SUN)
	var last: Dictionary = state.get("director",{}).get("reports",{}).get(p.surface,{})
	if last and state.tick < last.expiresTick:
		var pos := cam.unproject_position(Vector3(last.x,p.y,last.z)/256.0)
		draw_arc(pos,18,0,TAU,24,SUN,2,true)
		for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(pos+d*14,pos+d*24,SUN,3)
	for e in state.pulse.enemies:
		if e.get("mode","")=="investigation" and e.surface==p.surface:
			var goal := cam.unproject_position(Vector3(e.goalX,p.y,e.goalZ)/256.0)
			draw_dashed_line(cam.unproject_position(_point(e)),goal,Color("f9d999a6"),2,7)
			draw_circle(goal,6,SUN,false,2,true)

# Bound both families of parallel marks to the same authoritative spans.
# Where the two rosettes overlap, this naturally produces a crosshatch.
static func sight_hatch(rect: Dictionary, mirror: bool) -> PackedVector2Array:
	var pairs := PackedVector2Array()
	var sign_x := -1 if mirror else 1
	var low: int = -rect.x1 if mirror else rect.x0
	var high: int = -rect.x0 if mirror else rect.x1
	var left: int = low-rect.z1
	for k in range(left+posmod(-left,384),high-rect.z0,384):
		var z0 := maxi(rect.z0,low-k)
		var z1 := mini(rect.z1,high-k)
		if z1<=z0: continue
		pairs.append(Vector2(sign_x*(k+z0),z0))
		pairs.append(Vector2(sign_x*(k+z1),z1))
	return pairs

func _fields(cam: Camera3D):
	_reports(cam)
	for sensor in state.contact.cameras:
		if sensor.surface != state.player.surface or sensor.field.is_empty():
			continue
		var tint := Color("ffb53b") if sensor.contact else Color("40cedd")
		for rect in sensor.field:
			var corners_visible := true
			for corner in [Vector3(rect.x0,sensor.y,rect.z0), Vector3(rect.x1,sensor.y,rect.z0),
					Vector3(rect.x1,sensor.y,rect.z1), Vector3(rect.x0,sensor.y,rect.z1)]:
				if cam.is_position_behind(corner / 256.0):
					corners_visible = false
					break
			if corners_visible:
				var polygon := field_polygon(cam,rect,sensor.y)
				if polygon.size() >= 3 and not Geometry2D.triangulate_polygon(polygon).is_empty():
					draw_colored_polygon(polygon,Color(tint,0.14 if sensor.contact else 0.095))
			if sensor.contact and corners_visible:
				var marks := sight_hatch(rect,int(sensor.id)%2==0)
				for j in range(0,marks.size(),2):
					var a := Vector3(marks[j].x,sensor.y,marks[j].y)/256.0
					var b := Vector3(marks[j+1].x,sensor.y,marks[j+1].y)/256.0
					draw_line(cam.unproject_position(a),cam.unproject_position(b),Color(tint,0.43),2,true)
		var rim := field_perimeter(cam,sensor.field,sensor.y,sensor.contact)
		var distant:bool=not contrast and not sensor.contact and state.has("strips") and state.get("extraction",{}).get("active","")!=""
		draw_multiline(rim.edges,Color.BLACK if contrast else (Color(INK,0.79) if distant else INK),12 if contrast else (4 if distant else 7),true)
		if sensor.contact:
			draw_multiline(rim.edges,tint,9 if contrast else 7,true)
			draw_multiline(rim.edges,INK,3,true)
		if not rim.dashes.is_empty():
			draw_multiline(rim.dashes,tint,8 if contrast else (2.5 if distant else 4),true)
		var pos := cam.unproject_position(_point(sensor))
		if lenses.has(sensor.id):
			var lens := cam.unproject_position(lenses[sensor.id])
			draw_line(lens,pos,Color(tint,0.66),1.8,true)
			var anchor:=lens
			if state.has("strips") and rim.edges.size()>=2:
				# Terminate on the clipped perimeter, including the actual
				# shadow behind a grille. Never project through a blind spot.
				anchor=rim.edges[0]
				for j in range(0,rim.edges.size(),2):
					var near:=Geometry2D.get_closest_point_to_segment(lens,rim.edges[j],rim.edges[j+1])
					if lens.distance_squared_to(near)<lens.distance_squared_to(anchor):anchor=near
				if sensor.id=="71":
					draw_line(lens,anchor,INK,6,true)
					draw_line(lens,anchor,tint,2.5,true)
					draw_circle(anchor,7,INK)
					draw_circle(anchor,5,tint,false,2,true)
			draw_circle(lens,7,INK)
			draw_circle(lens,5,tint)
			if state.has("strips") and rim.edges.size()>=2 and sensor.id!="71":
				draw_line(lens,anchor,INK,6,true)
				draw_line(lens,anchor,tint,2.5,true)
				for socket in [anchor,lens]:
					draw_circle(socket,12,INK)
					if int(sensor.id)%2:
						draw_rect(Rect2(socket-Vector2(7,7),Vector2(14,14)),tint,false,3,true)
					else:
						draw_circle(socket,8,tint,false,3,true)
						draw_circle(socket,3,WHITE)
			if (sensor.contact or state.has("strips")) and sensor.id in ["77","78"] and lens.distance_to(cam.unproject_position(_point(state.player)))>130:
				var radius := 26 if enlarged else 17
				var node := lens+Vector2(0,-radius-8)
				if (LARGE_FIELD if enlarged else STANDARD_FIELD).has_point(node):
					draw_circle(node,radius+2,INK)
					draw_circle(node,radius,tint,false,2,true)
					_label(node.x-radius,node.y+(11 if enlarged else 7),sensor.id,32 if enlarged else 18,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,radius*2)
		draw_circle(pos,15,INK)
		draw_circle(pos,15,tint,false,3,true)
		draw_circle(pos,7,tint)
		if sensor.contact:
			draw_dashed_line(pos,cam.unproject_position(_point(state.player)),SUN,3,12)
	_strips(cam)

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
		enlarged_mode := false, slide := false) -> Rect2:
	var step := Vector2(plate.size.x+12,plate.size.y+headroom+10)
	var high := field.end-plate.size
	var low := field.position
	var first := plate.position.clamp(low,high)
	var side := 1 if first.x+plate.size.x/2 >= 960 else -1
	var base := Rect2(first,plate.size)
	if _plate_clear(base,reserved,headroom,foot,no_cross,prior_leaders,enlarged_mode):
		return base
	if slide and foot.is_finite():
		# Slide before relocating. At the shipped 45 degree view a leader that
		# only grazes the courier clears with a few pixels away from the
		# courier (screen centre) or downward, so the plate keeps moving
		# continuously instead of jumping to another column.
		var away := Vector2(1.0 if first.x+plate.size.x/2 >= 960 else -1.0,0.0)
		for nudge in range(4,97,4):
			for direction: Vector2 in [away,Vector2.DOWN]:
				var slid := Rect2((first+direction*nudge).clamp(low,high),plate.size)
				if _plate_clear(slid,reserved,headroom,foot,no_cross,prior_leaders,enlarged_mode):
					return slid
	var candidates: Array[Vector2] = []
	for col in [0,side,-side,2*side,-2*side,3*side,-3*side]:
		for row in [0,-1,1,-2,2,-3,3,-4,4]:
			candidates.append((first+Vector2(col,row)*step).clamp(low,high))
	if headroom > 0 and first.y < 206 + headroom:
		for col in [0,side,-side,2*side,-2*side]:
			candidates.append(Vector2(clampf(first.x+col*step.x,low.x,high.x),clampf(206+headroom,low.y,high.y)))
			candidates.append(Vector2(clampf(first.x+col*step.x,low.x,high.x),clampf(135+headroom,low.y,high.y)))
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
		# A foot can lie inside the larger square and outside the actual
		# eye. Retain a second, tightly projected disk for leader routing.
		var core := Rect2(cam.unproject_position(center),Vector2.ZERO)
		for i in 16:
			var angle := TAU*i/16.0
			var p := center+Vector3(cos(angle),0,sin(angle))*float(f.innerRadius)/256.0
			core = core.expand(cam.unproject_position(p))
		zones.append(core)

static func _reserve_bosses(cam: Camera3D, frame: Dictionary, zones: Array[Rect2]):
	for boss in frame.pulse.enemies:
		if boss.get("kind") not in ["algorithmicModerate","improperSearchDaemon"] or boss.hp<=0:
			continue
		if cam.is_position_behind(_point(boss)): continue
		var feet := cam.unproject_position(_point(boss))
		if not SCREEN.has_point(feet): continue
		var court: bool = boss.kind=="algorithmicModerate"
		var above := Vector2(134,188) if court else Vector2(95,136)
		if court and frame.has("strips"): above = Vector2(140,234)
		zones.append(Rect2(feet-above,Vector2(above.x*2,above.y+28)))

static func _reserve_bearings(cam: Camera3D, frame: Dictionary, zones: Array[Rect2], big: bool):
	for f in frame.pulse.get("forecasts",[]):
		if f.get("spent",false): continue
		if f.has("x") and not cam.is_position_behind(_point(f)):
			var aim := cam.unproject_position(_point(f))
			zones.append(Rect2(aim-Vector2(23,23),Vector2(46,46)))
			if f.get("shape")=="line" and f.has("frontX"):
				var front := cam.unproject_position(Vector3(f.frontX,f.y,f.frontZ)/256.0)
				zones.append(Rect2(front-Vector2(19,19),Vector2(38,38)))
				# A single large bounding box hides usable space beside a diagonal.
				# Reserve short adjoining rectangles from the live front to the aim.
				var sections := 0 if frame.has("strips") else clampi(ceili(front.distance_to(aim)/48.0),1,52)
				var last := front
				for i in range(1,sections+1):
					var end := front.lerp(aim,float(i)/sections)
					zones.append(Rect2(last,Vector2.ZERO).expand(end).grow(16))
					last = end
		for actor in frame.pulse.enemies:
			if actor.id==f.get("sourceId","") and actor.hp>0:
				var body := cam.unproject_position(_point(actor)+Vector3.UP)
				zones.append(Rect2(body-Vector2(22,30),Vector2(44,58)))
				break
		var arrow := origin_marker(cam,f,big)
		if arrow.get("edge",false):
			zones.append(Rect2(arrow.at-Vector2(25,25),Vector2(50,50)))

# Civic snapshots are immutable. Keep one layout per camera and text scale,
# carrying only the prior screen offset of each on-screen actor into the next.
static func _street_layout(cam: Camera3D, frame: Dictionary, big: bool) -> Dictionary:
	var key := &"_warning_large" if big else &"_warning_regular"
	var prior: Dictionary = cam.get_meta(key,{})
	var pose := cam.get_camera_transform()
	var projection := cam.get_camera_projection()
	var viewport := cam.get_viewport().get_visible_rect()
	if prior and prior.tick==frame.tick and is_same(prior.frame,frame) and prior.pose==pose \
			and prior.projection==projection and prior.viewport==viewport:
		return prior
	var history := {}
	if prior and frame.tick>=prior.tick and frame.tick-prior.tick<=6 and prior.frame.get("identity",{})==frame.get("identity",{}):
		history = prior.offsets
	var ground := cam.unproject_position(_point(frame.player))
	var zones: Array[Rect2] = [Rect2(ground-Vector2(80,112),Vector2(160,182))]
	_reserve_bosses(cam,frame,zones)
	_reserve_bearings(cam,frame,zones,big)
	var areas: Array[Rect2] = []
	for f in frame.pulse.forecasts:
		if f.get("spent",false) or not f.has("radius") or cam.is_position_behind(_point(f)): continue
		_guard_extent(cam,f,zones)
		if f.get("shape") in ["ring","disk"]: areas.append(zones.back())
	var extraction: Dictionary = frame.get("extraction",{})
	if extraction.get("active",""):
		for pad in extraction.routes:
			if pad.kind==extraction.active:
				_guard_extent(cam,pad,zones,18.0)
	var field := LARGE_FIELD if big else STANDARD_FIELD
	for node in frame.get("nodes",{}).get("nodes",[]):
		if node.surface!=frame.player.surface or cam.is_position_behind(_point(node)): continue
		var at := cam.unproject_position(_point(node))
		if not field.has_point(at): continue
		if node.id==frame.nodes.get("targetId",""):
			var device: Dictionary = node.duplicate()
			device.radius = Study.Nodes.RADIUS
			_guard_extent(cam,device,zones)
		else:
			zones.append(Rect2(at-Vector2(30,38),Vector2(60,65)))
	if not big:
		zones.append(STANDARD_CAPTION)
		zones.append(Rect2(740,806,440,154))
	var tags := {}
	var offsets := {}
	# Keep the Witch's mast readable even at the top of the play area.
	for unit in frame.pulse.enemies:
		if unit.kind=="sutroSignalWitch" and unit.hp>0 and not cam.is_position_behind(_point(unit)):
			var base:=cam.unproject_position(_point(unit))
			if SCREEN.has_point(base):zones.append(Rect2(base-Vector2(35,110),Vector2(70,121)))
	var occupied: Array[Rect2] = zones.duplicate()
	for actor in frame.pulse.enemies:
		if actor.hp<=0 or cam.is_position_behind(_point(actor)): continue
		var foot := cam.unproject_position(_point(actor))
		if not SCREEN.has_point(foot): continue
		var dims := Vector2(376,62) if big else Vector2(162,43)
		var preferred := _actor_anchor(foot)-Vector2(188,38) if big else _standard_enemy(cam,actor)-Vector2(81,42)
		if big and actor.get("kind") in ["algorithmicModerate","improperSearchDaemon"]:
			preferred.x += 90 if foot.x>=960 else -90
		if history.has(actor.id):
			# Clamp the offset when the camera pushes a slot far past the actor.
			# Recheck it against all masks before committing the new location.
			var last: Vector2 = history[actor.id]
			preferred = foot+last.limit_length(480 if big else 300)-dims/2
		var plate := _street_slot(Rect2(preferred,dims),field,occupied)
		if not plate.has_area():
			dims.x = 132 if big else 76
			plate = _street_slot(Rect2(foot-dims*0.5,dims),field,occupied)
			if not plate.has_area(): continue
		occupied.append(plate.grow(6))
		offsets[actor.id] = plate.get_center()-foot
		tags[actor.id] = plate
	var result := {"frame":frame,"tick":frame.tick,"pose":pose,"projection":projection,"viewport":viewport,
		"tags":tags,"offsets":offsets,"zones":zones,"occupied":occupied,
		"guides":{},"devices":{},"areas":areas}
	cam.set_meta(key,result)
	return result

# Perspective maps the four corners of each enclosing square to a convex
# quadrilateral. For a line, successive sections enclose the swept disk
# from the moving front to the aim, including both round caps.
static func _guard_extent(cam: Camera3D, f: Dictionary, zones: Array[Rect2], pad := 8.0):
	var end := _point(f)
	if f.get("shape")=="arc" and f.has("originX"):end=Vector3(f.originX,f.y,f.originZ)/256.0
	var start := Vector3(f.frontX,f.y,f.frontZ)/256.0 if f.get("shape")=="line" and f.has("frontX") else end
	var steps := clampi(ceili(cam.unproject_position(start).distance_to(cam.unproject_position(end))/100.0),1,24)
	var prior := Rect2()
	for i in steps+1:
		var center := start.lerp(end,float(i)/steps)
		var region := Rect2(cam.unproject_position(center),Vector2.ZERO)
		for axis in [Vector3(1,0,1),Vector3(-1,0,1),Vector3(-1,0,-1),Vector3(1,0,-1)]:
			region = region.expand(cam.unproject_position(center+axis*f.radius/256.0))
		if start==end:
			zones.append(region.grow(pad))
			return
		if i>0: zones.append(prior.merge(region).grow(pad))
		prior = region

static func _vacant(plate: Rect2, zones: Array[Rect2]) -> bool:
	for z in zones:
		if plate.intersects(z): return false
	return true

static func _street_slot(plate: Rect2, field: Rect2, zones: Array[Rect2]) -> Rect2:
	var low := field.position
	var high := field.end-plate.size
	plate.position = plate.position.clamp(low,high)
	if _vacant(plate,zones): return plate
	var best := Rect2()
	var distance := INF
	for zone in zones:
		if not zone.intersects(plate): continue
		for pt in [Vector2(zone.position.x-plate.size.x-2,plate.position.y),
				Vector2(zone.end.x+2,plate.position.y),Vector2(plate.position.x,zone.position.y-plate.size.y-2),
				Vector2(plate.position.x,zone.end.y+2)]:
			var option := Rect2(pt.clamp(low,high),plate.size)
			var shift := option.position.distance_squared_to(plate.position)
			if shift<distance and _vacant(option,zones):
				best = option
				distance = shift
	if distance<240*240: return best
	# Search the complete playfield only when several obstacles meet.
	for y in range(0,int(high.y-low.y)+36,36):
		for x in range(0,int(high.x-low.x)+64,64):
			var option := Rect2((low+Vector2(x,y)).min(high),plate.size)
			var shift := option.position.distance_squared_to(plate.position)
			if shift<distance and _vacant(option,zones):
				best = option
				distance = shift
	return best

static func visible_leader(cam: Camera3D, frame: Dictionary, enemy: Dictionary, plate: Rect2, big: bool) -> PackedVector2Array:
	var foot := cam.unproject_position(_point(enemy))
	var path := tag_leader(foot,plate,big)
	if path.size()!=2: return path
	if enemy.kind in ["improperSearchDaemon","algorithmicModerate"]:
		var reach := 156 if enemy.kind=="algorithmicModerate" else 118
		if path[1].distance_to(foot)<reach+16: return PackedVector2Array()
		path[0] = path[1].move_toward(foot,minf(44,path[1].distance_to(foot)-reach))
	if frame.has("strips"):
		# Keep the connected tail on the tag side of the first obstruction.
		# A source may be standing in its own disk or under another attack.
		var layout_data := _street_layout(cam,frame,big)
		for zone: Rect2 in layout_data.occupied:
			if zone.has_point(plate.get_center()): continue
			if not _segment_hits_rect(path[1],path[0],zone): continue
			var clear := path[1]
			var blocked := path[0]
			for i in 8:
				var mid := clear.lerp(blocked,0.5)
				if _segment_hits_rect(path[1],mid,zone): blocked = mid
				else: clear = mid
			if clear.distance_to(path[1])<9: return PackedVector2Array()
			path[0] = clear.move_toward(path[1],3)
	return path

static func large_tags(cam: Camera3D, frame: Dictionary) -> Dictionary:
	if frame.has("strips"): return _street_layout(cam,frame,true).tags
	var tags := {}
	var player := cam.unproject_position(_point(frame.player))
	var reserved: Array[Rect2] = [Rect2(player-Vector2(78,108),Vector2(156,176))]
	var no_cross: Array[Rect2] = [Rect2(player-Vector2(28,56),Vector2(56,70))]
	var prior_leaders: Array[PackedVector2Array] = []
	_reserve_openings(cam,frame,reserved)
	_reserve_bosses(cam,frame,reserved)
	_reserve_bearings(cam,frame,reserved,true)
	_reserve_openings(cam,frame,no_cross)
	for enemy in frame.pulse.enemies:
		if enemy.hp<=0 or cam.is_position_behind(_point(enemy)):
			continue
		var foot := cam.unproject_position(_point(enemy))
		if not SCREEN.has_point(foot):
			continue
		var plate := Rect2(_actor_anchor(foot)-Vector2(188,38),Vector2(376,62))
		if enemy.get("kind") in ["algorithmicModerate","improperSearchDaemon"]:
			plate.position.x += 90 if foot.x>=960 else -90
		plate = _clear_plate(plate,reserved,LARGE_FIELD,0,foot,no_cross,prior_leaders,true)
		reserved.append(plate.grow(6))
		no_cross.append(plate)
		var seg := tag_leader(foot,plate,true)
		if seg.size() == 2:
			prior_leaders.append(seg)
		tags[enemy.id] = plate
	return tags

const TOP_LEFT_HUD := Rect2(16,16,368,114)
const TOP_RIGHT_HUD := Rect2(1536,16,368,114)
const STANDARD_CAPTION := Rect2(617,154,686,46)
const STANDARD_TAG_FLOOR := 264.0
const STANDARD_FIELD := Rect2(16,158,1888,796)

static func standard_node_center(at: Vector2, locked: bool) -> Vector2:
	var center := at + Vector2(0,62 if at.y < 218 else -62)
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
	if enemy.get("kind")=="cableCarCorrelator":
		pos.y -= 42
	if enemy.get("kind") in ["algorithmicModerate","improperSearchDaemon"]:
		pos.y -= 58 if enemy.kind=="algorithmicModerate" else 38
	if pos.y > 951 and pos.y < 1110 and enemy.get("kind") not in ["interceptorDrone","victorianVendor"]:
		pos.y = 951
	return pos

# Keep the flying Drone above its contact and the Vendor beside it. A fixed
# preference order avoids swapping sides as the camera crosses an actor.
static func standard_tags(cam: Camera3D, frame: Dictionary) -> Dictionary:
	if frame.has("strips"): return _street_layout(cam,frame,false).tags
	var tags := {}
	var player := cam.unproject_position(_point(frame.player))
	var zones: Array[Rect2] = [Rect2(player-Vector2(64,90),Vector2(128,154))]
	zones.append(STANDARD_CAPTION)
	var occupied: Array[Rect2] = [zones[0],zones[1],TOP_LEFT_HUD,TOP_RIGHT_HUD]
	var locked_nodes: Array[Rect2] = []
	var no_cross: Array[Rect2] = [Rect2(player-Vector2(28,56),Vector2(56,70))]
	var prior_leaders: Array[PackedVector2Array] = []
	_reserve_openings(cam,frame,occupied)
	_reserve_bosses(cam,frame,occupied)
	_reserve_bearings(cam,frame,occupied,false)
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
			var shift := clampf((340-tag.position.y)/95,0,1)
			tag.position.x += (235 if foot.x<350 else -235)*shift
			tag.position.y = maxf(STANDARD_TAG_FLOOR,tag.position.y)
		elif enemy.get("kind")=="improperSearchDaemon":
			# Leave the inner ring and hood clear as the bell passes overhead.
			tag.position.x += 226*clampf((285-foot.distance_to(player))/128,0,1)
		elif enemy.get("kind")=="sutroSignalWitch" and foot.x>1485 and foot.x<=1920 and foot.y>=0 and foot.y<460:
			# Escort the arrival down the gap between captions and the status HUD.
			tag.position = Vector2(1322,maxf(158,foot.y-4))
			for other in tags.values():
				if tag.intersects(other.grow(5)):
					tag.position.x = 1726
		elif fixed_lane:
			if enemy.kind=="interceptorDrone":
				tag.position.y -= 104
				# Ease out beside the actor as the caption squeezes the gap above.
				tag.position.x += clampf(290-tag.position.y,0,135)*1.55
			else:
				tag.position.x += 240
			tag.position.y = maxf(tag.position.y,STANDARD_TAG_FLOOR if enemy.kind=="interceptorDrone" else 453)
			if foot.x>=0 and foot.x<=1920:
				tag.position.x = clampf(tag.position.x,16,1742)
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
		tag = _clear_plate(tag,enemy_occupied,STANDARD_FIELD,64,foot,no_cross,prior_leaders,false,true)
		occupied.append(tag.grow(5).grow_side(SIDE_TOP,64))
		no_cross.append(tag)
		var seg := tag_leader(foot,tag,false)
		if seg.size() == 2:
			prior_leaders.append(seg)
		tags[enemy.id] = tag
	return tags

static func _protected(cam: Camera3D, frame: Dictionary, standard: bool, tags := {}, include_nodes := true) -> Array[Rect2]:
	if frame.has("strips"):
		var data := _street_layout(cam,frame,not standard)
		var occupied: Array[Rect2] = data.occupied.duplicate()
		for actor in frame.pulse.enemies:
			if actor.hp<=0 or cam.is_position_behind(_point(actor)): continue
			var feet := cam.unproject_position(_point(actor))
			occupied.append(Rect2(feet-Vector2(65,145),Vector2(130,200)))
		return occupied
	var player := cam.unproject_position(_point(frame.player))
	if tags.is_empty():
		tags = standard_tags(cam,frame) if standard else large_tags(cam,frame)
	var zones: Array[Rect2] = [Rect2(player-Vector2(90,125),Vector2(180,195))]
	_reserve_bosses(cam,frame,zones)
	_reserve_bearings(cam,frame,zones,not standard)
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
		zones.append(STANDARD_CAPTION) # Caption
		zones.append(Rect2(745,810,430,146)) # Damage
		if not include_nodes: return zones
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
	var warnings := active_warnings(frame)
	if frame.has("strips") and warnings.size()>1:
		# Keep simultaneous attacks together in deadline order, even when
		# their impact points would put the later deadline above the first.
		var groups: Array[Rect2] = []
		for y in [216,430,650]:
			for x in [16,1504]:
				groups.append(Rect2(x,y,400,50*warnings.size()))
		var group := _least_overlap(groups,zones)
		for f in warnings:
			if cam.is_position_behind(_point(f)): continue
			var panel := Rect2(group.position+Vector2(0,panels.size()*50),Vector2(400,43))
			panels.append(panel)
			zones.append(panel.grow(5))
		return panels
	for f in warnings:
		if f.get("spent",false) or cam.is_position_behind(_point(f)):
			continue
		var at := cam.unproject_position(_point(f))
		var candidates: Array[Rect2] = []
		for offset in [Vector2(-152,125),Vector2(-152,196),Vector2(-152,-196),
				Vector2(156,-22),Vector2(-460,-22),Vector2(156,125),Vector2(-460,125)]:
			var pos: Vector2 = (at+offset).clamp(Vector2(16,166),Vector2(1600,905))
			candidates.append(Rect2(pos,Vector2(304,43)))
		for x in [32,1584]:
			for y in [426,535,644]:
				candidates.append(Rect2(x,y,304,43))
		if frame.has("strips"):
			for i in candidates.size():
				candidates[i] = Rect2(clampf(candidates[i].position.x-48,16,1504),candidates[i].position.y,400,43)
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
	if frame.has("strips"):
		var clear: Array[Rect2] = []
		var layout_data := _street_layout(cam,frame,not standard)
		var fixed: Array[Rect2] = layout_data.occupied.duplicate()
		if frame.has("nodes"):
			fixed.append_array(device_panels(cam,frame,not standard,true).values())
		for option in candidates:
			if _vacant(option,fixed): clear.append(option)
		if clear: return _least_overlap(clear,zones)
		for option in candidates:
			if _vacant(option,layout_data.occupied): return option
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

# Labels share a placement pass. Find all on-screen anchors before reserving
# a single plate, so input order can never give a broken lens priority.
static func device_panels(cam: Camera3D, frame: Dictionary, big: bool, compact: bool) -> Dictionary:
	if frame.has("strips"):
		var cache := _street_layout(cam,frame,big)
		if not cache.devices.has(compact):
			cache.devices[compact] = _device_layout(cam,frame,big,compact)
		return cache.devices[compact]
	return _device_layout(cam,frame,big,compact)

static func _device_layout(cam: Camera3D, frame: Dictionary, big: bool, compact: bool) -> Dictionary:
	var result := {}
	var anchors := {}
	var labels := []
	var occupied: Array[Rect2] = []
	var selected: String = frame.nodes.get("targetId","")
	var field := LARGE_FIELD if big else STANDARD_FIELD
	for node in frame.nodes.nodes:
		if node.surface!=frame.player.surface or cam.is_position_behind(_point(node)):
			continue
		var at := cam.unproject_position(_point(node))
		if not field.has_point(at): continue
		anchors[node.id] = at
		var locked: bool = node.id==selected
		var radius := 22.0
		if locked:
			radius = 0
			for axis in [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]:
				var rim := cam.unproject_position(_point(node)+axis*Study.Nodes.RADIUS/256.0)
				radius = maxf(radius,rim.distance_to(at)*1.2+5)
		occupied.append(Rect2(at-Vector2.ONE*radius,Vector2.ONE*2*radius))
		if locked or not compact or node.status!="active":
			labels.append(node)
	if not labels: return result
	var hazards: Array[Rect2] = []
	if frame.has("pulse"):
		hazards = _protected(cam,frame,not big,{},false)
		if not big: _reserve_warnings(cam,frame,hazards)
	labels.sort_custom(func(a,b):
		var x := 0 if a.id==selected else (2 if a.status=="destroyed" else 1)
		var y := 0 if b.id==selected else (2 if b.status=="destroyed" else 1)
		return x<y or (x==y and a.id<b.id))
	for node in labels:
		var at: Vector2 = anchors[node.id]
		var candidates: Array[Rect2] = []
		var first := 1 if at.x>=960 else -1
		if not big:
			var center := standard_node_center(at,node.id==selected)
			candidates.append(Rect2(center-Vector2(103,24),Vector2(206,49)))
		var size := Vector2(380,70) if big else Vector2(206,49)
		for side in [first,-first]:
			var x := clampf(at.x+side*(295 if big else 218),size.x/2+16,1904-size.x/2)
			var ys := [clampf(at.y-62,445,625),445,535,625] if big else [clampf(at.y-62,250,875),365,475,585,695]
			for y in ys:
				candidates.append(Rect2(Vector2(x,y)-size*0.5,size))
		for edge in [16,1904-size.x]:
			for y in [414,496,578,332] if big else [285,370,455,540,625,710,795]:
				candidates.append(Rect2(Vector2(edge,y),size))
		var clear: Array[Rect2] = []
		for option in candidates:
			if not occupied.any(func(r: Rect2):return r.intersects(option)):
				clear.append(option)
		if clear.is_empty() and node.status=="destroyed":
			result[node.id] = Rect2()
			continue
		# Scan the same side before crossing the center with a leader.
		var same_side: Array[Rect2] = []
		for option in clear:
			if (option.get_center().x-960.0)*(at.x-960.0)>0:
				same_side.append(option)
		var choice := _least_overlap(clear if clear else candidates,hazards+occupied if not clear else hazards)
		if same_side:
			var local := _least_overlap(same_side,hazards)
			if not hazards.any(func(r: Rect2):return r.intersects(local)):
				choice = local
		result[node.id] = choice
		occupied.append(choice.grow(5))
	return result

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
	if frame.has("strips"):
		for x in [first,1450-first]:
			for y in [400,480,560,640]:
				candidates.append(Rect2(x,y,470,66))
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
		var y := clampf(pin.y-76,166,850)
		for offset in [Vector2.ZERO,Vector2(0,104),Vector2(0,-104),Vector2(252,0),Vector2(-252,0)]:
			var panel := Rect2(Vector2(x,y)+offset,Vector2(244,48))
			if Rect2(12,166,1896,732).encloses(panel):
				candidates.append(panel)
	var first := 1664 if direction.x>=0 else 12
	for edge in [first,1676-first]:
		if inbound:
			candidates.append(Rect2(edge,878,244,48))
			candidates.append(Rect2(edge+(-256 if edge==1664 else 256),878,244,48))
		else:
			candidates.append(Rect2(edge,166,244,48))
			candidates.append(Rect2(edge,850,244,48))
	var panel := _place(cam,frame,candidates,true)
	return {"standard":true,"pin":panel.position+Vector2(24,24),"direction":direction,
		"caption":"%s   %d m" % [caption,ceili(delta.length())],"bounds":panel}

func _guide(cam: Camera3D, goal: Vector3, caption: String, tint: Color, inbound := false):
	if goal.distance_to(_point(state.player)) < 2.1:
		return
	var guide := large_guide(cam,state,goal,caption,inbound) if enlarged else standard_guide(cam,state,goal,caption,inbound)
	if state.has("strips"):
		_street_layout(cam,state,enlarged).guides[inbound] = guide.bounds.grow(5)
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

# The lower bound is straight-line horizontal distance to the interaction
# radius. Give the player every benefit, even an instant charge and a future
# Slipstream + Quick Recovery on the shortest legal recharge, with rounding slack.
# A weak bound makes no promise of arrival. Never change the timer or validity.
static func out_of_reach(snapshot: Dictionary) -> bool:
	if snapshot.get("identity",{}).get("rulesetVersion")!="uss-rules-003": return false
	var jobs: Dictionary = snapshot.contracts
	if not jobs.side or not jobs.sideTarget or jobs.sideState not in ["available","active"]: return false
	var ticks: int = Contracts.SIDE_TICKS if jobs.sideState=="available" else jobs.remaining
	var target: Dictionary = jobs.sideTarget
	var delta := Vector2(target.x-snapshot.player.x,target.z-snapshot.player.z)
	var fastest := 42 # minimum interval in Encounter._shorten, including a successful crossing
	var build: Dictionary = snapshot.build
	if jobs.core=="done" and build.get("specialization","") not in ["","slipstream"]:
		fastest = Study.Movement.COOLDOWN-12 # allow the recovery perk even if not owned
	var burst := mini(ticks,Study.Movement.DODGE*ceili(float(ticks)/fastest))
	var speed_ticks := (ticks-burst)*Study.Movement.SPEED + burst*Study.Movement.BURST_SPEED
	var maximum := float(speed_ticks)/Study.Movement.HZ + 2*ticks + Contracts.RADIUS
	return delta.length()>maximum

func contract_goal() -> Dictionary:
	var c: Dictionary = state.contracts
	var goal: Dictionary = c.sideTarget if c.side and c.sideState == "active" else c.target
	if state.get("extraction",{}).get("routes",[]) and (state.extraction.active or goal.is_empty() or (c.sideState=="active" and out_of_reach(state))):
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

# The timing band follows the world-space floor and the active exit radius.
# Include a fractional final segment so 299/300 and 300/300 never coincide.
static func hold_rim(cam: Camera3D, pad: Dictionary, held: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	if held<=0 or pad.required<=0:
		return path
	var extent := clampf(float(held)/pad.required,0,1)*96.0
	var base := _point(pad)
	for i in ceili(extent)+1:
		var angle := TAU*minf(float(i),extent)/96.0
		path.append(cam.unproject_position(base+Vector3(sin(angle),0,-cos(angle))*pad.radius/256.0))
	return path

func _hold_clock(cam: Camera3D, pad: Dictionary, held: int):
	var track := hold_rim(cam,pad,pad.required)
	var fill := hold_rim(cam,pad,held)
	if track.is_empty(): return
	draw_polyline(track,INK,11,true)
	draw_polyline(track,Color("547773"),4,true)
	if fill.size()>1:
		draw_polyline(fill,MINT,7,true)
		draw_circle(fill[-1],7,INK)
		draw_circle(fill[-1],4,WHITE)
	var middle := cam.unproject_position(_point(pad))
	if state.has("strips"):
		# Open, double-weighted ticks on the true circle. Keep the moving
		# ground anchor independent of the stationary gold paving.
		for i in range(0,96,4):
			var a:=middle.lerp(track[i],0.92)
			draw_line(a,track[i],INK,6,true)
			draw_line(a,track[i],WHITE if i%12==0 else MINT,2,true)
		var heel:=cam.unproject_position(_point(state.player))
		draw_circle(heel,9,INK)
		draw_circle(heel,5,WHITE)
	for second in range(0,pad.required,60):
		var edge: Vector2 = track[roundi(96.0*second/pad.required)]
		var out := (edge-middle).normalized()
		var across:=out.orthogonal()*7
		var bracket:=PackedVector2Array([edge-out*6-across,edge-across,edge+across,edge-out*6+across])
		draw_polyline(bracket,INK,8,true)
		draw_polyline(bracket,MINT if held>=second else WHITE,4,true)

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
	if district_names:
		if goal.kind in ["phoenixSteps","serviceGate","transitExit"]:
			title = "EXIT"
		elif goal.kind == "moderate":
			title = "MODERATE"
	if goal.kind=="relay":
		title = "BELL" if state.has("strips") else "DISRUPT"
		if not cam.is_position_behind(point) and point.distance_to(_point(state.player))<20:
			var key := cam.unproject_position(point)
			# Open bracket indicates a usable switch. Once late, contract_goal
			# retires this marker and leaves the escape edge unobstructed.
			for side in [-1,1]:
				var a := Vector2(17*side,0)
				var b := Vector2(26*side,0)
				var h := Vector2(0,16)
				var rail := PackedVector2Array([key+a-h,key+b-h,key+b+h,key+a+h])
				draw_polyline(rail,INK,9,true)
				draw_polyline(rail,SUN,5,true)
	if goal.kind=="relay" and state.get("daemon",{}).get("hold",0)>0:
		var center := cam.unproject_position(_point(state.player))
		var ratio: float = float(state.daemon.hold)/DISRUPT_TICKS
		draw_arc(center,42,-PI/2,TAU-PI/2,60,INK,10,true)
		draw_arc(center,42,-PI/2,ratio*TAU-PI/2,60,MINT,6,true)
	elif state.get("extraction",{}).get("active",""):
		_hold_clock(cam,goal,state.extraction.hold)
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

# Presentation order only. Already moving attacks precede launches. A stable
# numeric tie break keeps adjacent IDs such as 99 and 100 in allocation order.
static func active_warnings(frame: Dictionary) -> Array:
	var active := []
	if frame.get("terminal",""):
		return active
	for f in frame.pulse.get("forecasts",[]):
		if not f.get("spent",false):
			active.append(f)
	if active.size()>1 and frame.get("identity",{}).get("rulesetVersion","") not in ["uss-rules-001","uss-rules-002"]:
		var tick: int = frame.get("tick",0)
		active.sort_custom(func(a,b):
			var left: int = a.get("hitTick",0)
			var right: int = b.get("hitTick",0)
			if (left<=tick)!=(right<=tick): return left<=tick
			if left<=tick:
				left = a.get("endTick",left)
				right = b.get("endTick",right)
			return left<right if left!=right else int(a.get("id","0"))<int(b.get("id","0")))
	return active

static func warning_role(f: Dictionary) -> String:
	var kind: String = f.get("kind","victorianVendor")
	return "Bell" if kind=="improperSearchDaemon" else TYPES.get(kind,"Enemy")

static func warning_text(f: Dictionary, bearing: String, tick: int, peers := [], civic := true) -> String:
	var role := warning_role(f) if civic else str(TYPES[f.get("kind","victorianVendor")])
	var clock := attack_clock(f,tick)
	if not civic and tick>=f.hitTick:
		clock = "Shot" if f.get("projectile",false) else "NOW"
	if civic and f.has("shape"):
		if f.kind=="relayWarden" or (peers.size()>1 and peers.any(func(other):return other.id!=f.id and other.kind==f.kind)):
			role += " "+str(f.id)
		return "%s %s %s  −%d HP  %s" % [bearing,role,f.shape,f.damage,clock]
	if bearing=="NEAR":
		return "NEAR %s  −%d HP  %s" % [role,f.damage,clock]
	return "%s  %s   −%d HP   %s" % [bearing,role,f.damage,clock]

static func attack_clock(f: Dictionary, tick: int) -> String:
	if tick<f.hitTick:
		return "%.2f s" % ((f.hitTick-tick)/60.0)
	if f.get("endTick",tick)>tick:
		var motion := "Shot" if f.get("projectile",false) else "Rush"
		return "%s %.2f s" % [motion,(f.endTick-tick)/60.0]
	return "NOW"

# A launch bearing describes the committed attack, even after a projectile
# outlives its source. Never infer it from a newer enemy destination.
const Bearings := preload("res://bearings.gd")
static func origin_marker(cam: Camera3D, f: Dictionary, big: bool) -> Dictionary:
	var impact: bool = f.get("kind") in ["improperSearchDaemon","algorithmicModerate"] and f.get("shape") in ["ring","disk"] and f.has("x") and f.has("z")
	if f.get("spent",false) or (not impact and (not f.has("originX") or not f.has("originZ"))):
		return {}
	var origin := Bearings.target(f,Vector3.ZERO)
	var middle := SCREEN.get_center()
	var ray := cam.project_ray_normal(middle)
	var feet := cam.global_position+ray*((origin.y-cam.global_position.y)/ray.y) if absf(ray.y)>0.0001 else cam.global_position
	var heading := Basis.looking_at(Vector3(ray.x,0,ray.z).normalized(),Vector3.UP) if absf(ray.y)<0.99999 else Basis.IDENTITY
	var word := Bearings.direction(origin-feet,heading,true)
	var arrow: String = Bearings.DIRECTIONS.get(word,"NEAR")
	var offset := cam.unproject_position(origin)-middle
	if cam.is_position_behind(origin): offset = -offset
	var bounds := Rect2(40,258,1840,390) if big else Rect2(38,214,1844,670)
	var factor := maxf(absf(offset.x)/920.0,absf(offset.y)/((middle.y-bounds.position.y) if offset.y<0 else (bounds.end.y-middle.y)))
	return {"at":middle+offset/maxf(1.0,factor),"arrow":arrow,"direction":offset.normalized(),
		"edge":factor>1 or cam.is_position_behind(origin)}

# A double chevron marks the clipped circumference, distinct from the
# single committed-origin arrow. Use actual boundary vertices for the tip.
func ring_continuation(cam: Camera3D, f: Dictionary) -> Dictionary:
	if f.get("shape")!="ring" or f.get("spent",false) or cam.is_position_behind(_point(f)): return {}
	var bounds: Array[Rect2] = []
	_guard_extent(cam,f,bounds,0)
	if SCREEN.encloses(bounds[0]): return {}
	var best := 0.0
	var mark := {}
	var margin := Rect2(36,208,1848,640)
	for p in forecast_polygon(cam,f):
		var beyond := p-p.clamp(SCREEN.position,SCREEN.end)
		if beyond.length_squared()<=best: continue
		best = beyond.length_squared()
		mark = {"at":p.clamp(margin.position,margin.end),"direction":beyond.normalized()}
	return mark

func _bearing(cam: Camera3D, f: Dictionary):
	if state.has("strips") and f.get("shape")=="ring":
		var next := ring_continuation(cam,f)
		if next:
			var dir: Vector2 = next.direction
			var wing := dir.orthogonal()*13
			for step in [0,14]:
				var lead: Vector2 = next.at-dir*step
				var edge := PackedVector2Array([lead-wing-dir*10,lead,lead+wing-dir*10])
				draw_polyline(edge,INK,10,true)
				draw_polyline(edge,ROSE,5,true)
	var mark := origin_marker(cam,f,enlarged)
	if not mark.get("edge",false): return
	var at: Vector2 = mark.at
	var d: Vector2 = mark.direction
	var side := d.orthogonal()
	var tip := PackedVector2Array([at+side*13-d*7,at+d*12,at-side*13-d*7])
	draw_polyline(tip,INK,12,true)
	draw_polyline(tip,ROSE,6,true)
	draw_line(at-d*4,at-d*18,INK,10,true)
	draw_line(at-d*4,at-d*18,WHITE,4,true)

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
	var badges:Array[Rect2]=[]
	var warnings := active_warnings(state)
	for f in warnings:
		if f.get("spent",false) or cam.is_position_behind(_point(f)):
			continue
		_danger(cam,f,badges)
		if enlarged:
			continue
		var panel: Rect2 = panels[stack]
		_panel(panel.position.x,panel.position.y,panel.size.x,panel.size.y)
		var bearing: String = origin_marker(cam,f,false).get("arrow","")
		var warning := warning_text(f,bearing,state.tick,warnings,state.has("strips"))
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
				var banner_y := 202 + v_slot * 44
				_panel(788, banner_y, 344, 38)
				var vlabel := "%s    −%d HP    %.2f s" % [String(ps.get("pattern", "volley")).to_upper(),
					int(ps.get("damage", 8)), (int(ps.hitTick) - state.tick) / 60.0]
				_label(788, banner_y + 26, vlabel, 18, ROSE, true, HORIZONTAL_ALIGNMENT_CENTER, 344)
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
		if state.has("contracts") and not stopped and not locked and not contrast and enemy.get("role","")!="boss" and not state.pulse.forecasts.any(func(f): return f.sourceId==enemy.id):
			continue
		if not tags.has(enemy.id):
			continue
		var plate: Rect2 = tags[enemy.id]
		# Very distant panels lose their corner precision during triangulation.
		if not plate.is_finite() or not plate.intersects(Rect2(Vector2.ZERO,size)):
			continue
		if enemy.get("disruptedUntil",0) > state.tick:
			tint = MINT
		var leader := visible_leader(cam,state,enemy,plate,enlarged)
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
		# Use the accepted warning number at all three ends of the tell.
		# It survives reordering, a collapsed name tag and changing HP.
		var short_id:="#"+str(enemy.id)
		if state.has("strips") and enemy.kind=="relayWarden":
			for attack in warnings:
				if attack.sourceId==enemy.id and attack.kind==enemy.kind:
					short_id="#"+str(attack.id)
					label=label.replace("Warden","Warden "+str(attack.id))
					break
		if state.has("strips") and enemy.kind=="improperSearchDaemon":
			label = "Bell Daemon"
		if plate.size.x < (376 if enlarged else 162):
			draw_rect(plate,SHADOW)
			_label(plate.position.x,plate.position.y+(36 if enlarged else 24),short_id,32 if enlarged else 16,tint,true,HORIZONTAL_ALIGNMENT_CENTER,plate.size.x)
			_meter(plate.position.x+8,plate.end.y-12,plate.size.x-16,float(enemy.hp)/enemy.maxHp,tint)
			continue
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
	for f in state.pulse.forecasts:
		if not f.get("spent",false): _bearing(cam,f)
	if state.player.invulnerableTicks:
		if state.has("strips"):
			for a in [0.0,PI]:
				draw_arc(center,41,a-0.55,a+0.55,12,INK,8,true)
				draw_arc(center,41,a-0.55,a+0.55,12,WHITE,4,true)
		else:draw_arc(center,44,0,TAU,48,WHITE,4,true)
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
			var y := 910-row*50
			_panel(745,y,430,46)
			_label(745,y+30,"%s %s    /    −%d HP" % [TYPES[hit.payload.kind],hit.primaryId,hit.payload.amount],22,ROSE,true,HORIZONTAL_ALIGNMENT_CENTER,430)
			row += 1

# The two live lenses can have different Confidence. Keep readings in the
# snapshot's Camera order and give current contact priority over fading memory.
static func camera_status(cameras: Array) -> Dictionary:
	var live := PackedStringArray()
	var readings := PackedStringArray()
	var lost := ""
	var peak := 0
	for camera in cameras:
		if camera.contact:
			if live.is_empty():
				peak = 0
			live.append(camera.id)
			readings.append(str(camera.confidence))
			peak = maxi(peak,camera.confidence)
		elif live.is_empty() and camera.confidence > peak:
			lost = camera.id
			peak = camera.confidence
	var label := "CAM "+"+".join(live) if live else ("LOST "+lost if lost else "CLEAR")
	return {"label":label, "contact":not live.is_empty(), "overlap":live.size()>1,
		"values":"/".join(readings) if live else str(peak), "peak":peak}

# Lockdown survives Exposure recovery. Only the first Daemon defeat releases it.
static func lockdown_hint(frame: Dictionary) -> String:
	if frame.contact.detection != "lockdown" or frame.terminal:
		return ""
	if frame.has("extraction") or frame.get("study","") in ["civic-court-001","civic-daemon-001"]:
		return "Until exit" if "daemon" in frame.gates else "Beat Daemon"
	return "Until retry"

func _draw():
	if state.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var p: Dictionary = state.pulse
	var c: Dictionary = state.contact
	var remaining: int = p.enemies.size()
	if cam:
		_fields(cam)
		if _draws_world_markers():
			if not state.has("nodes"):
				_objective(cam,remaining)
			elif state.has("contracts"):
				_contract_marker(cam)
			_combat(cam)
	if enlarged:
		return
	if _draws_caption():
		var top := 160 if state.has("contracts") else 134
		_panel(617,top,686,34)
		_label(617,top+24,caption,19,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,686)
	_panel(16,16,368,114)
	draw_rect(Rect2(16,16,4,114),MINT)
	var index := Study.Arsenal.LOADOUTS.find(state.identity.loadout)
	_label(32,44,NAMES[index].to_upper(),20,MINT,true)
	_label(264,44,"%d HP" % p.hp,21,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,104)
	_meter(32,55,336,float(p.hp)/p.get("maxHp",100),MINT if p.hp>30 else ROSE)
	var trait_label: String = ["FOCUS    %d" % p.focus,"ECHO",
		"PRIMED" if p.get("primeUntil",0)>0 else "UNPRIMED","DISRUPT"][index]
	_label(32,86,trait_label,17,WHITE,true)
	if p.sync or not state.has("strips"):_label(168,86,"SYNC   READY" if p.sync else "SYNC   —",17,SUN if p.sync else BLUE,true)
	var target := "Searching"
	for enemy in p.enemies:
		if enemy.id == p.targetId:
			target = TYPES[enemy.kind]+" "+enemy.id
	_label(32,114,"TARGET    "+target,18,WHITE,true)
	_panel(1536,16,368,114)
	var sensor := camera_status(c.cameras)
	var tint := SUN if sensor.contact else MINT
	var severity := ROSE if c.detection in ["hunted","lockdown"] else (MINT if c.detection=="hidden" else SUN)
	var latch := lockdown_hint(state)
	draw_rect(Rect2(1536,16,4,114),severity)
	var network_hidden: bool = state.has("strips") and c.detection=="hidden"
	_label(1552,44,"NET HIDDEN" if network_hidden else c.detection.to_upper(),18 if network_hidden else 20,severity,true)
	_label(1688,44,"EXPOSURE    %d" % c.exposure,17,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,200)
	_meter(1552,55,336,c.exposure/1000.0,SUN)
	if c.get("recoveryFloor",0):
		var edge: float = 1552+336*c.recoveryFloor/1000.0
		for i in range(1552,int(edge)-4,8):
			draw_line(Vector2(i,63),Vector2(i+4,55),INK,3)
		draw_rect(Rect2(edge-1,51,3,16),WHITE)
	draw_rect(Rect2(1552.0+336.0*Study.Contact.LOCKDOWN/1000.0-1.0,51,3,16),ROSE)
	if latch:
		_label(1552,83,latch,17,ROSE,true)
	var baseline := 108 if latch else 91
	_label(1552,baseline,sensor.label,17,tint,true)
	_label(1668,baseline,"CONFIDENCE  %s" % sensor.values,17,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,220)
	_meter(1552,baseline+8,336,sensor.peak/1000.0,tint)
	if not state.has("nodes"):
		_panel(617,16,686,86)
		_label(617,45,"%s    /    SIGNAL  %d/%d    •    VENDORS  %d/2" % [area.to_upper(),state.traceTicks,Study.TRACE_TICKS,2-remaining],17,BLUE,true,HORIZONTAL_ALIGNMENT_CENTER,686)
		var instruction := guidance(sensor.contact)
		_label(617,83,instruction,22,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,686)
	_panel(16,998,304,66)
	var cooldown: int = state.player.cooldownTicks
	_label(32,1028,"»   DODGE",20,MINT,true)
	var key := controls.label("dodge",pad)
	if not pad and key.length()<=7:
		key += " / RMB"
	_label(160,1028,"%.1f s" % (ceilf(cooldown/6.0)/10.0) if cooldown else key,18,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,144)
	_meter(32,1043,272,1.0-float(cooldown)/Study.Movement.COOLDOWN,MINT)
	if not state.has("nodes"):
		_panel(560,1004,800,60)
		var hints := controls.movement(pad)+"   Move      "+controls.label("target",pad)+("   Cycle      START   Pause      Y   Retry" if pad else " / LMB   Cycle      ESC   Pause      R   Retry")
		_label(560,1042,hints,19,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,800)
	if not state.has("build"):
		_panel(1554,998,350,66)
		var mode_hint := controls.label("exit",true) if pad else "N"
		mode_hint += "    Trace" if state.has("nodes") else "    Network"
		_label(1570,1026,mode_hint if state.tick == 0 else ("AUDIO OFF" if silent else "CIVIC SEAM   /   PRACTICE"),17,BLUE,true)
		_label(1570,1052,("R3" if pad else "P")+"    Choose run",18,MINT,true)
	if selection:
		_picker()
		return
	if _offering():
		_offer()
		return
	if stopped or state.terminal != "":
		_result()
	elif lesson:
		var box := lesson_bounds(cam,state)
		var x := int(box.position.x)
		var y := int(box.position.y)
		var height:=84 if "\n" in lesson else 49
		_panel(x,y,768,height)
		draw_rect(Rect2(x,y,5,height),MINT)
		var lines := lesson.split("\n")
		for i in lines.size():
			_label(x+24,y+34+i*33,lines[i],24,MINT if i==0 else WHITE,true)

static func lesson_bounds(cam: Camera3D, frame: Dictionary) -> Rect2:
	# Reserve the caption strip at y 160–194 even between voice cues.
	var boxes: Array[Rect2] = [Rect2(576,204,768,84),Rect2(16,204,768,84),Rect2(1136,204,768,84)]
	# When a nameplate occupies the top row, let the same placement logic try the sides.
	for y in [306,430,554,678]:
		boxes.append(Rect2(16,y,768,84))
		boxes.append(Rect2(1136,y,768,84))
	return _place(cam,frame,boxes,true) if cam else boxes.front()

static func unlock_hint() -> String:
	if OS.get_cmdline_user_args().has("--density") and not OS.get_cmdline_user_args().has("--civic-seam"):
		return "Win Standard without density mode to unlock Arc Loom"
	return "Arc Loom unlocks after a verified Standard win"

static func setup_hint(controller: bool) -> String:
	return "R3   Setup     R3 then LB   Title" if controller else "P   Setup     Home   Title"

static func retry_hint(kind: String, pattern := "") -> String:
	match pattern:
		"ring": return "Move through a gap in the ring of shots."
		"spiral": return "Move between the spiral’s arms or take cover."
		"wall": return "Take cover before the wall of shots reaches you."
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

static func job_log(frame: Dictionary) -> String:
	var jobs: Dictionary = frame.get("contracts",{}).get("history",{})
	var rows := PackedStringArray()
	for kind in preload("res://contracts.gd").SIDES:
		if jobs.has(kind):
			rows.append(kind.capitalize()+" "+str(jobs[kind]))
	return "   •   ".join(rows)

var reports := {}

static func report_title(logbook: Dictionary) -> String:
	return "Reports and Sync    %d / %d" % [logbook.id+1,maxi(1,logbook.count)]

static func report_footer(logbook: Dictionary, controller: bool) -> String:
	var key := "RT" if controller else "F4"
	return key+("   Older reports" if logbook.id+1<logbook.count else "   Back to pause")

static func report_status(logbook: Dictionary) -> String:
	if not logbook.count: return "No reports this run."
	return "Investigating now   %d     /     Delivery alone does not confirm pursuit." % logbook.searching

func _result():
	draw_rect(Rect2(Vector2.ZERO,size),Color("04152187"))
	if stopped:
		if reports.get("id",-1)>=0:
			_panel(346,135,1228,810)
			_label(418,227,report_title(reports),43,SUN,true)
			_label(418,292,report_status(reports),25,BLUE,true)
			for i in reports.rows.size():
				_label(418,372+i*60,reports.rows[i],30,WHITE,true)
			_label(418,842,reports.get("kit",""),23,SUN,true)
			_label(418,898,report_footer(reports,pad),28,MINT,true)
			return
		var pressure := Notes.pressure(state)
		if lesson and state.has("strips"):
			var instruction:=lesson.split("\n")
			pressure=[instruction[0],instruction[1] if instruction.size()>1 else ""]
		if pressure:
			_panel(410,118,1100,120)
			_label(430,165,pressure[0],24,SUN,true,HORIZONTAL_ALIGNMENT_CENTER,1060)
			_label(430,209,pressure[1],24,BLUE,true,HORIZONTAL_ALIGNMENT_CENTER,1060)
		var ledger := job_log(state)
		if ledger:
			_panel(504,247,912,60)
			_label(540,286,ledger,24,BLUE,true,HORIZONTAL_ALIGNMENT_CENTER,840)
		_panel(504,774,912,158)
		var keys := ["↑","↓","←","→"] if pad else ["T","F","C","H"]
		_label(550,818,keys[0]+"   Text 100%           "+keys[1]+"   Motion and flashes   "+("Reduced" if reduced else "Full"),25,WHITE,true)
		_label(550,862,keys[2]+"   Captions "+("On" if captions else "Off")+"           "+keys[3]+"   Quality   "+quality.capitalize(),25,WHITE,true)
		_label(550,906,mixer(mix,pad),25,WHITE,true)
	_panel(504,315,912,450)
	var title := "Run paused"
	var help := "Release all controls, then resume."
	if reports: help += "    •    "+("RT" if pad else "F4")+"   Reports"
	var detail := "Move out of marked zones before impact."
	var tint := SUN
	match state.terminal:
		"extracted":
			title = "Extracted"
			help = exit_label(district_names,state.extraction.active)+"   •   Both bosses defeated"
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
			detail = retry_hint(hit.kind,hit.get("pattern",""))
			tint = ROSE
		"lockdown":
			title = "Lockdown"
			help = "Exposure reached %d." % state.contact.exposure
			detail = "Break contact early. Stay clear to lower Exposure."
			tint = ROSE
	draw_rect(Rect2(504,315,912,5),tint)
	_label(560,388,NAMES[Study.Arsenal.LOADOUTS.find(state.identity.loadout)].to_upper()+run_label,20,tint,true)
	if incident:
		title = incident.verdict
		help = incident.chain
		_panel(504,211,912,91)
		_label(560,250,incident.network,23,BLUE,true)
		_label(560,282,incident.priority,22,SUN,true)
		if state.terminal=="extracted":
			_panel(504,779,912,78)
			_label(560,827,incident.tip,24,MINT,true)
		else:
			detail = incident.tip
	_label(560,475,title,46 if incident else 58,WHITE,true)
	_label(560,541,help,27,WHITE)
	_label(560,589,detail,24,BLUE)
	var actions := "Y   Retry      BACK   Sound      B   Quit" if pad else "R   Retry       M   Sound       Q   Quit"
	if state.terminal == "":
		actions = ("START   Resume      " if pad else "ESC   Resume      ")+actions
	_label(560,705,actions,23,MINT,true)
	_label(560,744,record,21,SUN,true)
	_label(560,623,setup_hint(pad),20,BLUE,true)
	if not custom:
		_label(560,656,("LB" if pad else "N") + ("   Start Residential trace" if state.has("nodes") else "   Start network practice"),21,BLUE,true)

static func heading(setup: Dictionary, _controller: bool) -> String:
	var scope := "LOCAL" if setup.get("eligible",false) else "UNRANKED"
	if setup.get("custom",false):
		scope="CUSTOM"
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
		"tutorial": return "Field training   •   Break contact and extract"
		"quick":
			if setup.has("shortcut"):
				return "Quick   •   Shortcut to "+setup.shortcut if setup.shortcut.length()<=17 else "Quick   •   Shortcut to the Pulse district"
			return "Quick   •   Take the shortcut to Civic Plaza"
		"standard": return "Standard   •   Take the long route through Transit Cut"
		"daily": return "Daily   •   Seven districts on today's shared route"
	if setup.get("contracts",false):
		return "Contracts   •   Core and timed side objectives"
	return "Workshop   •   Earn upgrades" if setup.workshop else "Patrol   •   Face a squad"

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

static func footer_text(controller: bool, fixed_kit := false) -> Array:
	if controller:
		return ["Fixed kit" if fixed_kit else "D-pad   Kit","A   Start","BACK   Controls","B   Back"]
	return ["Fixed kit" if fixed_kit else "← →   Kit","Enter   Start","K   Controls","Esc   Back"]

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
		_picker_button(KEY_1+i,"Arc Loom locked" if locked else NAMES[i],26,BLUE if locked else WHITE,index==i)
	_label(464,470,TRAITS[index],28,WHITE,true)
	_label(464,522,"Auto-fire    •    %d m range    •    %s" % [RANGES[index],BRIEF[index]],24,BLUE)
	_label(464,573,Notes.sync_hint(selection),24,SUN,true)
	_picker_button(KEY_DOWN,level_text(selection),32,SUN)
	_picker_button(KEY_TAB,("X" if pad else "TAB")+"   Mode     /     "+practice_mode(selection),24,MINT)
	_picker_button(KEY_HOME,"LB   Title" if pad else "Home   Title",22,BLUE)
	if selection.get("locked",false):
		_label(700,749,unlock_hint(),22,BLUE,true)
	var labels := footer_text(pad,selection.get("mode")=="tutorial")
	for i in FOOTER.size():
		_picker_button(FOOTER[i],labels[i],24,MINT,FOOTER[i]==KEY_ENTER)

# One indexed strip per translucent annulus. Keep the original projection,
# outline, winding and alpha on every sector, including the closing seam.
var _ring_indices := PackedInt32Array()

func _band(outer: PackedVector2Array, inner: PackedVector2Array):
	var n := outer.size()
	if n<3 or inner.size()!=n:return
	if _ring_indices.size()!=6*n:
		_ring_indices.clear()
		for i in n:
			var j := (i+1)%n
			_ring_indices.append_array(PackedInt32Array([i,j,n+j,i,n+j,n+i]))
	var vertices := outer.duplicate()
	vertices.append_array(inner)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_ring_indices,vertices,PackedColorArray([Color(ROSE,0.26)]))

# Several Wardens can target the same stationary courier. Allocate around
# the actual disk in deadline order, including coincident radii.
static func disk_badge(points:PackedVector2Array,center:Vector2,foot:Vector2,big:bool,used:Array[Rect2]) -> Rect2:
	var half:=Vector2(41,21) if big else Vector2(25,13)
	var best:=Rect2()
	var score:=-INF
	for edge in points:
		var place:=center.lerp(edge,0.68)
		var box:=Rect2(place-half,half*2)
		if not _vacant(box,used):continue
		var weight:=place.distance_squared_to(foot)
		if SCREEN.encloses(box):weight+=1e7
		if weight>score:
			score=weight
			best=box
	if best.has_area():used.append(best.grow(4))
	return best

func _danger(cam: Camera3D, f: Dictionary, badges:Array[Rect2]):
	var shape: String = f.get("shape","disk")
	if shape == "ring":
		var outer := forecast_polygon(cam,f)
		var core := f.duplicate()
		core.radius = f.innerRadius
		var inner := forecast_polygon(cam,core)
		_band(outer,inner)
		_outline(outer,ROSE,4)
		_outline(inner,ROSE,4)
		if f.get("kind")=="fogAnalyticsCloud" and state.has("strips"):
			for i in range(0,outer.size(),6):
				var bead:=outer[i].lerp(inner[i],0.14)
				draw_circle(bead,5,INK)
				draw_circle(bead,3,WHITE)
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
	draw_colored_polygon(points,Color(ROSE,0.26))
	_outline(points,ROSE,4)
	if shape=="disk" and f.get("kind")=="relayWarden" and state.has("strips"):
		# Inside the perimeter opposite the courier. Never widen the disk.
		var foot:=cam.unproject_position(_point(state.player))
		var center:=cam.unproject_position(_point(f))
		var box:=disk_badge(points,center,foot,enlarged,badges)
		if box.has_area():
			draw_rect(box,INK)
			_label(box.position.x,box.get_center().y+(11 if enlarged else 7),"#"+str(f.id),32 if enlarged else 18,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)
	if shape=="line" and state.tick>=f.hitTick and f.get("projectile",false):
		var at := cam.unproject_position(Vector3(f.frontX,f.y,f.frontZ)/256.0)
		var along := (cam.unproject_position(_point(f))-at).normalized()
		var wing := along.orthogonal()*14
		var head := PackedVector2Array([at-wing-along*5,at+along*12,at+wing-along*5])
		if state.has("strips") and f.get("kind")=="sutroSignalWitch":
			var start:=cam.unproject_position(Vector3(f.originX,f.y,f.originZ)/256.0)
			var tail:=at.move_toward(start,60)
			draw_line(tail,at,INK,12,true)
			draw_line(tail,at,WHITE,5,true)
			draw_line(tail-wing*0.65,tail+wing*0.65,INK,8,true)
			draw_line(tail-wing*0.65,tail+wing*0.65,ROSE,4,true)
		draw_circle(at,16,INK)
		draw_circle(at,10,ROSE)
		draw_polyline(head,WHITE,5,true)

const OFFER_TITLES := {"branch":"Choose a countermeasure","specialization":"Choose a specialization",
	"perk":"Choose a perk","optional":"Choose a reward"}

static func offer_status(clears: int) -> String:
	return "CHECKPOINT %02d    /    Time frozen. Release controls before choosing." % clears

static func offer_controls(controller: bool) -> String:
	return "D-pad   Browse       A   Confirm       B   Pause" if controller else "↑ ↓   Browse       Enter   Confirm       Esc   Pause"

static func offer_rect(row: int, big: bool) -> Rect2:
	return Rect2(0,214+row*244,1920,232) if big else Rect2(302,346+row*143,1316,132)

func _offer():
	draw_rect(Rect2(Vector2.ZERO,size),Color("041521bd"))
	_panel(245,132,1430,766)
	var build: Dictionary = state.build
	var title: String = OFFER_TITLES[build.pending]
	_label(301,206,title,46,WHITE,true)
	_label(301,252,offer_status(state.checkpoint.clears),22,BLUE,true)
	_label(301,312,Notes.offer(state,build.options[cursor])[1],29,SUN,true)
	for i in build.options.size():
		var id: String = build.options[i]
		var box := offer_rect(i,false)
		var y := box.position.y
		var active: bool = i == cursor
		draw_rect(box,MINT if active else LINE)
		var tint := INK if active else WHITE
		_label(330,y+46,Study.Choices.title(id),30,tint,true)
		var comparison: String = Notes.offer(state,id)[0]
		_label(888,y+46,comparison,25,INK if active else SUN,true,HORIZONTAL_ALIGNMENT_RIGHT,700)
		draw_multiline_string(ThemeDB.fallback_font,Vector2(330,y+83),Study.Choices.description(id),
			HORIZONTAL_ALIGNMENT_LEFT,1255,23,-1,tint)
	var hints := offer_controls(pad)
	_label(302,834,hints,25,MINT,true)

func _offering() -> bool:
	return state.has("build") and not str(state.build.get("pending","")).is_empty() and not stopped

func _draws_world_markers() -> bool:
	return str(state.get("terminal","")).is_empty() and selection.is_empty() and not _offering()

func _draws_caption() -> bool:
	return not caption.is_empty() and not stopped and selection.is_empty() and str(state.get("terminal","")).is_empty() and not _offering()
