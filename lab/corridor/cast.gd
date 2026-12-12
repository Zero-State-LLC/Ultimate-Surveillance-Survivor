extends Node3D
## U-02. Snapshot positions arrive in legacy world units. Heights are metres.
const Models := preload("res://models.gd")
const UNIT := preload("res://adapter.gd").METRES
var _models := Models.new()
var _courier := Node3D.new()
var _torso: MeshInstance3D
var _limbs := []
var _tick := -1
var _seed: int
var _frame: Dictionary

static func world(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x * UNIT, h, -p.y * UNIT)

static func _yaw(direction: Vector2) -> float:
	return atan2(-direction.x, direction.y)

func _ready() -> void:
	_courier.name = "Courier"
	add_child(_courier)
	_torso = _models.attach(_courier, "Jacket")
	for side in [-1,1]:
		var arm := _models.attach(_torso, "UpperArm", Vector3(.286*side,.48,0))
		var elbow := _models.attach(arm, "Forearm", Vector3(0,-.31,0))
		var leg := _models.attach(_courier, "Thigh")
		var knee := _models.attach(leg, "Shin", Vector3(0,-.39,0))
		var foot := _models.attach(knee, "Boot", Vector3(0,-.36,0))
		_limbs.append([side,arm,elbow,leg,knee,foot])

func _pose(s: Dictionary) -> void:
	_courier.position = world(s.pos)
	_courier.rotation.y = _yaw(s.facing)
	var run := 1.0 if s.moving else 0.0
	var phase: float = s.tick * .183
	var lean := .55 if s.active else .19 * run
	var lift := .848 - .112 * run * absf(sin(phase))
	_torso.position.y = lift
	_torso.rotation = Vector3(-lean, .16*run*sin(phase), 0)
	for limb in _limbs:
		var side: int = limb[0]
		var swing := side * sin(phase) * run
		var flex := maxf(0.0, side * cos(phase)) * run
		limb[1].rotation = Vector3(-.26 - .63*swing,0,side*.12)
		limb[2].rotation.x = .47 + .76*run
		limb[3].position = Vector3(.117*side,lift,0)
		limb[3].rotation.x = .12 + .62*swing + .31*flex
		limb[4].rotation.x = -.24 - 1.15*flex
		limb[5].rotation.x = -.12 - .62*swing + .24 + .43*flex

func present(s: Dictionary, _camera: Camera3D, _status: String) -> void:
	if _tick == s.tick and _seed == s.seed and is_same(_frame, s):
		return
	if s.tick < _tick or _seed != s.seed:
		for actor in _actors.values():
			actor.free()
		_actors.clear()
	_frame = s
	_tick = s.tick
	_seed = s.seed
	for id in _actors.keys():
		if not s.enemies.any(func(e): return e.id == id):
			_actors[id].free()
			_actors.erase(id)
	for sensor in _sensors.values():
		sensor.socket.visible = false
		sensor.field.visible = false
		sensor.edge.visible = false
	_pose(s)
	_effects(s)
	for c in s.cameras:
		_sensor(c, str(c.id), c.contact, true)

var _materials := {}
var _sensors := {}

func _ink(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = color
		mat.disable_fog = true
		if color.a < 1.0:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.render_priority = -3
		_materials[color] = mat
	return _materials[color]

func _decal(label: String) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = label
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return inst

static func _ribbon(vertices: PackedVector3Array, a: Vector3, b: Vector3, width: float) -> void:
	var n := (b-a).cross(Vector3.UP).normalized() * width * .5
	vertices.append_array([a+n, a-n, b+n, b+n, a-n, b-n])

static func _surface(vertices: PackedVector3Array) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return result

func _sensor(fact: Dictionary, key: String, active: bool, fixed: bool) -> void:
	if not _sensors.has(key):
		var socket := Node3D.new()
		socket.name = "Socket" + key
		add_child(socket)
		if fixed:
			_models.attach(socket, "Mast")
		var head := _models.attach(socket, "Camera", Vector3(0,2.28 if fixed else 1.75,0))
		_sensors[key] = {"socket":socket, "head":head, "field":_decal("Field"+key),
			"edge":_decal("Edge"+key), "points":PackedVector2Array()}
	var item: Dictionary = _sensors[key]
	var points: PackedVector2Array = fact.field
	var live := points.size() >= 3
	item.socket.visible = true
	item.socket.position = world(fact.pos)
	if fixed:
		item.socket.rotation.y = _yaw(fact.facing)
	elif live:
		item.socket.rotation.y = _yaw(points[points.size() >> 1] - points[0])
	item.field.visible = live
	item.edge.visible = live
	item.head.visible = live
	if not live:
		return
	if item.points != points:
		item.points = points.duplicate()
		var fill := PackedVector3Array()
		var edge := PackedVector3Array()
		var origin := world(points[0], .04)
		for i in range(2, points.size()):
			fill.append_array([origin,world(points[i-1],.04),world(points[i],.04)])
		for i in points.size():
			_ribbon(edge, world(points[i-1],.047), world(points[i],.047), .039)
		item.field.mesh = _surface(fill)
		item.edge.mesh = _surface(edge)
	item.field.material_override = _ink(Color("ff272d73") if active else Color("ff8d1649"))
	item.edge.material_override = _ink(Color("ff4649") if active else Color("ffbd47"))


# Reuse unit decals and marker nodes. The pool is bounded by simultaneous visible cues.
var _pool := []
var _cursor := 0
var _units := {}
var _actors := {}
const TEAL := Color("45ffda")
const FLARE := Color("ff4459")
const SUN := Color("ffbc42")
const VOID := Color("0a1524")
const WHITE := Color("fff5da")

func _unit(style: String) -> Mesh:
	if _units.has(style):
		return _units[style]
	var mesh: Mesh
	if style == "line":
		mesh = BoxMesh.new()
	else:
		var vertices := PackedVector3Array()
		for i in 64:
			var a := Vector3.RIGHT.rotated(Vector3.UP, i*TAU/64)
			var b := Vector3.RIGHT.rotated(Vector3.UP, (i+1)*TAU/64)
			if style == "disc":
				vertices.append_array([a,b,Vector3.ZERO])
			elif style != "dash" or i%4 < 2:
				var inner := .84 if style == "band" else .925
				vertices.append_array([a,b,b*inner,b*inner,a*inner,a])
		mesh = _surface(vertices)
	_units[style] = mesh
	return mesh

func _mark(style: String, at: Vector3, size: Vector3, color: Color, yaw := 0.0) -> void:
	if _pool.size() == _cursor:
		_pool.append(_decal("Cue%d" % _cursor))
	var inst: MeshInstance3D = _pool[_cursor]
	_cursor += 1
	inst.visible = true
	inst.mesh = _unit(style)
	inst.material_override = _ink(color)
	inst.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at)

