extends Node3D
## U-12. Original civic bell. The shell places this root at the actor's ground point.
var bell := Node3D.new()
var bands: Array[Node3D] = []
var light := StandardMaterial3D.new()

var _shell := Node3D.new()
var _clapper := Node3D.new()
var _key := Node3D.new()
var _lugs: Array[Node3D] = []

func _init():
	add_child(bell)
	bell.add_child(_shell)
	bell.add_child(_clapper)
	bell.add_child(_key)
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var enamel := _metal(Color("872536"))
	var brass := _metal(Color("966432"))
	var ink := _metal(Color("120f19"))
	var satin := _metal(Color("c19355"))
	enamel.metallic = 0.14
	enamel.roughness = 0.33
	brass.metallic = 0.48
	ink.roughness = 0.72
	satin.roughness = 0.34
	# Nine courses of spun metal. A wide flare, one dark sound bow and a
	# continuous crimson waist read through the hoops at game scale.
	# The recessed throat is darker than the lip from both camera angles.
	_section(_shell,0.887,0.19,1.043,0.889,ink)
	_section(_shell,1.017,0.07,0.972,1.095,satin)
	_section(_shell,1.165,0.227,0.78,0.972,enamel)
	_section(_shell,1.64,0.72,0.63,0.78,enamel)
	_section(_shell,2.02,0.04,0.64,0.64,ink)
	_section(_shell,2.15,0.22,0.62,0.64,brass)
	_section(_shell,2.28,0.04,0.61,0.64,satin)
	_section(_shell,2.38,0.16,0.44,0.60,enamel)
	_section(_shell,2.50,0.08,0.35,0.44,ink)
	# Extend the shaft so the striker clears the skirt even at full swing.
	_section(_clapper,0.756,0.853,0.083,0.102,brass)
	_section(_clapper,0.395,0.16,0.151,0.319,satin)
	_section(_clapper,0.175,0.295,0.309,0.114,light)
	# A raised bail means the Bell still accepts the current hold.
	for side in [-1,1]:
		_block(_key,Vector3(0.224*side,2.655,0),Vector3(0.132,0.356,0.21),brass).rotation.z = side*0.24
		_block(_shell,Vector3(0.229*side,2.55,0),Vector3(0.185,0.108,0.249),satin)
	_block(_key,Vector3(0,2.891,0),Vector3(0.518,0.167,0.235),satin)
	for i in 3:
		var w := 0.46 - 0.131*i
		_block(_shell,Vector3(0,2.05,0.60+i*0.055),Vector3(w,w,0.10),[ink,satin,light][i]).rotation.z = PI/4
	# Wider metal ribbons, four punched seals each, one indexed tab per phase.
	# Fewer radial subdivisions pay for the relief and the clapper, keeping
	# exactly the same triangle count as the previous Bell.
	for i in 3:
		var orbit := Node3D.new()
		bands.append(orbit)
		bell.add_child(orbit)
		var hoop := TorusMesh.new()
		hoop.inner_radius = 1.15 + i*0.13
		hoop.outer_radius = hoop.inner_radius + 0.112
		hoop.rings = 22
		hoop.ring_segments = 4
		var rim := _part(orbit,hoop,brass if i%2 == 0 else satin)
		rim.scale.y = 1.037
		for j in 4:
			var arm := Vector3.RIGHT.rotated(Vector3.UP,PI*0.5*j)
			_block(orbit,arm*(hoop.outer_radius-0.056), Vector3(0.19,0.19,0.176),light).rotation.y = PI/4
		var lug := _block(bell, Vector3((i-1)*0.28,1.25,0.84),Vector3(0.17,0.12,0.12),satin)
		_lugs.append(lug)
		_join_fixed(orbit)
	_join_fixed(_shell)
	_join_fixed(_clapper)
	_join_fixed(_key)

