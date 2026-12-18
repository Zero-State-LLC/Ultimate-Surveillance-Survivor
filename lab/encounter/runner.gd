extends Node3D
## #25 U-16. Original procedural Civic Seam courier (docs/art/CHARACTER_DESIGN_BIBLE.md). All lengths in street metres.
const INK := "141a22"
const SLATE := "55626e"
const COAT := "4a5143"
const OCHRE := "c9942f"
const HIDE := "6a4a33"
const CYAN := "39c8d8"
const ICE := CYAN
const STEP := 0.86
const BONE := 0.445
const SETTLE_LEN := 12

var _heading: Node3D
var _coat: Node3D
var _hood: Node3D
var _coat_tails: Array[Node3D] = []
var _hips: Array[Node3D]
var _knees: Array[Node3D]
var _boots: Array[Node3D]
var _arms: Array[Node3D]
var _elbows: Array[Node3D]
var _palette := {}
var _suit: Array[MeshInstance3D] = []
var _revealed := false
var _outline := StandardMaterial3D.new()
var _phase := 0.0
var _tick := -1
var _running := false
var _was_running := false
var _settle_ticks := 0
var _reduced := false
var _brace := 0.0
var _facing := Vector3.ZERO

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node

func _part(parent: Node3D, at: Vector3, size: Vector3, color: String, mesh: Mesh = null) -> MeshInstance3D:
	if mesh == null:
		var round_part := SphereMesh.new()
		round_part.radial_segments = 12
		round_part.rings = 6
		mesh = round_part
	if not _palette.has(color):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(color)
		paint.roughness = 0.68
		paint.metallic = 0.0
		if color == CYAN:
			paint.emission_enabled = true
			paint.emission = Color(color)
			paint.emission_energy_multiplier = 0.85
		elif color in [COAT, OCHRE]:
			# Subtle self-lift keeps the charcoal-olive courier legible against dark wet asphalt.
			paint.emission_enabled = true
			paint.emission = Color(color)
			paint.emission_energy_multiplier = 0.14
		_palette[color] = paint
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.position = at
	part.scale = size
	part.mesh = mesh
	part.material_override = _palette[color]
	if not mesh is TorusMesh:
		_suit.append(part)
	return part

func _taper(top: float) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.height = 1
	shape.radial_segments = 12
	shape.top_radius = top*0.5
	return shape

# The transparent suit overlay may draw only over visible enemy pixels.
# Opaque suit parts never set this stencil bit, even if they overlap each other.
const ENEMY_PIXEL := 1

func mark_occluder(model: Node3D):
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		var paint := mesh.get_active_material(0) as StandardMaterial3D
		if paint:
			paint.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			paint.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
			paint.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
			paint.stencil_reference = ENEMY_PIXEL

