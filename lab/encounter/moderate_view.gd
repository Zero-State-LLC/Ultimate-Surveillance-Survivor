extends Node3D
## U-13 / C2. The composition root owns ground position and heading.
const PIVOT := Vector3(0, 1.495, -0.618)
# Raised outward hooks keep the load above the Courier on the first Safety approach.
const PAN_HOOK := 1.151
const PAN_REACH := 2.18
const CHAIN_DROP := 0.182
var court := Node3D.new()
var beam := Node3D.new()
var pans: Array[Node3D] = []
var rays: Array[Node3D] = []
var shutters: Array[Node3D] = []
var _notice: Array[MeshInstance3D] = []
var gold := _metal(Color("d29a37"))
var enamel := _metal(Color("26323f"))
var ivory := _metal(Color("cfc5ae"))
var plum := _metal(Color("3f3856"))
var signal_light := StandardMaterial3D.new()
var _trim: Node3D
var _ray_angles: Array[float] = []
var _charged := false

# Retain the silhouette, scale, lamp colors and all moving parts of the stock Court.
func bind_skin(decl: Dictionary):
	if _trim:
		_trim.free()
		_trim = null
	var paints: Array = {
		"": ["d29a37", "26323f", "cfc5ae"],
		"slate": ["dda663", "2f4869", "e0ded1"],
		"harbor": ["eab578", "205a61", "efe6cc"],
		"moss": ["cba066", "445838", "ede2c4"]
	}[decl.get("palette", "")]
	_tint(gold,Color(paints[0]))
	_tint(enamel,Color(paints[1]))
	_tint(ivory,Color(paints[2]))
	if decl.get("shape", "standard") == "standard":
		return
	_trim = Node3D.new()
	beam.add_child(_trim)
	for sign_x in [-1, 1]:
		if decl.shape == "pilot":
			_bar(_trim, Vector3(sign_x*1.40, 0.28, -0.03), Vector3(0.88, 0.13, 0.22), gold).rotation.z = sign_x*0.34
			_bar(_trim, Vector3(sign_x*1.58, 0.21, 0.0), Vector3(0.62, 0.10, 0.19), enamel).rotation.z = sign_x*0.34
		else:
			_bar(_trim, Vector3(sign_x*1.59, 0.19, 0), Vector3(0.39, 0.39, 0.24), gold).rotation.z = PI/4
			_bar(_trim, Vector3(sign_x*1.59, 0.19, 0.05), Vector3(0.32, 0.32, 0.19), enamel).rotation.z = PI/4