func _circle(at: Vector2, h: float, r: float, color: Color, style := "ring") -> void:
	_mark(style, world(at,h), Vector3(r,1,r),color)

func _line(a: Vector2, b: Vector2, h: float, width: float, color: Color) -> void:
	var d := a.distance_to(b) * UNIT
	if d > .001:
		_mark("line",world((a+b)*.5,h),Vector3(width,.014,d),color,_yaw(b-a))

func _hostile(e: Dictionary, s: Dictionary) -> void:
	if not _actors.has(e.id):
		var model := _models.attach(self, e.kind)
		model.name = "Hostile%d" % e.id
		_actors[e.id] = model
	var bot: MeshInstance3D = _actors[e.id]
	var h: float = {"cableCarCorrelator":.37, "sutroSignalWitch":.73, "victorianVendor":.58}.get(e.kind,.94)
	bot.position = world(e.pos, h + .046*sin(s.tick*.08+e.id))
	bot.rotation.y = _yaw(e.facing)
	bot.rotation.x = -.12 if e.moving and h > .85 else 0.0
	var radius: float = e.radius * UNIT
	_circle(e.pos,.061,radius,Color("0a132867"),"disc")
	_circle(e.pos,.073,radius,FLARE if e.aware else SUN,"ring" if e.aware else "dash")
	if e.state == "telegraph":
		_circle(e.pos,.082,radius+.2,FLARE,"band")
		var cue: Dictionary = e.get("preview",{})
		match e.attack:
			"query", "receiptMine":
				if cue.has("radius"):
					for p in e.markers:
						_circle(p,.069,float(cue.radius)*UNIT,FLARE,"dash")
			"fogPulse","safetyRationale":
				if cue.has("edge"):
					for i in cue.edge.size():
						_line(cue.edge[i-1],cue.edge[i],.064,.042,FLARE)
			"independentReview","narrowTailoring","sutroBolt":
				for end in cue.get("lanes",[]):
					_line(e.pos,end,.079,.055,FLARE)
			"dash","charge":
				var trail: Array = cue.get("path",[])
				for k in range(1,trail.size()):
					_line(trail[k-1],trail[k],.082,.064,FLARE)
				if not trail.is_empty():
					_circle(trail.back(),.088,radius,FLARE,"dash")
	if e.id == s.target or e.id == s.secondary:
		_circle(e.pos,.085,radius+.105,WHITE,"dash")

func _effects(s: Dictionary) -> void:
	_cursor = 0
	_circle(s.pos,.062,.45,Color("020c1955"),"disc")
	_circle(s.pos,.07,.657,VOID,"band")
	_circle(s.pos,.08,.627,TEAL if not s.lethal else FLARE)
	_line(s.pos + s.facing*37, s.pos + s.facing*46, .087, .127, TEAL)
	if s.active or s.ghost or s.shield:
		_circle(s.pos,.084,.76,TEAL,"dash")
	if not s.spawn_hint.is_empty():
		_circle(s.spawn_hint.pos,.063,.5,SUN,"dash")
	if s.armed:
		var rect: Rect2 = s.limits.exit_rect
		var corners := [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
		for i in 4:
			_line(corners[i-1],corners[i],.057,.063,TEAL)
	else:
		_circle(s.objective,.054,.79,SUN,"dash")
	for e in s.enemies:
		_hostile(e,s)
	for hazard in s.hazards:
		if hazard.kind == "captainCamera":
			_sensor(hazard,"Boss%d" % hazard.id,hazard.armed,false)
		else:
			_circle(hazard.pos,.055,hazard.radius*UNIT,FLARE if hazard.armed else SUN,"ring" if hazard.armed else "dash")
			_circle(hazard.pos,.057,.168,FLARE,"disc")
	for shot in s.shots:
		var hostile: bool = shot.get("hostile",false)
		var tint := FLARE if hostile else SUN if shot.sync or shot.primed else TEAL
		var p: Vector2 = shot.pos
		var last: Vector2 = p-shot.velocity if hostile else shot.previous
		_line(last,p,.84,.082,tint)
		_circle(p,.85,shot.get("radius",6)*UNIT,tint,"disc")
		_circle(p,.854,.047,WHITE,"disc")
		_circle(p,.078,.109,VOID,"ring")
	for i in range(_cursor,_pool.size()):
		_pool[i].visible = false
