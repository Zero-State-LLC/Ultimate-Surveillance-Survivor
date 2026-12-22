extends SceneTree
## C5-F · A03–05 A07 A09 A12. Civic fields through World, Contact and Overlay.
const Route := preload("res://route.gd")
const Contact := preload("res://contact.gd")
const Nodes := preload("res://nodes.gd")
const Arsenal := preload("res://arsenal.gd")
const Traversal := preload("res://traversal.gd")
const Director := preload("res://director.gd")
const U := 256
const VIEW := preload("res://main.gd").VIEW
const EPS := 0.006 # Design pixels, well under one Q8 unit at the gameplay camera.

# Independent outlines in local metres. Trace the *lit* side of the two
# Residential shadows in docs/fields.md, including both re-entrant corners.
# Remaining stations are rectangular, in X0 Z0 X1 Z1 order.
const OUTLINES := {
	"71":[-9,-13, -1,-13, -1,1, -3,1, -3,-6, -7,-6, -7,-4, -8,-4, -8,-2, -9,-2],
	"72":[11,-17, 18,-17, 18,-11, 11,-11, 11,-12, 12,-12, 12,-13, 14,-13, 14,-15, 12,-15, 12,-16, 11,-16],
	"74":[-12,-15,2,-9], "75":[-2,-5,12,-1],
	"77":[-11,2,3,7], "78":[-3,2,11,7],
	"80":[-18,-18,-10,-10], "81":[10,-18,18,-10],
	"83":[-18,-19,-9,-9], "84":[9,-19,18,-9],
	"86":[-18,-22,-8,-6], "87":[8,-22,18,-6],
	"89":[-18,-22,-8,-6], "90":[8,-22,18,-6]
}

# Observe projected geometry requested during the normal draw signal. Return
# the original points unchanged. This cannot establish final pixel legibility.
class Street extends "res://overlay.gd":
	var fills := {}
	var rims := {}

	func clear_geometry():
		fills.clear()
		rims.clear()

	func field_polygon(cam: Camera3D, rect: Dictionary, y: int) -> PackedVector2Array:
		var polygon := super.field_polygon(cam, rect, y)
		for sensor in state.contact.cameras:
			if rect in sensor.field:
				if not fills.has(sensor.id):
					fills[sensor.id] = []
				fills[sensor.id].append(polygon)
		return polygon

	func field_perimeter(cam: Camera3D, field: Array, y: int, contact: bool) -> Dictionary:
		var rim := super.field_perimeter(cam, field, y, contact)
		for sensor in state.contact.cameras:
			if field == sensor.field:
				rims[sensor.id] = rim
		return rim


var street := Street.new()
var eye := Camera3D.new()
var sim := Contact.new()
var where := ""
var sense_tick := 0
var samples := 0
var interiors := 0
var edges := 0


func _initialize():
	run.call_deferred()


func fail(why: String) -> bool:
	print("FAIL ", where, " ", why)
	return false


func redraw(frame: Dictionary):
	var p: Dictionary = frame.player
	var at := Vector3(p.x,p.y,p.z)/U
	eye.look_at_from_position(at + VIEW, at, Vector3.UP)
	street.clear_geometry()
	street.set_view(frame, "", false, true, false)
	street.queue_redraw()
	await process_frame


func outline(sensor: Dictionary, pad: Dictionary) -> PackedVector2Array:
	var row: Array = OUTLINES[sensor.id]
	if row.size() == 4:
		row = [row[0],row[1], row[2],row[1], row[2],row[3], row[0],row[3]]
	var points := PackedVector2Array()
	for i in range(0,row.size(),2):
		points.append(Vector2(pad.x + row[i]*U, pad.z + row[i+1]*U))
	return points


func on_lines(p: Vector2, points: PackedVector2Array, closed := false) -> bool:
	for i in range(0, points.size(), 1 if closed else 2):
		var near := Geometry2D.get_closest_point_to_segment(p,points[i],points[(i+1)%points.size()])
		if near.distance_to(p) <= EPS:
			return true
	return false


func contains(p: Vector2, polygon: PackedVector2Array) -> bool:
	return on_lines(p,polygon,true) or Geometry2D.is_point_in_polygon(p,polygon)