func _init():
	signal_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.metallic = 0.44
	gold.roughness = 0.34
	plum.metallic = 0.0
	plum.roughness = 0.81
	plum.emission_energy_multiplier = 0.34
	enamel.roughness = 0.44
	ivory.roughness = 0.8
	add_child(court)
	court.add_child(beam)
	beam.position = PIVOT
	_commissioner()
	# Winged diamond emitter above the peaked cap. Its twin shutters and phase
	# rays belong to the boss, without Camera integrity or an interaction ring.
	_bar(court,PIVOT,Vector3(0.641,0.641,0.39),gold).rotation.z = PI/4
	_bar(court,PIVOT+Vector3(0,0,0.12),Vector3(0.531,0.531,0.33),enamel).rotation.z = PI/4
	_bar(court,PIVOT+Vector3(0,0,0.32),Vector3(0.41,0.41,0.15),signal_light).rotation.z = PI/4
	# The raised fulcrum and setback leave a dark gap around the peaked cap.
	_bar(court,Vector3(0,0.772,-0.416),Vector3(0.136,1.49,0.14),enamel).rotation.x = -0.215
	_join_fixed(court)
	# Upturned outriggers keep the loads high without moving the body.
	for side: int in [-1,1]:
		var base := Vector3(side*0.512,0.06,-0.04)
		var reach := Vector2(PAN_REACH-1.0,PAN_HOOK-0.10)
		var tip := Vector3(side*(1.0+reach.x*0.5),0.10+reach.y*0.5,-0.04)
		for trim in [true,false]:
			var size := Vector3(1.08,0.26,0.21) if trim else Vector3(1.09,0.13,0.235)
			var finish := gold if trim else plum
			_bar(beam,base,size,finish).rotation.z = side*0.094
			size.x = reach.length() + (0.05 if trim else 0.06)
			_bar(beam,tip,size,finish).rotation.z = side*reach.angle()
		# The sliding pin keeps the hook joined during the verdict lift.
		_bar(beam,Vector3(side*PAN_REACH,PAN_HOOK,0),Vector3(0.098,0.52,0.108),gold)
		_bar(beam,Vector3(side*1.0,0.10,0.04),Vector3(0.27,0.27,0.21),gold).rotation.z = PI/4
	_join_fixed(beam)
	for side: int in [-1,1]:
		# Gilded pans hang level even when the policy tips the beam.
		var pan := Node3D.new()
		beam.add_child(pan)
		pans.append(pan)
		pan.position = Vector3(side*PAN_REACH,PAN_HOOK,0)
		_bowl(pan,-1.24,0.24,0.682,0.275,gold)
		_bowl(pan,-1.09,0.07,0.697,0.697,gold)
		if side > 0:
			_cameras(pan)
			_bowl(pan,-1.05,0.023,0.656,0.656,enamel)
		else:
			_appeal(pan)
		# Lower the entire cargo, retaining the bowl's world clearance.
		for load in pan.get_children():
			load.position.y -= CHAIN_DROP
		_bar(pan,Vector3(0,0.024,0.01),Vector3.ONE*0.251,gold).rotation.z = PI/4
		var cable := Vector2(0.623,1.11+CHAIN_DROP)
		for edge in [-1,1]:
			var at := Vector3(0.5*edge*cable.x,-0.5*cable.y,-0.099)
			_bar(pan,at,Vector3(0.075,cable.length(),0.071),gold).rotation.z = edge*atan2(cable.x,cable.y)
		_join_fixed(pan)
		if side<0:
			# Keep the petition's velvet insert as a standalone dish in
			# Creator previews. Its material is unique on this pan.
			_bowl(pan,-1.05-CHAIN_DROP,0.023,0.656,0.656,plum)
		var plate := _bar(court,Vector3.ZERO,Vector3(0.14,0.59,0.12),ivory)
		shutters.append(plate)
		for i in 3:
			var ray := Node3D.new()
			court.add_child(ray)
			ray.position = PIVOT
			ray.rotation.z = side*(0.27+0.27*i)
			rays.append(ray)
			_ray_angles.append(ray.rotation.z)
			# Step each pair out so all six tips clear both shutters during a verdict.
			var reach := 0.71+0.11*i
			_bar(ray,Vector3(0,0.5*reach+0.09,-0.17),Vector3(0.105,reach-0.18,0.12),gold)
			_bar(ray,Vector3(0,reach,-0.17),Vector3.ONE*0.16,signal_light).rotation.z = PI/4
	# Four raised quarter-second marks over the incoming pan. No animation clock.
	for i in 4:
		var mark := _bar(court, Vector3.ZERO, Vector3(0.16,0.32,0.13), ivory)
		mark.hide()
		_notice.append(mark)

# Three impounded domes. Dark pupils ringed in verdict light keep them
# distinct from the unbroken pale paper even with no colour or motion.
func _cameras(pan: Node3D):
	for i in [-1,0,1]:
		var pos := Vector3(i*0.335,-0.288 if i == 0 else -0.807,0.121 if i == 0 else 0.175)
		var glass := SphereMesh.new()
		glass.radial_segments = 8
		glass.rings = 3
		glass.radius = 0.279
		glass.height = 0.561
		_part(pan,pos,glass,enamel)
		var hood := _taper(pan,pos+Vector3.UP*0.206,Vector3(0.555,0.114,0.555),0.74,gold)
		hood.rotation.z = -i*0.20
		var mount := _taper(pan,pos+Vector3(i*0.032,0.049,0.221),Vector3(0.491,0.105,0.491),0.94,gold)
		mount.rotation.x = 1.25
		var rim := _taper(pan,pos+Vector3(i*0.032,0.079,0.298),Vector3(0.415,0.061,0.415),1.0,signal_light)
		rim.rotation.x = 1.25
		var pupil := _taper(pan,pos+Vector3(i*0.032,0.117,0.368),Vector3(0.319,0.121,0.319),0.91,enamel)
		pupil.rotation.x = 1.25

