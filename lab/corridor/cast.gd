extends Node3D
## U-02. Snapshot positions arrive in legacy world units. Heights are metres.
const Models := preload("res://models.gd")
const UNIT := preload("res://adapter.gd").METRES
var _models := Models.new()
var _courier := Node3D.new()
var _figure: Node3D
var _tree: AnimationTree
var _tick := -1
var _seed: int
var _frame: Dictionary
var _heading := 0.0
var _move := 0.0
var _dash := 0.0
var _fate := ""
var _last := {}

const RUN_SPEED := 4.5
const UPPER := ["spine", "chest", "head", "upper_arm_L", "forearm_L", "upper_arm_R", "forearm_R"]
const CAST_ARM := ["chest", "upper_arm_R", "forearm_R"]

static func world(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x * UNIT, h, -p.y * UNIT)

static func _yaw_of(direction: Vector2) -> float:
	return atan2(-direction.x, direction.y)

func _ready() -> void:
	_courier.name = "Courier"
	add_child(_courier)
	_figure = _models.courier(_courier)
	var signal_light := OmniLight3D.new()
	signal_light.name = "Signal"
	signal_light.light_color = Color("ffe9c4")
	signal_light.light_energy = 0.55
	signal_light.omni_range = 3.2
	signal_light.omni_attenuation = 1.6
	signal_light.light_specular = 0.0
	signal_light.position = Vector3(0, 1.3, 0)
	_courier.add_child(signal_light)
	_build_tree()

func _exit_tree() -> void:
	_models.free_library()