# The test may probe a rim inside a solid. These are queries at the sensing
# interface. Actual movement and accessible cover are checked separately.
func probe(sensor: Dictionary, index: int, shape: PackedVector2Array, point: Vector2) -> bool:
	var player := {"id":"124","surface":sensor.surface,"x":int(point.x),"y":sensor.y,"z":int(point.y)}
	samples += 1
	sense_tick += 1
	var result: Dictionary = sim.step(sense_tick,player,{}).snapshot.cameras[index]
	var expected := contains(point,shape)
	var screen := eye.unproject_position(Vector3(point.x,sensor.y,point.y)/U)
	if not root.get_visible_rect().has_point(screen):
		return fail(str("sample outside viewport ",point," -> ",screen))
	var marked := on_lines(screen,street.rims[sensor.id].edges)
	var filled := false
	for polygon in street.fills[sensor.id]:
		if contains(screen,polygon):
			filled = true
			break
	if expected != result.contact or filled != expected or marked != on_lines(point,shape,true):
		return fail(str("Q8 ",point," expected ",expected," contact ",result.contact," fill ",filled," rim ",marked))
	return true


func section(sensor: Dictionary, index: int, shape: PackedVector2Array, a: Vector2, b: Vector2) -> bool:
	var normal := (b-a).orthogonal().normalized()
	for d in [-1,0,1]:
		if not probe(sensor,index,shape,(a+b)*0.5 + d*normal):
			return false
	return true


func inspect_field(frame: Dictionary, pad: Dictionary, index: int, idle: bool) -> bool:
	var sensor: Dictionary = frame.contact.cameras[index]
	var shape := outline(sensor,pad)
	# Frame each view from walkable ground near the middle of the field.
	var focus := Rect2(shape[0],Vector2.ZERO)
	for point in shape:
		focus = focus.expand(point)
	var at := focus.get_center()
	if sensor.id == "71":
		at = Vector2(pad.x-4*U,pad.z-8*U)
	if sensor.id in ["77","78"]:
		at = Vector2(0,6*U)
	if idle:
		at = Vector2(focus.get_center().x,focus.end.y+U*0.5)
	frame.player.merge({"surface":pad.id,"x":int(at.x),"y":pad.y,"z":int(at.y)},true)
	sense_tick += 1
	frame.tick = sense_tick
	frame.contact = sim.step(sense_tick,frame.player,{}).snapshot
	await redraw(frame)
	if sensor.y != pad.y or not street.fills.has(sensor.id) or not street.rims.has(sensor.id):
		return fail("missing field at ground height")
	var rim: Dictionary = street.rims[sensor.id]
	var live: bool = frame.contact.cameras[index].contact
	if live == idle or rim.dashes.is_empty() != live:
		return fail("live fields must be solid and idle fields dashed")
	for point in rim.dashes:
		if not on_lines(point,rim.edges):
			return fail("idle dash off the perimeter")
	for polygon in street.fills[sensor.id]:
		if Geometry2D.triangulate_polygon(polygon).is_empty():
			return fail("degenerate field fill")
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i+1)%shape.size()]
		edges += 1
		if not probe(sensor,index,shape,a) or not section(sensor,index,shape,a,b):
			return false
	# Shared tile edges must never read as a safe route through a field.
	for i in sensor.field.size():
		var a: Dictionary = sensor.field[i]
		for j in range(i+1,sensor.field.size()):
			var b: Dictionary = sensor.field[j]
			var lo := Vector2(maxi(a.x0,b.x0),maxi(a.z0,b.z0))
			var hi := Vector2(mini(a.x1,b.x1),mini(a.z1,b.z1))
			if hi.x < lo.x or hi.y < lo.y or hi == lo:
				continue
			if hi.x > lo.x and hi.y > lo.y:
				return fail("overlapping tile interiors")
			interiors += 1
			if not section(sensor,index,shape,lo,hi):
				return false
	return true


func position(x: int, z: int) -> Dictionary:
	return {"id":"124","surface":"21","x":x*U,"y":0,"z":z*U,"carryX":0,"carryZ":0}


# Fire from 8 m north of the HVAC's far edge and from just east of the mist.
# Use the actual starting Scout's combat record as the target at each exit.
func cover(recipe: Dictionary, scout: Dictionary) -> bool:
	var ground := Traversal.new(recipe,["open"])
	for mist in [false,true]:
		var p := position(-49,-14) if mist else position(-69,-8)
		var end := position(-52,-14) if mist else position(-69,0)
		if Director.visible(p,end,recipe.solids) != mist:
			return fail("patrol visibility across cover")
		var weapon := Arsenal.new()
		weapon.reset(recipe)
		weapon.configure("civicPulse")
		var target := scout.duplicate()
		target.merge({"x":end.x,"z":end.z},true)
		weapon.live().enemies.append(target)
		var events := []
		for t in range(1,17):
			weapon.resolve(t,p,{"targetCycle":false},events)
		if events.any(func(e): return e.eventType == "damage" and e.secondaryId == scout.id) != mist:
			return fail("Civic Pulse cover")
		var hits := ground.sweep(p,end.x-p.x,end.z-p.z)
		if mist and (hits or p.x != end.x):
			return fail("mist blocked movement")
		if not mist and (hits.size() != 1 or hits[0].id != "64" or p.z != -7*U):
			return fail("HVAC did not stop one metre from the face")
	var edge := position(-72,-8)
	if ground.sweep(edge,0,8*U) or edge.z != 0:
		return fail("the tangent bypass is blocked")
	return true