# A single petition. Two creases and a punched brass seal break up the page.
func _appeal(pan: Node3D):
	# Cant the page toward both street elevations. Leave the dark velvet
	# visible on either side of the single ivory sheet even in grayscale.
	_bar(pan,Vector3(-0.007,-0.911,0.213),Vector3(0.512,0.338,0.054),ivory).rotation = Vector3(-0.536,0,-0.039)
	_bar(pan,Vector3(0.001,-0.536,0.117),Vector3(0.512,0.457,0.057),ivory).rotation = Vector3(-0.056,0,-0.039)
	_bar(pan,Vector3(0.018,-0.225,0.153),Vector3(0.512,0.258,0.049),ivory).rotation = Vector3(0.712,0,-0.043)
	_bar(pan,Vector3(0.02,-0.112,0.181),Vector3(0.512,0.16,0.049),ivory).rotation = Vector3(-0.84,0,-0.043)
	_bar(pan,Vector3(-0.057,-0.608,0.162),Vector3(0.187,0.187,0.05),gold).rotation.z = PI/4
	_bar(pan,Vector3(0.003,-0.364,0.164),Vector3(0.353,0.041,0.021),gold).rotation.z = -0.036
	_bar(pan,Vector3(-0.05,-0.43,0.164),Vector3(0.234,0.023,0.021),gold).rotation.z = -0.036

# Long double-breasted coat. Shoulder piping and white gloves put the
# silhouette in front of the scale rail, including in monochrome.
func _commissioner():
	_taper(court,Vector3(0,-0.94,0.10),Vector3(1.398,0.754,0.853),0.677,plum)
	_taper(court,Vector3(0,-1.29,0.10),Vector3(1.423,0.087,0.876),0.974,enamel)
	_bar(court,Vector3(0,-0.99,0.48),Vector3(0.05,0.57,0.055),enamel).rotation.x = -0.12
	_taper(court,Vector3(0,-0.31,0.11),Vector3(0.97,0.74,0.777),1.245,plum)
	_taper(court,Vector3(0,-0.61,0.10),Vector3(1.07,0.14,0.869),1.0,enamel)
	_bar(court,Vector3(0,-0.61,0.51),Vector3(0.18,0.13,0.05),gold)
	_bar(court,Vector3(0,-0.207,0.53),Vector3(0.218,0.345,0.097),ivory)
	_bar(court,Vector3(0,-0.169,0.579),Vector3(0.11,0.217,0.049),plum)
	for side: int in [-1,1]:
		_taper(court,Vector3(side*0.29,-1.38,0.22),Vector3(0.32,0.31,0.49),0.85,enamel)
		_bar(court,Vector3(side*0.29,-1.51,0.28),Vector3(0.33,0.09,0.53),plum)
		_bar(court,Vector3(side*0.229,-0.186,0.508),Vector3(0.264,0.59,0.104),enamel).rotation.z = -side*0.58
		_bar(court,Vector3(side*0.248,-0.233,0.575),Vector3(0.058,0.486,0.046),gold).rotation.z = -side*0.58
		_bar(court,Vector3(side*0.335,-0.051,0.58),Vector3(0.247,0.098,0.048),plum).rotation.z = side*0.3
		for i in 3:
			_bar(court,Vector3(side*0.16,-0.393-i*0.198,0.487),Vector3(0.087,0.087,0.089),gold).rotation.z = PI/4
		_taper(court,Vector3(side*0.659,-0.31,0.14),Vector3(0.367,0.677,0.47),1.21,plum).rotation.z = side*0.16
		_taper(court,Vector3(side*0.637,-0.004,0.15),Vector3(0.57,0.174,0.605),0.785,gold)
		_bar(court,Vector3(side*0.623,0.084,0.164),Vector3(0.366,0.069,0.178),enamel)
		_taper(court,Vector3(side*0.723,-0.649,0.233),Vector3(0.389,0.231,0.435),0.955,enamel).rotation.x = -0.27
		_bar(court,Vector3(side*0.722,-0.693,0.442),Vector3(0.247,0.055,0.047),gold)
		_taper(court,Vector3(side*0.723,-0.84,0.299),Vector3(0.256,0.256,0.308),1.13,ivory)
		_bar(court,Vector3(side*0.626,-0.806,0.412),Vector3(0.121,0.159,0.137),ivory).rotation.z = -side*0.271
		_bar(court,Vector3(side*0.301,-0.998,0.462),Vector3(0.043,0.495,0.053),enamel).rotation.z = side*0.142
	# Recessed eyes, handlebar moustache and visor above the large collar.
	_taper(court,Vector3(0,0.205,0.29),Vector3(0.655,0.53,0.555),1.08,ivory)
	_taper(court,Vector3(0,0.057,0.443),Vector3(0.325,0.22,0.253),1.365,ivory)
	_bar(court,Vector3(0,0.279,0.567),Vector3(0.544,0.106,0.073),enamel)
	for side: int in [-1,1]:
		_bar(court,Vector3(side*0.118,0.135,0.579),Vector3(0.24,0.086,0.09),enamel).rotation.z = side*0.22
		_bar(court,Vector3(side*0.114,0.30,0.59),Vector3(0.126,0.042,0.04),gold).rotation.z = side*0.17
	_bar(court,Vector3(0,0.239,0.594),Vector3(0.09,0.145,0.085),ivory)
	_taper(court,Vector3(0,0.59,0.23),Vector3(0.769,0.291,0.691),1.31,enamel).rotation.z = -0.086
	_taper(court,Vector3(0,0.477,0.231),Vector3(0.796,0.096,0.786),1.08,gold).rotation.z = -0.065
	_taper(court,Vector3(0,0.418,0.489),Vector3(0.861,0.092,0.634),0.98,enamel).rotation.x = -0.087
	_bar(court,Vector3(0,0.625,0.661),Vector3(0.189,0.189,0.071),gold).rotation.z = PI/4