func _clip(label: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = label
	return node

func _filtered(player: AnimationPlayer, bones: Array) -> AnimationNodeOneShot:
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.04
	shot.fadeout_time = 0.12
	shot.filter_enabled = true
	var reference := player.get_animation("run")
	for i in reference.get_track_count():
		var path := reference.track_get_path(i)
		if path.get_subname_count() > 0 and bones.has(String(path.get_subname(0))):
			shot.set_filter_path(path, true)
	return shot

## Locomotion is one graph: idle and run blend on measured ground speed, the dash and the two
## filtered upper-body one-shots layer over it, and the terminal clips take over at the end.
func _build_tree() -> void:
	var player := _figure.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		push_error("Courier asset has no clips")
		return
	for label in ["idle", "run"]:
		player.get_animation(label).loop_mode = Animation.LOOP_LINEAR
	var graph := AnimationNodeBlendTree.new()
	for label in ["idle", "run", "dodge", "hurt", "fire", "defeat", "complete"]:
		graph.add_node(label, _clip(label))
	graph.add_node("run_scale", AnimationNodeTimeScale.new())
	graph.add_node("dodge_seek", AnimationNodeTimeSeek.new())
	graph.add_node("fate_seek", AnimationNodeTimeSeek.new())
	graph.add_node("move", AnimationNodeBlend2.new())
	graph.add_node("dash", AnimationNodeBlend2.new())
	graph.add_node("shot", _filtered(player, CAST_ARM))
	graph.add_node("flinch", _filtered(player, UPPER))
	graph.add_node("fate", AnimationNodeBlend2.new())
	graph.add_node("ending", AnimationNodeBlend2.new())
	graph.connect_node("run_scale", 0, "run")
	graph.connect_node("move", 0, "idle")
	graph.connect_node("move", 1, "run_scale")
	graph.connect_node("dodge_seek", 0, "dodge")
	graph.connect_node("dash", 0, "move")
	graph.connect_node("dash", 1, "dodge_seek")
	graph.connect_node("shot", 0, "dash")
	graph.connect_node("shot", 1, "fire")
	graph.connect_node("flinch", 0, "shot")
	graph.connect_node("flinch", 1, "hurt")
	graph.connect_node("ending", 0, "defeat")
	graph.connect_node("ending", 1, "complete")
	graph.connect_node("fate_seek", 0, "ending")
	graph.connect_node("fate", 0, "flinch")
	graph.connect_node("fate", 1, "fate_seek")
	graph.connect_node("output", 0, "fate")
	_tree = AnimationTree.new()
	_tree.name = "Motion"
	_tree.tree_root = graph
	_figure.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	# Animation time is simulation time: the presenter advances it by ticks, never by wall clock.
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_tree.active = true

func _param(parameter: String, value: Variant) -> void:
	if _tree:
		_tree.set("parameters/" + parameter, value)

func _pose(s: Dictionary, ticks: int) -> void:
	var here := world(s.pos)
	var goal := _yaw_of(s.facing)
	var snap := ticks <= 0 or ticks > 30
	var dt := 1.0 / 60.0 if snap else ticks / 60.0
	var speed := 0.0
	if not snap and _last.has("pos"):
		speed = here.distance_to(_last.pos) / dt
	var dashing: bool = s.active > 0
	var running: bool = s.moving and not dashing
	var turn := 0.0
	if snap:
		_heading = goal
		_move = 1.0 if running else 0.0
		_dash = 1.0 if dashing else 0.0
	else:
		var before := _heading
		_heading = lerp_angle(_heading, goal, 1.0 - exp(-dt * 18.0))
		turn = angle_difference(before, _heading) / dt
		_move = move_toward(_move, 1.0 if running else 0.0, dt / 0.10)
		_dash = move_toward(_dash, 1.0 if dashing else 0.0, dt / (0.05 if dashing else 0.14))
	if dashing and not _last.get("dashing", false):
		_param("dodge_seek/seek_request", 0.0)
	if _last.has("hp") and s.hp < _last.hp and not snap:
		_param("flinch/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if _last.has("next_shot") and s.next_shot > _last.next_shot and not snap:
		_param("shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var fate: String = "" if s.outcome == "running" else ("complete" if s.outcome == "success" else "defeat")
	if fate != _fate:
		_fate = fate
		_after = 0.0
		_param("ending/blend_amount", 1.0 if fate == "complete" else 0.0)
		_param("fate_seek/seek_request", 0.0 if not snap else 2.0)
	_param("fate/blend_amount", 0.0 if fate == "" else 1.0)
	_param("move/blend_amount", _move)
	_param("dash/blend_amount", _dash)
	# Stride is authored for RUN_SPEED. Scaling playback by measured speed keeps the planted foot still.
	_param("run_scale/scale", clampf(speed / RUN_SPEED, 0.5, 1.5) if running and speed > 0.1 else 1.0)
	_courier.position = here
	_courier.rotation.y = _heading
	_figure.rotation.z = clampf(-turn * 0.018, -0.2, 0.2) * _move
	if _tree:
		_tree.advance(dt)
	_last = {"pos": here, "hp": s.hp, "next_shot": s.next_shot, "dashing": dashing}

## The kernel stops stepping at a terminal outcome, so no more ticks arrive. Play the defeat or
## completion clip out on presentation time. Nothing here reaches the simulation.
const ENDING := 1.2
var _after := 0.0

func _finish() -> void:
	if _fate == "" or _tree == null or _after >= ENDING:
		return
	var dt := minf(get_process_delta_time(), ENDING - _after)
	_after += dt
	_tree.advance(dt)

func present(s: Dictionary, _camera: Camera3D, _status: String) -> void:
	if _tick == s.tick and _seed == s.seed and is_same(_frame, s):
		_finish()
		return
	if s.tick < _tick or _seed != s.seed:
		for actor in _actors.values():
			actor.root.free()
		for ghost in _ghosts:
			ghost.root.free()
		_actors.clear()
		_ghosts.clear()
	var ticks: int = s.tick - _tick if _seed == s.seed else 0
	_frame = s
	_tick = s.tick
	_seed = s.seed
	_elapsed = ticks
	for id in _actors.keys():
		if not s.enemies.any(func(e): return e.id == id):
			_retire(id, ticks)
	for sensor in _sensors.values():
		sensor.socket.visible = false
		sensor.field.visible = false
		sensor.edge.visible = false
	_pose(s, ticks)
	_effects(s)
	_fade(ticks)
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
		item.socket.rotation.y = _yaw_of(fact.facing)
	elif live:
		item.socket.rotation.y = _yaw_of(points[points.size() >> 1] - points[0])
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
	item.field.material_override = _ink(Color("ff272d2e") if active else Color("e0902f14"))
	item.edge.material_override = _ink(Color("ff4649") if active else Color("ffbd47"))
	item.head.set_instance_shader_parameter("flare", 2.6 if active else 1.0)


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
		_mark("line",world((a+b)*.5,h),Vector3(width,.014,d),color,_yaw_of(b-a))

var _elapsed := 0
var _ghosts := []
const Motion := preload("res://motion.gd")

func _retire(id: int, ticks: int) -> void:
	var actor: Dictionary = _actors[id]
	_actors.erase(id)
	if ticks <= 0 or ticks > 30:
		actor.root.free()
		return
	actor.root.name = "Fallen%d" % id
	actor.left = 0.0
	_ghosts.append(actor)

## Defeated machines power down for a third of a second instead of vanishing.
func _fade(ticks: int) -> void:
	var dt := clampi(ticks, 0, 30) / 60.0
	for ghost in _ghosts.duplicate():
		ghost.left += dt
		var k: float = ghost.left / 0.34
		if k >= 1.0 or ticks <= 0 or ticks > 30:
			ghost.root.free()
			_ghosts.erase(ghost)
			continue
		ghost.root.position.y = ghost.base_y - 0.5 * k * k
		ghost.root.rotation.z = 0.5 * k
		ghost.root.scale = Vector3.ONE * (1.0 - 0.35 * k)
		for mesh in ghost.meshes:
			mesh.set_instance_shader_parameter("flare", maxf(0.0, 1.0 - k * 1.6))
			mesh.set_instance_shader_parameter("flash", (1.0 - k) * 0.8)

func _hostile(e: Dictionary, s: Dictionary) -> void:
	if not _actors.has(e.id):
		var model := _models.attach(self, e.kind)
		model.name = "Hostile%d" % e.id
		_actors[e.id] = Motion.adopt(model, e, _models)
	var actor: Dictionary = _actors[e.id]
	Motion.drive(actor, e, s, world(e.pos), _yaw_of(e.facing), _elapsed)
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