# Suppress 77 from the edge of its interaction zone. Walk 7.5 m east to
# Relay 79 in 100 ticks and let the shutter reopen while 78 is still live.
func shutters(recipe: Dictionary, frame: Dictionary) -> bool:
	var nodes := Nodes.new()
	nodes.reset(recipe)
	sim.reset(recipe,true)
	var ground := Traversal.new(recipe,["open"])
	var p: Dictionary = frame.player
	p.merge({"surface":"23","x":-1920,"y":2*U,"z":6*U},true)
	for t in range(1,181):
		if t > 60 and t <= 160 and ground.sweep(p,roundi((t-160)*19.2)-p.x,0):
			return fail("Plaza crossing blocked")
		var result := nodes.step(t,p,{"interact":t<=60,"targetCycle":false},false)
		var seen := sim.step(t,p,result.disabled)
		if t not in [59,60,179,180]:
			continue
		frame.tick = t
		frame.nodes = result.snapshot
		frame.contact = seen.snapshot
		var left: Dictionary = frame.contact.cameras[4]
		var right: Dictionary = frame.contact.cameras[5]
		var open: bool = t == 59 or t == 180
		if left.status != ("active" if open else "suppressed") or frame.contact.recoveryFloor != 0:
			return fail(str("Plaza shutter status or loss at ",t))
		if left.contact != open or right.contact != (t>=179) or (t>=179 and p.x != 0):
			return fail(str("Plaza contact at ",t))
		await redraw(frame)
		var expected := ["77","78"] if open else ["78"]
		if street.fills.keys() != expected or street.rims.keys() != expected:
			return fail(str("Plaza shutter at ",t," has rims ",street.rims.keys()))
		if street.rims["78"].dashes.is_empty() != right.contact:
			return fail(str("Plaza remaining field at ",t))
	return true


func run():
	root.add_child(eye)
	eye.fov = 43
	root.add_child(street)
	street.draw.connect(street.clear_geometry)
	await process_frame
	var route := Route.new()
	var digests := HashingContext.new()
	digests.start(HashingContext.HASH_SHA256)
	var tested := 0
	for mode in ["quick","standard","daily"]:
		for seed in 100:
			where = str(mode," seed ",seed)
			if not route.operation(mode,str(seed),"civicPulse","normal",false,true):
				fail("admission")
				quit(1)
				return
			var frame := route.state.duplicate(true)
			var recipe: Dictionary = route.world.recipe
			sim.reset(recipe)
			sense_tick = 0
			if frame.identity.rulesetVersion != "uss-rules-003" or frame.contact.cameras.size() != OUTLINES.size():
				fail("wrong identity or Camera count")
				quit(1)
				return
			digests.update(route.world.recipeDigest.to_utf8_buffer())
			street.layout = recipe
			street.contrast = (seed & 2) != 0
			street.enlarged = (seed & 4) != 0
			street.reduced = (seed & 8) != 0
			for i in OUTLINES.size():
				var sensor: Dictionary = frame.contact.cameras[i]
				where = str(mode," seed ",seed," Camera ",sensor.id)
				var pad: Dictionary = recipe.surfaces[i>>1]
				if sensor.id != OUTLINES.keys()[i] or sensor.surface != pad.id or not await inspect_field(frame,pad,i,seed%2 == 1):
					print("FAIL field ",where)
					quit(1)
					return
				tested += 1
			where = str(mode," seed ",seed)
			if not cover(recipe,route.state.pulse.enemies[0]) or not await shutters(recipe,frame):
				quit(1)
				return
		print("checked ",mode," fields ",tested)
	if tested != 4200 or edges != 21000 or interiors == 0:
		print("FAIL incomplete sweep ",tested," fields ",edges," edges ",interiors," seams")
		quit(1)
		return
	print("PASS civic projected fields ",tested," edges ",edges," interior seams ",interiors,
		" samples ",samples," recipes ",digests.finish().hex_encode())
	quit()