# One surface per finish per rigid joint. A shared material keeps Creator
# palettes and the Courier's stencil mask live after joining the parts.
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
		var mesh: ArrayMesh = batches[paint].commit()
		mesh.surface_set_material(0,paint)
		var part := MeshInstance3D.new()
		part.mesh = mesh
		joint.add_child(part)

func _taper(parent: Node3D, at: Vector3, size: Vector3, flare: float, paint: StandardMaterial3D) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 8
	shape.rings = 0
	shape.height = 1.0
	shape.top_radius = 0.5*flare
	var part := _part(parent,at,shape,paint)
	part.scale = size
	return part

# A small amount of reflected colour keeps the petition and uniform
# distinct in deep shadow. Only the verdict lamps render unshaded.
func _tint(paint: StandardMaterial3D, tint: Color):
	paint.albedo_color = tint
	paint.emission_enabled = true
	paint.emission = tint
	paint.emission_energy_multiplier = 0.21

func _metal(tint: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	_tint(paint,tint)
	paint.metallic = 0.14
	paint.roughness = 0.56
	return paint

func _part(parent: Node3D, at: Vector3, shape: PrimitiveMesh, paint: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	shape.material = paint
	part.mesh = shape
	part.position = at
	parent.add_child(part)
	return part

func _bar(parent: Node3D, at: Vector3, dimensions: Vector3, paint: StandardMaterial3D) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	return _part(parent,at,box,paint)

func _bowl(parent: Node3D, y: float, height: float, top: float, bottom: float, paint: StandardMaterial3D):
	var dish := CylinderMesh.new()
	dish.radial_segments = 10
	dish.rings = 0
	dish.height = height
	dish.top_radius = top
	dish.bottom_radius = bottom
	_part(parent,Vector3(0,y,0),dish,paint)


# Verdict telegraph. Anticipation is a function of the forecast alone: it builds over the kernel's 60-tick
# warning lead (moderate.gd _warn) to the due tick, so any tick shows the same pose however it was reached.
# The Moderate is never interrupted, and its snapshot dates each verdict exactly: ready = tick + 105, and in
# phase three vulnerableFrom = tick + 1 (moderate.gd step). Creator Studio's timeline carries only the latter.
# A forecast that ends without a verdict (a phase change) relaxes from the pose it reached. Reduced motion
# holds one static anticipation pose while the forecast is live.
const LEAD := 60
const RECOVERY := 105 # moderate.gd step: ready = tick + 105
const RECOVER := 14
const RELAX := 8
var _due := -1 # due tick of the last live forecast
var _seen := -1 # the last tick it was live

static func _reach(due: int, tick: int) -> float:
	var q := clampf(1.0 - float(due - tick) / float(LEAD), 0.0, 1.0)
	return 1.0 - (1.0 - q) * (1.0 - q)

# The tick of the latest verdict, or -1.
static func _verdict(boss: Dictionary, tick: int) -> int:
	var at := -1
	if boss.has("ready"):
		at = int(boss.ready) - RECOVERY
	elif int(boss.get("phase", 1)) == 3:
		at = int(boss.get("vulnerableFrom", 0)) - 1
	return at if at >= 0 and tick >= at else -1

func _telegraph(boss: Dictionary, tick: int, reduced: bool) -> Vector2:
	var forecast: Dictionary = boss.get("forecast", {})
	if forecast and tick < int(forecast.get("dueTick", 0)):
		_due = int(forecast.dueTick)
		_seen = tick
		return Vector2(1.0, 0.0) if reduced else Vector2(_reach(_due, tick), 0.0)
	if reduced or forecast:
		return Vector2.ZERO
	var struck := _verdict(boss, tick)
	if struck >= 0 and tick - struck < RECOVER:
		return Vector2(0.0, 1.0 - smoothstep(0.0, float(RECOVER), float(tick - struck)))
	if struck < _seen and _seen >= 0 and tick >= _seen and tick - _seen < RELAX and tick < int(boss.get("transitionUntil", 0)):
		return Vector2(_reach(_due, _seen) * (1.0 - smoothstep(0.0, float(RELAX), float(tick - _seen))), 0.0)
	return Vector2.ZERO

func present(state: Dictionary, reduced: bool):
	var boss: Dictionary = state.moderate
	var changing: bool = state.tick < boss.transitionUntil
	var exposed: bool = state.tick >= boss.vulnerableFrom and state.tick < boss.vulnerableUntil
	if _trim:
		var forecast: Dictionary = boss.get("forecast", {})
		var lifting := 0.0
		if not changing and forecast and state.tick < forecast.dueTick:
			lifting = 1.0 if reduced else smoothstep(0.0, 60.0, state.tick - forecast.dueTick + 60)
		_trim.position.y = 0.12 * lifting
	var time: float = 0.0 if reduced else state.tick/60.0
	# Keep the crossbar broadside to the district camera when tracking the player.
	court.rotation = Vector3(-0.45,atan2(7,14)-rotation.y,0)
	# Verdict telegraph: the Court rises, fans its rays and lifts both pans, drawing back before a charge,
	# then drops and snaps shut on the due tick. The beam keeps its policy tilt throughout.
	var cue := _telegraph(boss, int(state.tick), reduced)
	var charge: bool = boss.get("forecast", {}).get("charge", false) or (cue.y > 0.0 and _charged)
	if boss.get("forecast", {}):
		_charged = boss.forecast.get("charge", false)
	court.position.y = 1.78 + 0.075*sin(time*2.2) + 0.28*cue.x - 0.22*cue.y
	court.position.z = (-0.4*cue.x + 0.55*cue.y) if charge else 0.0
	var bias: float = {"safety":-0.23,"liberties":0.23,"":0.0}[boss.policy]
	beam.rotation.z = 0.0 if changing else bias + 0.055*sin(time*2.8)
	# The first Safety warning is already live during the phase-one damage block.
	var pending: String = boss.get("nextPolicy", "") if state.tick < boss.get("changeTick", 0) else ""
	if pending:
		beam.rotation.z = -0.29 if pending == "safety" else 0.29
	signal_light.albedo_color = Color("ffb648") if changing else (Color("39c8d8") if exposed else Color("ef4b47"))
	for i in rays.size():
		rays[i].visible = i%3 < boss.phase
		rays[i].position.y = PIVOT.y - (0.16*cue.x if charge else 0.0)
		rays[i].rotation.z = _ray_angles[i] * (1.0 + 0.45*cue.x - 0.3*cue.y)
	# A fixed shutter silhouette also announces the move at reduced motion.
	# Close chevrons point down the charge, straight bars bracket the disk,
	# spread wings mark a volley. The changing and vulnerable spacing is
	# retained between attacks. The shutters never become targetable.
	var gap := 0.075 if changing else (0.54 if exposed else 0.28)
	var angle := 0.70 if exposed else 0.0
	var tell: Dictionary = boss.get("forecast",{})
	if tell and state.tick < tell.dueTick:
		var weight := 0.6+0.4*cue.x
		var disk: bool = tell.get("shape","disk") == "disk"
		gap = lerpf(gap,0.215 if charge else (0.445 if disk else 0.73),weight)
		angle = lerpf(angle,-0.72 if charge else (0.0 if disk else 1.46),weight)
	for i in pans.size():
		pans[i].rotation.z = -beam.rotation.z
		pans[i].position.y = PAN_HOOK + 0.2*cue.x - 0.25*cue.y
		var side := i*2-1
		shutters[i].position = PIVOT + Vector3(side*gap,0,0.44)
		shutters[i].rotation.z = side*angle
	var incoming := pans[1 if pending == "safety" else 0]
	for i in _notice.size():
		_notice[i].visible = pending != "" and boss.changeTick - state.tick > i*15
		if _notice[i].visible:
			_notice[i].position = beam.transform * incoming.position + Vector3(0.25*(i-1.5),0.49,0.30)