func _block(parent: Node3D, at: Vector3, dimensions: Vector3, paint: StandardMaterial3D) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dimensions
	var part := _part(parent,shape,paint)
	part.position = at
	return part

# Each moving assembly shares the original stencil-capable finishes.
func _join_fixed(joint: Node3D):
	var batches := {}
	for part in joint.get_children():
		if not part is MeshInstance3D:
			continue
		var paint: Material = part.get_active_material(0)
		if not batches.has(paint):
			batches[paint] = SurfaceTool.new()
		batches[paint].append_from(part.mesh, 0, part.transform)
		part.free()
	for paint in batches:
		var part := MeshInstance3D.new()
		part.mesh = batches[paint].commit()
		part.mesh.surface_set_material(0,paint)
		joint.add_child(part)

func _metal(tint: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = tint
	finish.emission_enabled = true
	finish.emission = tint
	finish.emission_energy_multiplier = 0.21
	finish.metallic = 0.24
	finish.roughness = 0.46
	return finish

func _part(parent: Node3D, shape: PrimitiveMesh, finish: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	shape.material = finish
	part.mesh = shape
	parent.add_child(part)
	return part

func _section(parent: Node3D, y: float, height: float, top: float, bottom: float, finish: StandardMaterial3D):
	var shell := CylinderMesh.new()
	shell.radial_segments = 12
	shell.rings = 0 # Straight bands need no height rings; keeps the bell inside the boss triangle budget.
	shell.height = height
	shell.top_radius = top
	shell.bottom_radius = bottom
	_part(parent,shell,finish).position.y = y


# Toll telegraph. Anticipation is a function of the forecast alone: it builds over the kernel's 60-tick warning
# lead (daemon.gd _warn) to the due tick, so any tick shows the same pose however it was reached. The slam
# plays only for a confirmed resolution. Both outcomes recover with ready = tick + 120 (daemon.gd _recover),
# which dates them. With kernel events (consume), a daemonResolved event at that tick confirms the slam.
# Without them the snapshot decides: phase one cannot be interrupted, and in phase two only an interruption
# opens the vulnerable window (until = tick + 121). Phase three opens it for both outcomes, so there the view
# infers an interruption from the relay channel: a hold that reaches tribunal.gd DISRUPT_TICKS on that tick.
# A forecast that ends without a slam relaxes from the pose it reached. Reduced motion holds one static
# anticipation pose while the forecast is live.
const LEAD := 60
const RECOVERY := 120 # daemon.gd _recover: ready = tick + 120
const OPENING := 121 # daemon.gd _recover: vulnerableUntil = tick + 121
const RECOVER := 14
const RELAX := 8
var _disrupt := 30
var _wired := false
var _resolved := -1 # tick of the latest daemonResolved event
var _due := -1 # due tick of the last live forecast
var _seen := -1 # the last tick it was live
var _hold := Vector2i(-1, 0) # (tick, hold) last seen on the relay while a forecast was live

func _enter_tree():
	if ResourceLoader.exists("res://tribunal.gd"):
		_disrupt = int(load("res://tribunal.gd").get_script_constant_map().get("DISRUPT_TICKS", _disrupt))

# Kernel events for this tick, before present. Once wired, only daemonResolved confirms a slam.
func consume(events: Array):
	_wired = true
	for e in events:
		if e.eventType == "daemonResolved":
			_resolved = int(e.tick)

static func _reach(due: int, tick: int) -> float:
	var q := clampf(1.0 - float(due - tick) / float(LEAD), 0.0, 1.0)
	return 1.0 - (1.0 - q) * (1.0 - q)

# The tick of a confirmed resolution of the last toll, or -1.
func _struck(boss: Dictionary, tick: int) -> int:
	var at: int = int(boss.get("ready", 0)) - RECOVERY
	if at < 0 or tick < at:
		return -1
	if _wired:
		return at if _resolved == at else -1
	match int(boss.get("phase", 1)):
		1:
			return at
		2:
			return -1 if int(boss.get("vulnerableUntil", 0)) == at + OPENING else at
	return -1 if _hold.x >= 0 and _hold.x + _disrupt - _hold.y == at else at

func _telegraph(boss: Dictionary, tick: int, reduced: bool) -> Vector2:
	var forecast: Dictionary = boss.get("forecast", {})
	if forecast and tick < int(forecast.get("dueTick", 0)):
		_due = int(forecast.dueTick)
		_seen = tick
		if int(boss.get("hold", 0)) > 0:
			_hold = Vector2i(tick, int(boss.hold))
		else:
			_hold = Vector2i(-1, 0)
		return Vector2(1.0, 0.0) if reduced else Vector2(_reach(_due, tick), 0.0)
	if reduced or forecast:
		return Vector2.ZERO
	var struck := _struck(boss, tick)
	if struck >= 0 and tick - struck < RECOVER:
		return Vector2(0.0, 1.0 - smoothstep(0.0, float(RECOVER), float(tick - struck)))
	if struck < _seen and _seen >= 0 and tick >= _seen and tick - _seen < RELAX:
		return Vector2(_reach(_due, _seen) * (1.0 - smoothstep(0.0, float(RELAX), float(tick - _seen))), 0.0)
	return Vector2.ZERO

func present(state: Dictionary, reduced: bool):
	var boss: Dictionary = state.daemon
	var time: float = 0.0 if reduced else state.tick/60.0
	# Toll telegraph: the bell rises and gathers its bands, then slams down as the bands burst flat into
	# the ring hazard on the due tick.
	var cue := _telegraph(boss, int(state.tick), reduced)
	# Incline the housing towards the street camera about its own axle. The
	# actor's world anchor and every projected circle remain untouched.
	bell.rotation = Vector3(-0.49,atan2(7,14)-rotation.y,0)
	bell.scale = Vector3(1.0 + 0.07*cue.y, 1.0 - 0.1*cue.y, 1.0 + 0.07*cue.y)
	var lift := sin(time*2.5)*0.06 + 0.32*cue.x - 0.14*cue.y
	bell.position = Vector3.UP*(1.73+lift) - bell.basis*Vector3.UP*1.55
	# A pendulum about the mouth, with a held off-centre pose for reduced
	# motion. Only a confirmed toll carries the head past vertical.
	var axle := Vector3(0,1.067,0)
	_clapper.rotation.z = 0.62*cue.x - 0.32*cue.y
	_clapper.position = axle-_clapper.basis*axle+Vector3(0,-0.26*cue.x,0.57)
	var open: bool = boss.get("relayOpen",false) and boss.has("hold")
	if open:
		open = preload("res://overlay.gd").relay_in_time(boss,int(state.tick))
	_key.position.y = 0.0 if open else -0.15
	var changing: bool = state.tick < boss.transitionUntil
	var exposed: bool = state.tick < boss.vulnerableUntil
	light.albedo_color = Color("ffb648") if changing else (Color("39c8d8") if exposed else Color("ef4b47"))
	for i in bands.size():
		var band := bands[i]
		band.visible = i < boss.phase
		_lugs[i].visible = band.visible
		var tilt := (0.0 if changing else 0.49 + i*0.04) * (1.0 - 0.49*cue.x) * (1.0 - cue.y)
		var wind := cue.x * (1.6 if i%2 == 0 else -1.6)
		# Opposing inclinations keep separate crossing arcs in the
		# static pose. The burst still flattens them on a confirmed hit.
		var azimuth := 0.58 + i*PI if reduced else (i+1)*PI/2 + time*(1.1 if i%2 == 0 else -1.4) + wind
		band.rotation = Vector3(tilt,azimuth,0)
		band.scale = Vector3.ONE * (1.0 - 0.2*cue.x + 0.5*cue.y)
		band.position.y = 1.19 + i*0.17 if exposed else (1.27 + i*0.26 if changing else 1.57)