func _ready():
	_outline.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline.albedo_color = Color("39c8d8dc")
	_outline.no_depth_test = true
	_outline.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_outline.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	_outline.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
	_outline.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_EQUAL
	_outline.stencil_reference = ENEMY_PIXEL
	_heading = _joint(self,Vector3.ZERO)
	_coat = _joint(_heading,Vector3.ZERO)
	_hood = _joint(_coat,Vector3(0,0.63,-0.042))
	for side: int in [-1,1]:
		var hip := _joint(_heading,Vector3.ZERO)
		var knee := _joint(hip,Vector3.DOWN*BONE)
		var boot := _joint(_heading,Vector3.ZERO)
		_hips.append(hip)
		_knees.append(knee)
		_boots.append(boot)
		_part(hip,Vector3(0,-0.21,0),Vector3(0.21,0.44,0.22),INK,_taper(1.22))
		_part(knee,Vector3(0,0,-0.016),Vector3(0.217,0.23,0.239),SLATE if side > 0 else INK)
		_part(knee,Vector3(0,-0.21,0),Vector3(0.143,0.43,0.153),INK,_taper(1.36))
		_part(knee,Vector3(0,-0.32,0),Vector3(0.177,0.067,0.18),OCHRE,_taper(1.04))
		_part(boot,Vector3(0,0.102,-0.04),Vector3(0.199,0.174,0.357),INK)
		_part(boot,Vector3(0,0.018,-0.04),Vector3(0.18,0.036,0.32),SLATE,BoxMesh.new())
		var arm := _joint(_coat,Vector3(side*0.309,0.49,0))
		var elbow := _joint(arm,Vector3(0,-0.334,0))
		_arms.append(arm)
		_elbows.append(elbow)
		_part(arm,Vector3(0,-0.116,0),Vector3(0.232,0.48,0.251),COAT)
		_part(arm,Vector3(0,-0.193,0),Vector3(0.232,0.057,0.249),OCHRE,_taper(1.025))
		_part(elbow,Vector3(0,-0.092,0),Vector3(0.185,0.37,0.21),COAT)
		_part(elbow,Vector3(0,-0.298,0),Vector3(0.163,0.216,0.186),INK)

	_part(_coat,Vector3(0,0.304,0),Vector3(0.426,0.486,0.32),COAT,_taper(1.33))
	_part(_coat,Vector3(0,0.487,0),Vector3(0.665,0.27,0.432),COAT)
	_part(_coat,Vector3(0,0.03,0),Vector3(0.623,0.26,0.466),COAT,_taper(0.73))
	_part(_coat,Vector3(0,0.047,0),Vector3(0.564,0.055,0.427),OCHRE,_taper(0.95))
	# Hinged lower coat-tail panels driven deterministically by stride phase, dodge, and stop-settle.
	for side: int in [-1,1]:
		var tail := _joint(_coat,Vector3(side*0.21,-0.02,0.05))
		tail.name = "CoatTailL" if side < 0 else "CoatTailR"
		_part(tail,Vector3(0,-0.13,0.02),Vector3(0.24,0.28,0.22),COAT,BoxMesh.new())
		_part(tail,Vector3(0,-0.255,0.02),Vector3(0.245,0.038,0.226),OCHRE,BoxMesh.new())
		_coat_tails.append(tail)
	var back_tail := _joint(_coat,Vector3(0,-0.02,0.18))
	back_tail.name = "CoatTailBack"
	_part(back_tail,Vector3(0,-0.14,0.03),Vector3(0.42,0.30,0.08),COAT,BoxMesh.new())
	_part(back_tail,Vector3(0,-0.275,0.03),Vector3(0.425,0.04,0.086),OCHRE,BoxMesh.new())
	_coat_tails.append(back_tail)
	_part(_coat,Vector3(0,0.318,-0.192),Vector3(0.033,0.495,0.027),OCHRE,BoxMesh.new()).rotation.x = -0.11
	# Leather courier satchel with a subtle surveillance cyan signal chevron.
	_part(_coat,Vector3(0,0.297,0.224),Vector3(0.41,0.492,0.188),HIDE,BoxMesh.new())
	_part(_coat,Vector3(0,0.517,0.248),Vector3(0.427,0.12,0.205),OCHRE,BoxMesh.new())
	for side: int in [-1,1]:
		_part(_coat,Vector3(side*0.083,0.317,0.321),Vector3(0.205,0.081,0.018),CYAN,BoxMesh.new()).rotation.z = -side*0.46
		_part(_coat,Vector3(side*0.164,0.329,-0.155),Vector3(0.055,0.455,0.055),HIDE,BoxMesh.new()).rotation.x = -0.13
	_part(_hood,Vector3.ZERO,Vector3(0.54,0.212,0.492),OCHRE)
	_part(_hood,Vector3(0,0.18,-0.021),Vector3(0.46,0.475,0.482),COAT)
	_part(_hood,Vector3(0,0.159,-0.159),Vector3(0.398,0.33,0.267),INK)
	_part(_hood,Vector3(0,0.186,-0.265),Vector3(0.285,0.068,0.085),CYAN)
	_part(_hood,Vector3(0,0.289,-0.185),Vector3(0.421,0.071,0.286),OCHRE)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.72
	rim.outer_radius = 0.782
	rim.rings = 32
	rim.ring_segments = 6
	var halo := _part(self,Vector3.UP*0.026,Vector3.ONE,CYAN,rim)
	var halo_mat := (halo.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.material_override = halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# City also uses pose alone in its district tests.
func presentation(state: Dictionary, reduced: bool):
	var player: Dictionary = state.player
	_reduced = reduced
	var nearby := false
	for enemy in state.get("pulse",{}).get("enemies",[]):
		if enemy.hp<=0:
			continue
		var offset := Vector3(enemy.x-player.x,enemy.y-player.y,enemy.z-player.z)/256.0
		# Skip the extra pass outside close contact. Only visible enemy
		# fragments can reveal the courier inside this broad radius.
		if offset.length_squared()<25.0:
			nearby = true
			break
	if nearby!=_revealed:
		_revealed = nearby
		for part in _suit:
			part.material_overlay = _outline if nearby else null
	_facing = Vector3(player.get("facingX",0),0,player.get("facingZ",0))
	var left := int(player.get("dodgeTicks",0))
	# Sink quickly into the slide, then rise over the last six accepted ticks.
	_brace = smoothstep(0,4,19-left)*smoothstep(0,7,left)
	if _reduced:
		_brace = 0.27 if left>0 else 0.0

func pose(at: Vector3, normal: Vector3, tick: int):
	basis = Basis(Quaternion(Vector3.UP,normal))
	if tick != _tick or position != at:
		var dt_ticks := tick - _tick
		var travel := basis.inverse()*(at-position)
		var distance := Vector2(travel.x,travel.z).length()
		var next_running := _tick>=0 and dt_ticks>0 and distance>0.001 and distance<1.0
		if next_running:
			_phase = fposmod(_phase + distance/(2*STEP),1.0)
			_heading.rotation.y = atan2(-travel.x,-travel.z)
			_settle_ticks = 0
		else:
			if _was_running and dt_ticks > 0 and dt_ticks <= SETTLE_LEN and distance <= 0.001 and not _reduced and _brace <= 0.0:
				_settle_ticks = maxi(0, SETTLE_LEN - dt_ticks)
			elif _settle_ticks > 0 and dt_ticks > 0 and distance <= 0.001:
				_settle_ticks = maxi(0, _settle_ticks - dt_ticks)
			else:
				_settle_ticks = 0
			_phase = 0.0
			if tick <= _tick:
				_heading.rotation.y = 0.0
				_was_running = false
		_running = next_running
		if dt_ticks > 0:
			_was_running = next_running and not _reduced
		position = at
		_tick = tick
	if not _facing.is_zero_approx() and (not _running or _brace>0):
		var local := basis.inverse()*_facing
		_heading.rotation.y = atan2(-local.x,-local.z)
	_animate()

func _animate():
	var run := float(_running and not _reduced)*(1.0-_brace)
	var sweep := cos(TAU*_phase)*run
	var settle_env := 0.0
	var settle_rebound := 0.0
	if _settle_ticks > 0 and not _reduced and _brace <= 0.0 and not _running:
		var u := 1.0 - float(_settle_ticks) / float(SETTLE_LEN)
		var decay := (1.0 - u) * (1.0 - u)
		settle_env = sin(PI * u) * decay
		settle_rebound = sin(TAU * u) * decay
	var hip_y := 0.856 - 0.049*sweep*sweep - 0.233*_brace - 0.042*settle_env
	_coat.position.y = hip_y
	_coat.rotation = Vector3(
		-0.06 - 0.225*run - 0.71*_brace - 0.14*settle_rebound,
		-0.19*sweep + 0.28*_brace,
		0.057*sweep + 0.19*_brace
	)
	_hood.rotation.x = 0.174*run + 0.49*_brace + 0.08*settle_env
	# Negative X rotation streams hanging (-Y) coat panels backward toward +Z (courier faces -Z).
	for ti in _coat_tails.size():
		var tail := _coat_tails[ti]
		if ti < 2:
			var side := 2 * ti - 1
			tail.rotation = Vector3(
				-(0.16*run + 0.18*side*sweep + 0.26*_brace + 0.12*settle_env),
				0.0,
				side*(0.06 + 0.10*run + 0.14*_brace + 0.06*settle_env)
			)
		else:
			tail.rotation = Vector3(
				-(0.24*run + 0.08*absf(sweep) + 0.30*_brace + 0.14*settle_env),
				0.0,
				0.06*sweep
			)
	for i in 2:
		var side := 2*i-1
		var cycle := fposmod(_phase + 0.5*i,1.0)
		var swing := maxf(0.0,cycle*2.0-1.0)
		# Linear retreat during stance cancels the accepted forward displacement.
		var z := STEP*(cycle*2.0-0.5-2.0*smoothstep(0,1,swing))*run + side*0.416*_brace
		var lift := 0.267*sin(PI*swing)*run
		_boots[i].position = Vector3(side*0.135,lift,z)
		_hips[i].position = Vector3(side*0.135,hip_y,0)
		# Equal length thigh and shin. The knee bends towards local -Z.
		var drop := hip_y-lift-0.1
		var bend := acos(clampf(Vector2(z,drop).length()/(2*BONE),0,1))
		_hips[i].rotation.x = atan2(-z,drop)+bend
		_knees[i].rotation.x = -2.0*bend
		_arms[i].rotation = Vector3(-0.28+side*sweep*0.74+(0.56+side*0.91)*_brace-0.12*settle_rebound,0,side*(0.134+0.41*_brace+0.04*settle_env))
		_elbows[i].rotation.x = 0.46+run*0.86+side*sweep*0.194+0.49*_brace+0.10*settle_env
