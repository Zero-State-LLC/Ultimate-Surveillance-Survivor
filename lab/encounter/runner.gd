extends Node3D
## #25 U-16. Original procedural Civic Seam courier (docs/art/CHARACTER_DESIGN_BIBLE.md). All lengths in street metres.
## Lane B locomotion v2 (docs/art/COURIER_LOCOMOTION.md). Presentation only: it reads the accepted snapshot and
## the posed street position once per accepted tick and never writes either. Feet are planted in the parent's
## space, so turns, pivots, starts and stops never slide a supporting sole.
const INK := "141a22"
const SLATE := "55626e"
const COAT := "262e39"
const OCHRE := "bd722a"
const HIDE := "6a4a33"
const CYAN := "e8f7f5"
const ICE := CYAN
const STEP := 0.86
const BONE := 0.445
const SETTLE_LEN := 12
# Kernel SPEED is 1152 Q8 per second, 0.075 m per 60 Hz tick (game/movement.gd).
const FULL_SPEED := 0.075
const HIP := 0.135
const REST_HIP := 0.856
const ANKLE := 0.1
# Slow analog input shortens the stride. Full speed keeps the 2*STEP cycle the planted-interval test measures.
const SLOW_STRIDE := 1.12
# A planted sole farther than this from its hip forces the next step (pivots and tight turns).
const REACH := 0.5
const TURN_RATE := 0.3
const PIVOT_RATE := 0.62
const PIVOT_ANGLE := 2.2
const PIVOT_LEN := 10
const FINISH_TICKS := 5
const TIDY_TICKS := 7
const TIDY_REACH := 0.06
# Velocity follower for the acceleration lean. Its residue drops below 1 % of a full start within 12 ticks.
const LEAN_FOLLOW := 0.35
const LEAN_GAIN := 0.2
const HIT_LEN := 18
# Combat presentation (docs/art/COURIER_LOCOMOTION.md, "Combat"). Read-only: kernel events and snapshot fields.
const PLAYER_ID := "124"
# Right-hand socket in the forearm's space: the front of the glove. The wrist emitter hangs here.
const HAND_SOCKET := Vector3(0,-0.4,0)
# A cast lands on the launch tick, holds for CAST_HOLD ticks and releases by CAST_LEN. Kernel cadence is 18 ticks or more.
const CAST_LEN := 22
const CAST_HOLD := 8
# Upper-body twist toward the aim, relative to the legs' heading. Aims resolve toward the emitter (right) side all
# the way round to a seam at REAR_SEAM radians on the left rear, so a shot straight back while running away is taken
# over the right shoulder. Twist and arm fade out within SEAM_FADE of the seam, so nothing flips across the back.
const TWIST_LIMIT := 0.9
const REAR_SEAM := 2.4
const SEAM_FADE := 0.7
# Right upper-arm yaw range in chest space: back along the right side to across the chest.
const ARM_REACH := Vector2(-2.4, 1.0)
# Cast arm: raised forward and nearly straight, so the emitter points along the shot.
const CAST_ARM := 1.4
const CAST_ELBOW := 0.16
# Idle: a breath every 150 ticks and a weight shift every 450, phased from the accepted tick alone.
const IDLE_BREATH := 150
const IDLE_SWAY := 450
const GLOW := 0.85
# Recent kernel records kept for the pose. Older ones can no longer shape it.
const RECORDS := 6

const PlayerSkin := preload("res://sdk_player.gd")
var _custom: PlayerSkin
var _heading: Node3D
var _coat: Node3D
# Spine above the pelvis. The upper-body twist turns it while the belt and coat tails stay with the legs.
var _chest: Node3D
var _hood: Node3D
var _hand: Node3D
var _lens: MeshInstance3D
var _lens_paint: StandardMaterial3D
var _tabs: Array[MeshInstance3D] = []
var _lure: MeshInstance3D
var _offset := Vector3.ZERO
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
var _dodge_left := 0
var _facing := Vector3.ZERO
# Per-tick presentation state. Only pose() advances it, and only when the accepted tick or position changes.
var _yaw := 0.0
var _gait := false
var _stride := 2*STEP
var _velocity := Vector3.ZERO
var _follow := Vector3.ZERO
var _pivot_tick := -1000
var _gait_dir := Vector3.ZERO
var _ground: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _foot_yaw: Array[float] = [0.0, 0.0]
var _lift: Array[float] = [0.0, 0.0]
var _pitch: Array[float] = [0.0, 0.0]
# 0 planted, 1 stride swing driven by distance, 2 finishing or tidy step driven by ticks.
var _swing: Array[int] = [0, 0]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_yaw: Array[float] = [0.0, 0.0]
var _from_lift: Array[float] = [0.0, 0.0]
var _s0: Array[float] = [0.0, 0.0]
var _t0: Array[int] = [0, 0]
var _len: Array[int] = [1, 1]
# Snapshot-derived cues, refreshed by presentation(). Each active hit is {age, push} with push in the parent's space.
var _hit_list: Array[Dictionary] = []
var _terminal := ""
var _uplink := 0.0
# Kernel journal records from consume(): launches {tick, aim} and hits on the Courier {tick, source}.
# Poses read them as a pure function of the accepted tick, so frames viewed before never change a pose.
var _casts: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var _heard := -1

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node

func _part(parent: Node3D, at: Vector3, size: Vector3, color: String, mesh: Mesh = null) -> MeshInstance3D:
	if mesh == null:
		# Faceted low-poly rounds keep the whole Courier inside the 2,500 triangle character budget.
		# Large masses (hood, chest, upper arms) keep ten facets; small joints use eight.
		var round_part := SphereMesh.new()
		round_part.radial_segments = 10 if maxf(size.x, maxf(size.y, size.z)) >= 0.4 else 8
		round_part.rings = 3
		mesh = round_part
	if not _palette.has(color):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(color)
		paint.roughness = 0.82 if color in [COAT,INK] else 0.63
		if color in ["b39460","bd9956",SLATE]:
			paint.roughness = 0.46
			paint.metallic = 0.48
		elif color in [HIDE,"875e40"]:
			paint.roughness = 0.55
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
	shape.radial_segments = 8
	shape.rings = 0 # Straight sides need no height rings.
	shape.top_radius = top*0.5
	return shape

func _facets(count: int) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.height = 1
	shape.radial_segments = count
	shape.rings = 0
	shape.top_radius = 0.5
	shape.bottom_radius = 0.5
	return shape

# The transparent suit overlay may draw only over visible enemy pixels.
# Opaque suit parts never set this stencil bit, even if they overlap each other.
const ENEMY_PIXEL := 1

# Pay the first material bind during setup and leave the current reveal
# unchanged. Only presentation() decides when a nearby threat needs it.
func prepare_outline() -> void:
	for part in _suit:
		var material: Material = part.material_overlay
		part.material_overlay = _outline
		part.material_overlay = material

func mark_occluder(model: Node3D):
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		var paint := mesh.get_active_material(0) as StandardMaterial3D
		if paint:
			paint.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			paint.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
			paint.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
			paint.stencil_reference = ENEMY_PIXEL

# Broad seams and pooled folds read in a 45-degree street view. Each ring
# gives half-width, height, half-depth and trailing offset. Tuck alternating
# gores inwards, and turn the fabric at the wrist or the wind-blown hem.
func _cloth(parent: Node3D, profile: Array, dyes: Array, opening := 0.08):
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prior := PackedVector3Array()
	for k in profile.size():
		var shape: Vector4 = profile[k]
		var ring := PackedVector3Array()
		for i in 8:
			var angle := i*TAU/8.0
			var tuck := 1.0-opening if i%2==1 else 1.0
			var sag := 0.0 if k==0 else shape.z*0.14*cos(angle*2.0+0.7*k)
			ring.append(Vector3(shape.x*cos(angle)*tuck,shape.y+sag,shape.w+shape.z*sin(angle)*tuck))
		var pigment := Color(dyes[maxi(k-1,0)]).srgb_to_linear()
		if k>0:
			for i in 8:
				var j := (i+1)%8
				var normal := (ring[j]-prior[i]).cross(ring[i]-prior[j]).normalized()
				cloth.set_normal(normal)
				var face := pigment.darkened(0.21 if i in [1,4,6] else 0.0)
				for point in [prior[i],ring[j],prior[j],prior[i],ring[i],ring[j]]:
					cloth.set_color(face)
					cloth.add_vertex(point)
		if k==0 or k==profile.size()-1:
			cloth.set_normal(Vector3.UP if k==0 else Vector3.DOWN)
			cloth.set_color(pigment)
			for i in range(1,7):
				for corner in ([0,i,i+1] if k==0 else [0,i+1,i]):
					cloth.add_vertex(ring[corner])
		prior = ring
	_part(parent,Vector3.ZERO,Vector3.ONE,"ffffff",cloth.commit())

# Fold the amber hood back into the shadowed opening.
func _rain_hood():
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := Vector3(0,0.365,-0.052)
	# Half width, half height, forward reach and slope of the brim.
	var profile := [
		Vector4(0.002,0.002,-0.247,0.0),Vector4(0.19,0.192,-0.186,0.014),
		Vector4(0.251,0.235,-0.046,0.051),Vector4(0.265,0.223,0.072,0.087),
		Vector4(0.221,0.201,0.228,0.125),Vector4(0.199,0.189,0.232,0.128),
		Vector4(0.179,0.169,0.137,0.022),Vector4(0.002,0.002,0.126,0.0)]
	var colors := ["643417","904311","bc671d","854012","ecb460","401e17","070e17"]
	var rings := []
	for section: Vector4 in profile:
		var loop := PackedVector3Array()
		for i in 12:
			var angle := TAU*i/12
			var side := cos(angle)
			var rise := sin(angle)
			# Deep side pleats and a sloping brim allow a small glint to sit in shadow.
			var x := side*section.x*(1.0-0.37*rise)*(0.87 if rings.size() in [2,3] and i in [7,11] else 1.0)
			var y := 0.185+section.y*rise
			var z := -(section.z+rise*section.w)
			loop.append(Vector3(x,y,z)-origin)
		rings.append(loop)
	for k in colors.size():
		for i in 12:
			var next := (i+1)%12
			var a: Vector3 = rings[k][i]
			var b: Vector3 = rings[k][next]
			var c: Vector3 = rings[k+1][next]
			var d: Vector3 = rings[k+1][i]
			var normal := (d-b).cross(c-a).normalized()
			var color := Color(colors[k]).srgb_to_linear()
			cloth.set_normal(normal)
			cloth.set_color(color.darkened(0.15) if i in [0,5,7,10] else color)
			for point in [a,b,c,a,c,d]:
				cloth.add_vertex(point)
	# Waxed reinforcement tape follows the actual two crown facets.
	# The point of the chevron faces the bill even in a stationary top view.
	for side in [-1,1]:
		var edge: int = 3+side
		var tip: Vector3 = rings[3][3]
		var wing: Vector3 = rings[2][edge]
		var normal := (wing-tip).cross(rings[2][3]-tip).normalized()
		if normal.y<0:
			normal = -normal
		var lift := normal*0.014
		var a := tip+lift
		var b := wing+lift
		var c := b+Vector3.BACK*0.066
		var d := a+Vector3.BACK*0.066
		cloth.set_normal(normal)
		cloth.set_color(Color("ffdc92").srgb_to_linear())
		for point in ([a,b,c,a,c,d] if side<0 else [a,d,c,a,c,b]):
			cloth.add_vertex(point)
	var hood := _part(_hood,origin,Vector3.ONE,"ffffff",cloth.commit())
	var finish := hood.material_override as StandardMaterial3D
	finish.vertex_color_use_as_albedo = true
	finish.roughness = 0.54
	# Narrow point of light recessed inside the black face opening.
	_part(_hood,Vector3(0.052,0.156,-0.159),Vector3(0.065,0.024,0.035),CYAN,BoxMesh.new()).rotation.z = 0.38
	_part(_hood,Vector3(0,-0.023,-0.016),Vector3(0.452,0.082,0.338),"704429",_taper(1.08))

func _parcels():
	# Strapped canvas pack, flap with a stiff rolled edge, and separate paper cylinder.
	var canvas := "635140"
	var brass := "b39460"
	_part(_chest,Vector3(0,0.144,0.277),Vector3(0.458,0.458,0.306),canvas,_facets(8))
	_part(_chest,Vector3(0,0.319,0.248),Vector3(0.497,0.168,0.36),HIDE,_facets(8))
	_part(_chest,Vector3(0,0.229,0.416),Vector3(0.382,0.165,0.046),canvas,BoxMesh.new())
	_part(_chest,Vector3(0,0.053,0.404),Vector3(0.454,0.207,0.096),INK,BoxMesh.new()).rotation.x = -0.22
	for side: int in [-1,1]:
		_part(_chest,Vector3(side*0.09,0.061,0.473),Vector3(0.224,0.074,0.027),CYAN,BoxMesh.new()).rotation = Vector3(-0.22,0,-side*0.5)
		_part(_chest,Vector3(side*0.139,0.269,0.445),Vector3(0.059,0.204,0.027),INK,BoxMesh.new())
		_part(_chest,Vector3(side*0.139,0.203,0.465),Vector3(0.067,0.053,0.023),brass,BoxMesh.new())
		_part(_chest,Vector3(side*0.164,0.129,-0.155),Vector3(0.055,0.455,0.055),HIDE,BoxMesh.new()).rotation.x = -0.13
	var roll := _joint(_chest,Vector3(-0.257,0.207,0.32))
	roll.rotation.z = 0.087
	_part(roll,Vector3.ZERO,Vector3(0.139,0.659,0.139),"d0bea1",_facets(7))
	_part(roll,Vector3(0,0.331,0),Vector3(0.076,0.006,0.076),HIDE,_facets(7))
	for band in [-0.135,0.135]:
		_part(roll,Vector3(0,band,0),Vector3(0.146,0.054,0.146),HIDE,_facets(6))
	# An asymmetric hip pouch sits at the low end of the diagonal strap.
	var strap := _part(_chest,Vector3(0.012,0.127,-0.2),Vector3(0.057,0.69,0.026),HIDE,BoxMesh.new())
	strap.rotation = Vector3(-0.1,0,-0.74)
	var pouch := _joint(_coat,Vector3(-0.283,0.036,-0.222))
	pouch.rotation = Vector3(-0.1,0.51,-0.11)
	_part(pouch,Vector3.ZERO,Vector3(0.266,0.234,0.142),HIDE,_facets(6))
	_part(pouch,Vector3(0,0.06,-0.034),Vector3(0.254,0.104,0.102),"875e40",BoxMesh.new())
	_part(pouch,Vector3(0,0.016,-0.083),Vector3(0.041,0.067,0.019),brass,BoxMesh.new())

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
	_chest = _joint(_coat,Vector3(0,0.2,0))
	_chest.name = "Chest"
	_hood = _joint(_chest,Vector3(0,0.43,-0.042))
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
		# Pale toe caps and heel tabs make the planted stride readable at play distance and in grayscale.
		_part(boot,Vector3(0,0.091,-0.167),Vector3(0.202,0.098,0.156),"7e8584",_facets(8))
		_part(boot,Vector3(0,0.081,0.128),Vector3(0.174,0.087,0.045),"dfb671",BoxMesh.new())
		var arm := _joint(_chest,Vector3(side*0.359,0.29,0))
		var elbow := _joint(arm,Vector3(0,-0.334,0))
		_arms.append(arm)
		_elbows.append(elbow)
		_part(_chest,Vector3(side*0.263,0.338,0.003),Vector3(0.157,0.089,0.254),"ab5c23",BoxMesh.new()).rotation.z = -side*0.19
		_cloth(arm,[Vector4(0.106,0.123,0.129,0),Vector4(0.151,0.059,0.167,0.004),
			Vector4(0.162,-0.013,0.173,0.008),Vector4(0.152,-0.036,0.161,0.008),
			Vector4(0.12,-0.061,0.126,0.006),Vector4(0.132,-0.155,0.144,0.0),
			Vector4(0.115,-0.195,0.123,0.008),Vector4(0.127,-0.218,0.143,0.013),
			Vector4(0.086,-0.345,0.114,0.026)],
			["da8b31","bc6d25","774223","28313a","384555","1d2630","4b5763","27323e"])
		_part(elbow,Vector3(0,-0.092,0),Vector3(0.185,0.37,0.21),COAT)
		_part(elbow,Vector3(0,-0.298,0),Vector3(0.163,0.216,0.186),INK)
		# Glove cuff.
		_part(elbow,Vector3(0,-0.259,0),Vector3(0.242,0.086,0.249),OCHRE,_taper(1.06))

		if side > 0:
			_part(elbow,Vector3(0,-0.166,-0.015),Vector3(0.264,0.187,0.287),HIDE,_facets(8))
			_part(elbow,Vector3(0,-0.164,-0.132),Vector3(0.219,0.258,0.077),"bd9956",BoxMesh.new())
			_part(elbow,Vector3(0,-0.16,-0.169),Vector3(0.146,0.211,0.029),INK,BoxMesh.new())
			_part(elbow,Vector3(0,-0.13,-0.19),Vector3(0.105,0.094,0.021),SLATE,BoxMesh.new())
			_part(elbow,Vector3(0,-0.212,-0.192),Vector3(0.094,0.046,0.019),CYAN,BoxMesh.new())
			_part(elbow,Vector3(0.15,-0.153,-0.108),Vector3(0.115,0.206,0.115),"dfb671",_facets(6))
			# Wrist emitter on the hand socket: a brass collar round the knuckles and a cyan lens past the glove,
			# both pointing down the forearm. Six facets each keep the Courier inside its triangle budget.
			_hand = _joint(elbow,HAND_SOCKET)
			_hand.name = "HandSocket"
			_part(_hand,Vector3(0,0.012,0),Vector3(0.163,0.062,0.163),OCHRE,_facets(6)).name = "EmitterCollar"
			_lens = _part(_hand,Vector3(0,-0.02,0),Vector3(0.13,0.027,0.13),CYAN,_facets(6))
			_lens.name = "EmitterLens"
			# Its own copy of the shaded cyan paint, so the cast flash never brightens the visor or chevrons.
			_lens_paint = (_palette[CYAN] as StandardMaterial3D).duplicate() as StandardMaterial3D
			_lens.material_override = _lens_paint

	_part(_chest,Vector3(0,0.104,0),Vector3(0.426,0.486,0.32),COAT,_taper(1.33))
	_part(_chest,Vector3(0,0.287,0),Vector3(0.729,0.282,0.456),COAT)
	_part(_coat,Vector3(0,0.03,0),Vector3(0.623,0.26,0.466),COAT,_taper(0.73))
	_part(_coat,Vector3(0,0.047,0),Vector3(0.564,0.055,0.427),HIDE,_taper(0.95))
	# Utility belt with a slate buckle and a raised collar ring under the hood.
	_part(_coat,Vector3(0,0.135,0),Vector3(0.47,0.05,0.35),INK,_taper(1.0))
	_part(_coat,Vector3(0,0.135,-0.178),Vector3(0.09,0.064,0.024),SLATE,BoxMesh.new())
	_part(_chest,Vector3(0,0.4,-0.02),Vector3(0.43,0.09,0.36),SLATE,_taper(0.82))
	# Hinged lower coat-tail panels driven deterministically by stride phase, dodge, and stop-settle.
	for side: int in [-1,1]:
		var tail := _joint(_coat,Vector3(side*0.21,-0.02,0.05))
		tail.name = "CoatTailL" if side < 0 else "CoatTailR"
		_cloth(tail,[Vector4(0.076,0.093,0.092,0.037),Vector4(0.121,-0.043,0.112,0.043),
			Vector4(0.146,-0.125,0.148,0.051),Vector4(0.226,-0.269,0.189,0.075),
			Vector4(0.252,-0.34,0.218,0.088)],["262e39","384452","364558","101620"],0.15)
		_coat_tails.append(tail)
	var back_tail := _joint(_coat,Vector3(0,-0.02,0.18))
	back_tail.name = "CoatTailBack"
	for side: int in [-1,1]:
		var fold := _joint(back_tail,Vector3(side*0.121,0.02,0.031))
		fold.rotation.z = side*0.21
		_cloth(fold,[Vector4(0.141,0.05,0.057,-0.053),Vector4(0.111,-0.052,0.052,0),
			Vector4(0.138,-0.272,0.08,0.097),Vector4(0.142,-0.355,0.095,0.11)],
			["26303b","364558","101620"],0.18)
	_coat_tails.append(back_tail)
	_part(_chest,Vector3(0,0.118,-0.202),Vector3(0.033,0.495,0.027),OCHRE,BoxMesh.new()).rotation.x = -0.11
	_parcels()
	_rain_hood()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.707
	rim.outer_radius = 0.785
	rim.rings = 28
	rim.ring_segments = 4
	var halo := _part(self,Vector3.UP*0.026,Vector3.ONE,CYAN,rim)
	var halo_mat := (halo.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.albedo_color = Color("fff0cf")
	halo_mat.emission_enabled = false
	halo.material_override = halo_mat
	for i in 4:
		var tab := _part(self,Vector3.FORWARD.rotated(Vector3.UP,i*PI/2)*0.81+Vector3.UP*0.03,Vector3(0.108,0.02,0.21),INK,BoxMesh.new())
		tab.rotation.y = i*PI/2
		tab.material_override = halo_mat
		tab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tabs.append(tab)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heel_mark(halo,halo_mat)

# Point back to the grounded actor from inside the outer tabs. A dark backing
# works on reflective streets. Both strokes stay still as the wearer turns.
func _heel_mark(halo: MeshInstance3D, finish: StandardMaterial3D):
	var strokes := SurfaceTool.new()
	strokes.begin(Mesh.PRIMITIVE_TRIANGLES)
	strokes.set_normal(Vector3.UP)
	for border in [true,false]:
		var y := 0.033 if border else 0.038
		var half := Vector3.BACK*(0.109 if border else 0.058)
		strokes.set_color(Color(INK).srgb_to_linear() if border else Color("fff0cf").srgb_to_linear())
		for side in [-1,1]:
			var a := Vector3(side*(0.39 if border else 0.328),y,0.423)
			var b := Vector3(side*(0.005 if border else 0.044),y,0.256)
			var quad := [a-half,b-half,b+half,a+half]
			for i in ([0,1,2,0,2,3] if side<0 else [0,2,1,0,3,2]):
				strokes.add_vertex(quad[i])
	var ink := finish.duplicate() as StandardMaterial3D
	ink.albedo_color = Color.WHITE
	ink.vertex_color_use_as_albedo = true
	# Parent under the halo so a saved ghost hides both in one step.
	var mark := _part(halo,-halo.position,Vector3.ONE,INK,strokes.commit())
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.material_override = ink

# Long Fade leaves a small folded paper kite beneath the HUD diamond.
# The snapshot gives plane and XZ, so resolve Y on that same plane in pose().
func _decoy(state: Dictionary, player: Dictionary):
	var d: Dictionary = state.get("contact",{}).get("ghost",{}).get("decoy",{})
	var live: bool = not d.is_empty() and d.surface==player.surface and state.tick>=d.startedTick and state.tick<d.expiresTick
	if live:
		_offset = Vector3(d.x-player.x,0,d.z-player.z)/256.0
		if not _lure:
			var kite := CylinderMesh.new()
			kite.radial_segments = 4
			kite.rings = 0
			kite.height = 0.04
			kite.top_radius = 0
			kite.bottom_radius = 0.365
			_lure = MeshInstance3D.new()
			_lure.mesh = kite
			_lure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_lure.material_override = _palette[ICE]
			add_child(_lure)
	if _lure:
		_lure.visible = live

func bind_skin(decl: Dictionary):
	if _custom:
		_custom.free()
		_custom = null
	for part in _suit:
		part.visible = decl.is_empty()
	if not decl.is_empty():
		_custom = PlayerSkin.new(decl)
		_heading.add_child(_custom)
		_custom.body.material_overlay = _outline if _revealed else null
	_tick = -1
	_casts.clear()
	_hits.clear()
	_heard = -1
	if _lure:
		_lure.hide()

# Drops records after the given tick, because the journal they came from was abandoned (a seek, a rewind or a retry).
func _forget(last: int):
	_casts = _casts.filter(func(record: Dictionary): return record.tick <= last)
	_hits = _hits.filter(func(record: Dictionary): return record.tick <= last)
	_heard = mini(_heard, last)

# Reads the accepted journal and never writes it. Only the Courier's own launches and hits on the Courier count.
func consume(events: Array):
	if _custom:
		_custom.consume(events)
	for event: Dictionary in events:
		# Any event earlier than the last one heard means the journal started again on this Courier (a replay seek
		# re-simulates from the start, or a retry reuses the node), so later records are forgotten.
		if event.has("tick"):
			var at := int(event.tick)
			if at < _heard:
				_forget(at-1)
			_heard = at
		var kind := str(event.get("eventType",""))
		var cast := kind == "launch" and str(event.get("primaryId","")) == PLAYER_ID
		var hurt := kind == "damage" and str(event.get("secondaryId","")) == PLAYER_ID
		if not cast and not hurt:
			continue
		var tick := int(event.get("tick",0))
		var payload: Dictionary = event.get("payload",{})
		if cast:
			if _casts.any(func(record: Dictionary): return record.tick == tick):
				continue
			# The shot's velocity is the aim, in the parent's space (Q8 per second).
			var aim := Vector3(float(payload.get("vx",0)),0,float(payload.get("vz",0)))
			_casts.append({"tick":tick, "aim":aim.normalized() if aim.length_squared() > 0.0 else Vector3.ZERO})
			if _casts.size() > RECORDS:
				_casts.pop_front()
		elif int(payload.get("amount",1)) > 0 and not _hits.any(func(record: Dictionary): return record.tick == tick):
			_hits.append({"tick":tick, "source":str(event.get("primaryId",""))})
			if _hits.size() > RECORDS:
				_hits.pop_front()

# City also uses pose alone in its district tests.
func presentation(state: Dictionary, reduced: bool):
	var player: Dictionary = state.player
	_reduced = reduced
	var nearby := false
	var pulse: Dictionary = state.get("pulse",{})
	for enemy in pulse.get("enemies",[]):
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
		if _custom:
			_custom.body.material_overlay = _outline if nearby else null
		for part in _suit:
			part.material_overlay = _outline if nearby else null
	_facing = Vector3(player.get("facingX",0),0,player.get("facingZ",0))
	var left := int(player.get("dodgeTicks",0))
	_dodge_left = left
	if state.has("tick"):
		_decoy(state,player)
		# The four fixed tabs open for motion alone. Protection and concealment
		# are the separate solid and broken HUD circles at their actual deadlines.
		for tab in _tabs:
			tab.scale = Vector3(0.156,0.02,0.374) if left>0 else Vector3(0.107,0.02,0.19)
	_terminal = str(state.get("terminal",""))
	if _custom:
		_custom.dodge_ticks = left
		_custom.terminal = _terminal
	# Sink quickly into the slide, then rise over the last six accepted ticks.
	_brace = smoothstep(0,4,19-left)*smoothstep(0,7,left)
	if _reduced:
		_brace = 0.27 if left>0 else 0.0
	_cues(state, player, pulse)

# Hit react, extraction hold and terminal poses come only from accepted snapshot fields and consumed hits.
# Every hit younger than HIT_LEN ticks contributes, so a second hit blends into the first instead of restarting it.
func _cues(state: Dictionary, player: Dictionary, pulse: Dictionary):
	_hit_list.clear()
	if state.has("tick"):
		var now := int(state.tick)
		var records: Array[Dictionary] = _hits.duplicate()
		var hurt: Dictionary = pulse.get("lastDamage",{})
		if hurt.has("tick") and int(hurt.get("amount",1)) > 0:
			records.append({"tick":int(hurt.tick), "source":str(hurt.get("sourceId",""))})
		var seen := {}
		var wanted := {}
		for record in records:
			var age := now - int(record.tick)
			if age < 0 or age >= HIT_LEN or seen.has(record.tick):
				continue
			seen[record.tick] = true
			_hit_list.append({"age":age, "source":record.source, "push":Vector3.ZERO})
			wanted[record.source] = Vector3.ZERO
		# One pass over the enemies finds every source still standing. A missing source pushes straight back.
		var found := 0
		if not wanted.is_empty():
			for enemy in pulse.get("enemies",[]):
				var id := str(enemy.get("id",""))
				if wanted.has(id):
					wanted[id] = Vector3(player.get("x",0)-enemy.x,0,player.get("z",0)-enemy.z)
					found += 1
					if found == wanted.size():
						break
		for hit in _hit_list:
			var away: Vector3 = wanted[hit.source]
			hit.push = away.normalized() if away.length_squared() > 0.0 else Vector3.ZERO
	_uplink = 0.0
	var exit: Dictionary = state.get("extraction",{})
	var active := str(exit.get("active",""))
	if active != "" and _terminal == "":
		for route in exit.get("routes",[]):
			if str(route.get("kind","")) == active:
				var hold := float(exit.get("hold",0))
				_uplink = smoothstep(0.0,8.0,hold)*clampf(0.6+0.4*hold/maxf(1.0,float(route.get("required",1))),0.0,1.0)
				break

func _yaw_of(local: Vector3) -> float:
	return atan2(-local.x,-local.z)

# Heading-local neutral stance of foot i, in the parent's space.
func _neutral(i: int) -> Vector3:
	return position + basis*(Basis(Vector3.UP,_yaw)*Vector3((2*i-1)*HIP,0,0))

func _plant_all(offset_z: float):
	for i in 2:
		_ground[i] = position + basis*(Basis(Vector3.UP,_yaw)*Vector3((2*i-1)*HIP,0,(2*i-1)*offset_z))
		_foot_yaw[i] = _yaw
		_lift[i] = 0.0
		_pitch[i] = 0.0
		_swing[i] = 0

# Use the same projected foot for the on-street marker and the 3D lure.
func lure_ground() -> Vector3:
	if _lure and _lure.visible:
		return _lure.global_position-global_basis.y*0.043
	return Vector3.INF

func pose(at: Vector3, normal: Vector3, tick: int):
	basis = Basis(Quaternion(Vector3.UP,normal))
	if _lure and _lure.visible:
		_offset.y = -(_offset.x*normal.x+_offset.z*normal.z)/maxf(normal.y,0.001)
		_lure.position = basis.inverse()*_offset+Vector3.UP*0.043
	if _tick >= 0 and tick < _tick:
		# A rewind: records after this tick belong to a journal that no longer leads here.
		_forget(tick)
	var elapsed := tick - _tick if _tick >= 0 else 0
	var moved := 0.0
	if tick != _tick or position != at:
		var dt_ticks := tick - _tick
		var travel := basis.inverse()*(at-position)
		var distance := Vector2(travel.x,travel.z).length()
		var next_running := _tick>=0 and dt_ticks>0 and distance>0.001 and distance<1.0
		var reset := _tick<0 or dt_ticks<=0 or distance>=1.0
		var previous := position
		if next_running:
			moved = distance
			_settle_ticks = 0
		else:
			if _was_running and dt_ticks > 0 and dt_ticks <= SETTLE_LEN and distance <= 0.001 and not _reduced and _brace <= 0.0:
				_settle_ticks = maxi(0, SETTLE_LEN - dt_ticks)
			elif _settle_ticks > 0 and dt_ticks > 0 and distance <= 0.001:
				_settle_ticks = maxi(0, _settle_ticks - dt_ticks)
			else:
				_settle_ticks = 0
			if tick <= _tick:
				_was_running = false
		_running = next_running
		if dt_ticks > 0:
			_was_running = next_running and not _reduced
		position = at
		var steps := maxi(dt_ticks,1)
		var facing_yaw := _yaw
		var has_facing := not _facing.is_zero_approx()
		if has_facing:
			facing_yaw = _yaw_of(basis.inverse()*_facing)
		if reset:
			if has_facing:
				_yaw = facing_yaw
			elif dt_ticks<=0 or _tick<0:
				_yaw = 0.0
			_pivot_tick = -1000
		else:
			var target := facing_yaw
			if next_running and _brace<=0.0:
				target = _yaw_of(travel)
			var delta := wrapf(target-_yaw,-PI,PI)
			if next_running and _brace<=0.0 and absf(delta)>PIVOT_ANGLE and tick-_pivot_tick>PIVOT_LEN:
				_pivot_tick = tick
			var rate := TURN_RATE
			if _brace>0.0 or tick-_pivot_tick<=PIVOT_LEN:
				rate = PIVOT_RATE
			_yaw = wrapf(_yaw+clampf(delta,-rate*steps,rate*steps),-PI,PI)
		_tick = tick
		# Lean follows the difference between the accepted velocity and a lagging follower: forward on a start,
		# back on a stop and into the turn while cornering. Reduced motion, the dodge and discontinuities clear it.
		if reset or _reduced or _brace>0.0:
			_velocity = Vector3.ZERO
			_follow = Vector3.ZERO
		else:
			_velocity = (at-previous)/float(steps) if next_running else Vector3.ZERO
			_follow = _velocity+(_follow-_velocity)*pow(1.0-LEAN_FOLLOW,steps)
			if _velocity == Vector3.ZERO and _follow.length() < 0.0004:
				_follow = Vector3.ZERO
		_step_feet(reset, next_running, travel, distance/float(steps), tick, dt_ticks)
	_heading.rotation.y = _yaw
	if _custom:
		_custom.locomotion(tick, elapsed, moved, _reduced)
	else:
		_animate()

func _step_feet(reset: bool, running: bool, travel: Vector3, speed: float, tick: int, dt_ticks: int):
	if reset or _reduced:
		_gait = false
		_plant_all(0.0)
		return
	if _brace>0.0:
		# The dodge slide carries both soles with the body; they settle back to stance as the brace releases.
		_gait = false
		_plant_all(0.416*_brace)
		return
	if running:
		var dir := Vector3(travel.x,0,travel.z).normalized()
		var right := Vector3(-dir.z,0,dir.x)
		var travel_yaw := _yaw_of(dir)
		var pace := clampf(speed/FULL_SPEED,0.0,1.0)
		_stride = lerpf(SLOW_STRIDE,2*STEP,pace)
		var peak := lerpf(0.16,0.267,pace)
		if not _gait:
			# Start: the sole farther behind the travel direction takes a half step first while the other supports.
			var lead := 1
			var best := -INF
			for i in 2:
				var rel := basis.inverse()*(_ground[i]-position)
				var behind := -rel.dot(dir)+0.001*i
				if behind > best:
					best = behind
					lead = i
			_phase = fposmod(0.75-0.5*lead,1.0)
			for i in 2:
				if i == lead:
					_from[i] = _ground[i]
					_from_yaw[i] = _foot_yaw[i]
					_from_lift[i] = _lift[i]
					_s0[i] = 0.5
					_swing[i] = 1
				else:
					_lift[i] = 0.0
					_pitch[i] = 0.0
					_swing[i] = 0
			_gait = true
		elif _gait_dir.dot(dir) < 0.866:
			_retime(dir)
		_gait_dir = dir
		_phase = fposmod(_phase+speed*float(maxi(dt_ticks,1))/_stride,1.0)
		for i in 2:
			var cycle := fposmod(_phase+0.5*i,1.0)
			var side := float(2*i-1)
			if _swing[i]==1 and cycle<0.5:
				# Land on the stance spot when the swing arrives there. After a re-timed turn the swing may not
				# have reached it, so the sole lands where it is instead of jumping across.
				var land := position+basis*(dir*(_stride*0.25-cycle*_stride)+right*side*HIP)
				if _ground[i].distance_to(land) <= 0.06:
					_ground[i] = land
				if absf(wrapf(travel_yaw-_foot_yaw[i],-PI,PI)) < 0.35:
					_foot_yaw[i] = travel_yaw
				_lift[i] = 0.0
				_pitch[i] = 0.0
				_swing[i] = 0
			elif _swing[i]!=1 and cycle>=0.5:
				_from[i] = _ground[i]
				_from_yaw[i] = _foot_yaw[i]
				_from_lift[i] = _lift[i]
				_s0[i] = (cycle-0.5)*2.0
				_swing[i] = 1
			if _swing[i]==1:
				var s := (cycle-0.5)*2.0
				var r := clampf((s-_s0[i])/maxf(1.0-_s0[i],0.001),0.0,1.0)
				var target := position+basis*(dir*((1.0-cycle)*_stride+_stride*0.25)+right*side*HIP)
				var ease := smoothstep(0.0,1.0,r)
				_ground[i] = _from[i].lerp(target,ease)
				_lift[i] = _from_lift[i]*(1.0-r)*(1.0-r)+peak*sin(PI*r)
				_foot_yaw[i] = lerp_angle(_from_yaw[i],travel_yaw,ease)
				# Toe drops at push-off and rises before heel strike. Bounded by the lift so the sole stays above street.
				_pitch[i] = -0.4*sin(PI*r)*cos(PI*r)
		for i in 2:
			if _swing[0]==0 and _swing[1]==0:
				var rel := basis.inverse()*(_ground[i]-_neutral(i))
				if Vector2(rel.x,rel.z).length() > REACH:
					_phase = fposmod(0.5-0.5*i,1.0)
					_from[i] = _ground[i]
					_from_yaw[i] = _foot_yaw[i]
					_from_lift[i] = 0.0
					_s0[i] = 0.0
					_swing[i] = 1
					break
		return
	_gait_dir = Vector3.ZERO
	# Idle: finish any stride swing to stance, then square up one foot at a time. Tick-driven, so a repeated
	# capture of the same accepted tick is identical.
	_gait = false
	for i in 2:
		if _swing[i]==1:
			_from[i] = _ground[i]
			_from_yaw[i] = _foot_yaw[i]
			_from_lift[i] = _lift[i]
			_t0[i] = tick-maxi(dt_ticks,1)
			_len[i] = FINISH_TICKS
			_swing[i] = 2
	for i in 2:
		if _swing[i]==2:
			var r := clampf(float(tick-_t0[i])/float(_len[i]),0.0,1.0)
			var ease := smoothstep(0.0,1.0,r)
			_ground[i] = _from[i].lerp(_neutral(i),ease)
			_lift[i] = _from_lift[i]*(1.0-r)*(1.0-r)+0.085*sin(PI*r)
			_foot_yaw[i] = lerp_angle(_from_yaw[i],_yaw,ease)
			_pitch[i] = 0.0
			if r>=1.0:
				_ground[i] = _neutral(i)
				_foot_yaw[i] = _yaw
				_lift[i] = 0.0
				_swing[i] = 0
	if _swing[0]==0 and _swing[1]==0:
		var worst := -1
		var error := TIDY_REACH
		for i in 2:
			var rel := basis.inverse()*(_ground[i]-_neutral(i))
			var e := Vector2(rel.x,rel.z).length()+0.12*absf(wrapf(_foot_yaw[i]-_yaw,-PI,PI))
			if e > error:
				error = e
				worst = i
		if worst >= 0:
			_from[worst] = _ground[worst]
			_from_yaw[worst] = _foot_yaw[worst]
			_from_lift[worst] = 0.0
			_t0[worst] = tick
			_len[worst] = TIDY_TICKS
			_swing[worst] = 2

# A sharp turn or a reversal re-times the gait around the planted sole so it supports the new direction:
# a sole left behind steps next, and the swinging sole continues from where it is toward its new target.
func _retime(dir: Vector3):
	var planted := -1
	for i in 2:
		if _swing[i] != 1:
			planted = i
	if planted < 0:
		return
	var along := (basis.inverse()*(_ground[planted]-position)).dot(dir)
	var cycle := clampf((_stride*0.25-along)/_stride,0.0,0.499)
	_phase = fposmod(cycle-0.5*planted,1.0)
	var other := 1-planted
	if _swing[other] == 1:
		_from[other] = _ground[other]
		_from_yaw[other] = _foot_yaw[other]
		_from_lift[other] = _lift[other]
		_s0[other] = (fposmod(_phase+0.5*other,1.0)-0.5)*2.0

# Exact two-bone leg for any reachable ankle: the thigh leans from the hip-ankle line toward the knee pole
# (the sole's toe direction) by the half knee angle, and the knee folds the shin back onto the ankle.
func _leg(i: int, hip_at: Vector3, ankle: Vector3):
	var d := ankle-hip_at
	var length := clampf(d.length(),0.05,2.0*BONE*0.9995)
	var n := d.normalized() if d.length()>0.0001 else Vector3.DOWN
	var half := acos(length/(2.0*BONE))
	var pole := Vector3.FORWARD.rotated(Vector3.UP,_foot_yaw[i]-_yaw)
	var toward := pole-n*n.dot(pole)
	if toward.length_squared() < 1e-8:
		toward = Vector3.FORWARD-n*n.dot(Vector3.FORWARD)
	toward = toward.normalized()
	var thigh := n*cos(half)+toward*sin(half)
	var fold := n-thigh*n.dot(thigh)
	fold = fold.normalized() if fold.length_squared() > 1e-10 else -toward
	var down := -thigh
	_hips[i].position = hip_at
	_hips[i].basis = Basis(down.cross(fold),down,fold)
	_knees[i].rotation = Vector3(-2.0*half,0,0)

func _animate():
	var reduced := _reduced
	var speed_blend := clampf(_follow.length()/FULL_SPEED,0.0,1.0)
	var run := 0.0 if reduced else speed_blend*(1.0-_brace)
	var sweep := cos(TAU*_phase)*run
	var settle_env := 0.0
	var settle_rebound := 0.0
	if _settle_ticks > 0 and not reduced and _brace <= 0.0 and not _running:
		var u := 1.0 - float(_settle_ticks) / float(SETTLE_LEN)
		var decay := (1.0 - u) * (1.0 - u)
		settle_env = sin(PI * u) * decay
		settle_rebound = sin(TAU * u) * decay
	var to_heading := Basis(Vector3.UP,_yaw).inverse()*basis.inverse()
	# Lean: heading-local acceleration, forward is -Z.
	var lean := Vector3.ZERO
	if not reduced:
		lean = (to_heading*((_velocity-_follow)/FULL_SPEED)).limit_length(1.2)
	var pivot := 0.0
	if not reduced and _tick>=_pivot_tick and _tick-_pivot_tick<=PIVOT_LEN:
		pivot = sin(PI*float(_tick-_pivot_tick)/float(PIVOT_LEN))
	# Dodge: a three-tick coil pulls the arms back into the slide, then the trailing leg steps through on release.
	var into := 18-_dodge_left
	var coil := 0.0
	var release := 0.0
	if _dodge_left>0 and not reduced:
		if into>=0 and into<3:
			coil = sin(PI*float(into+1)/4.0)
		if _dodge_left<=6:
			release = sin(PI*float(7-_dodge_left)/7.0)
	# Flinch: every live hit adds its own envelope along its own push. One hit is exactly the single flinch;
	# a second hit adds to the first instead of restarting it, and stacked hits saturate softly above one.
	var flinch := Vector3.ZERO
	if not reduced:
		for record in _hit_list:
			var age: int = record.age
			var weight := smoothstep(0.0,2.0,float(age+1))*(1.0-smoothstep(3.0,float(HIT_LEN),float(age)))
			var away := Vector3(0,0,1)
			var source: Vector3 = record.push
			if source.length_squared()>0.0:
				away = to_heading*source
				away.y = 0.0
				away = away.normalized() if away.length_squared()>0.0 else Vector3(0,0,1)
			flinch += weight*away
	var hit := flinch.length()
	var push := flinch/hit if hit > 0.0 else Vector3(0,0,1)
	if hit > 1.0:
		hit = 1.0 + 0.25*(1.0-exp(-(hit-1.0)/0.25))
	var slump := 1.0 if _terminal=="death" else 0.0
	var win := 1.0 if _terminal=="extracted" else 0.0
	var uplink := _uplink*(1.0-slump)
	# Cast: the union of the live cast envelopes (three quarters up on the launch tick, full two ticks later), the newest
	# launch's aim, and a flash that peaks on the launch tick.
	var cast := 0.0
	var flash := 0.0
	var aim := Vector3.ZERO
	var newest := -1
	for record in _casts:
		var age := _tick - int(record.tick)
		if age < 0 or age >= CAST_LEN:
			continue
		var weight := (1.0-0.25*pow(0.2,float(age)))*(1.0-smoothstep(float(CAST_HOLD),float(CAST_LEN),float(age)))
		cast = 1.0-(1.0-cast)*(1.0-weight)
		flash = maxf(flash,pow(0.6,float(age)))
		if int(record.tick) > newest:
			newest = int(record.tick)
			aim = record.aim
	cast *= (1.0-slump)*(1.0-win)
	flash *= (1.0-slump)*(1.0-win)
	# Aim relative to the legs' heading, resolved toward the emitter side up to the left-rear seam. The torso takes up
	# to TWIST_LIMIT, the casting arm the rest within its reach; both fade out at the seam, so neither flips.
	var delta := 0.0
	var aim_reach := 0.0
	if cast > 0.0 and aim != Vector3.ZERO:
		var local := to_heading*aim
		local.y = 0.0
		if local.length_squared() > 1e-8:
			delta = wrapf(_yaw_of(local),REAR_SEAM-TAU,REAR_SEAM)
			aim_reach = smoothstep(0.0,SEAM_FADE,minf(REAR_SEAM-delta,delta-(REAR_SEAM-TAU)))
	var torso := 0.0 if reduced else clampf(delta,-TWIST_LIMIT,TWIST_LIMIT)*aim_reach
	var arm_yaw := clampf(delta-torso,ARM_REACH.x,ARM_REACH.y)
	var twist := torso*cast
	var look := 0.0 if reduced else clampf(delta-torso,-0.5,0.5)*aim_reach*cast
	var taken := 1.0-0.6*minf(hit,1.0)
	# Reduced motion keeps a quarter of the arm raise, no twist, no recoil and no off-hand guard.
	var aim_arm := (0.25 if reduced else 1.0)*cast*aim_reach*taken
	var guard := 0.0 if reduced else cast*taken
	var recoil := 0.0 if reduced else flash*cast
	# Idle: a breath and a slower weight shift phased from the accepted tick alone (zero at tick 0). It fades in as
	# the Courier stops and is off while dodging, in terminal poses and in reduced motion.
	var idle := 0.0 if reduced else (1.0-speed_blend)*(1.0-_brace)*(1.0-slump)*(1.0-win)
	var breath := sin(TAU*float(_tick)/float(IDLE_BREATH))*idle
	var sway := sin(TAU*float(_tick)/float(IDLE_SWAY))*idle
	var shift := 0.01*sway
	var hip_y := REST_HIP - 0.049*sweep*sweep - 0.233*_brace - 0.042*settle_env - 0.05*pivot - 0.035*hit - 0.03*coil*_brace - 0.3*slump - 0.025*uplink
	_coat.rotation = Vector3(
		-0.06 - 0.225*run - 0.71*_brace - 0.14*settle_rebound + LEAN_GAIN*lean.z + 0.1*pivot + 0.3*hit*push.z - 0.55*slump + 0.14*win + 0.08*coil - 0.012*breath,
		-0.19*sweep + 0.28*_brace,
		0.057*sweep + 0.19*_brace - LEAN_GAIN*lean.x - 0.3*hit*push.x + 0.012*sway
	)
	_chest.position.y = 0.2 + 0.005*breath
	_chest.rotation = Vector3(0.06*recoil, twist, 0.0)
	_hood.rotation = Vector3(0.174*run + 0.49*_brace + 0.08*settle_env + 0.22*hit*push.z + 0.42*slump + 0.2*uplink - 0.18*win + 0.01*breath, look, -0.15*hit*push.x)
	# Negative X rotation streams hanging (-Y) coat panels backward toward +Z (courier faces -Z).
	for ti in _coat_tails.size():
		var tail := _coat_tails[ti]
		if ti < 2:
			var side := 2 * ti - 1
			tail.rotation = Vector3(
				-(0.32*run + 0.18*side*sweep + 0.54*_brace + 0.12*settle_env + 0.12*maxf(0.0,-lean.z)),
				0.0,
				side*(0.06 + 0.10*run + 0.14*_brace + 0.06*settle_env)
			)
		else:
			tail.rotation = Vector3(
				-(0.41*run + 0.08*absf(sweep) + 0.65*_brace + 0.14*settle_env + 0.16*maxf(0.0,-lean.z)),
				0.0,
				0.06*sweep
			)
	for i in 2:
		var side := 2*i-1
		var hip_at := Vector3(side*HIP+shift,hip_y,0)
		var foot: Vector3
		var foot_yaw := 0.0
		var pitch := 0.0
		if reduced:
			# Reduced motion glides on a square stance; only the dodge brace changes it.
			foot = Vector3(side*HIP,0,side*0.416*_brace)
		else:
			foot = to_heading*(_ground[i]-position)+Vector3.UP*_lift[i]
			foot_yaw = wrapf(_foot_yaw[i]-_yaw,-PI,PI)
			pitch = _pitch[i]
			if _brace>0.0 and release>0.0 and side>0:
				# The trailing foot steps through on the dodge release.
				foot += Vector3(0,0.12*release,-0.3*release*_brace)
		_boots[i].position = foot
		_boots[i].rotation = Vector3(pitch,foot_yaw,0)
		var ankle := foot+Vector3.UP*ANKLE
		# Lower the pelvis only as far as needed to keep a far planted sole in reach.
		var flat := Vector2(ankle.x-hip_at.x,ankle.z-hip_at.z).length()
		var reach := 2.0*BONE*0.995
		if flat < reach:
			hip_y = minf(hip_y, ankle.y+sqrt(reach*reach-flat*flat))
	_coat.position = Vector3(shift,hip_y,0)
	for i in 2:
		var side := 2*i-1
		_leg(i, Vector3(side*HIP+shift,hip_y,0), _boots[i].position+Vector3.UP*ANKLE)
		var arm_x := -0.28+side*sweep*0.74+(0.56+side*0.91)*_brace-0.12*settle_rebound - 0.9*coil + 0.5*hit - 0.25*slump + 0.18*LEAN_GAIN*lean.z + 0.02*side*sway
		var arm_z := side*(0.171+0.41*_brace+0.04*settle_env+0.25*hit+0.02*breath)
		var elbow_x := 0.46+run*0.86+side*sweep*0.194+0.49*_brace+0.10*settle_env + 0.7*hit - 0.3*slump + 0.03*breath
		if side>0:
			# Uplink hold: the courier raises the wrist relay toward the visor. Extraction lifts it overhead.
			arm_x = lerpf(arm_x,1.2,uplink)
			arm_z = lerpf(arm_z,-0.32,uplink)
			elbow_x = lerpf(elbow_x,1.95,uplink)
			arm_x = lerpf(arm_x,2.75,win)
			arm_z = lerpf(arm_z,0.12,win)
			elbow_x = lerpf(elbow_x,0.3,win)
		else:
			# The off hand comes up into a half guard while casting.
			arm_x = lerpf(arm_x,0.35,0.55*guard)
			elbow_x = lerpf(elbow_x,1.5,0.55*guard)
		if side>0 and aim_arm>0.0:
			# Cast: the arm swings up along the aim, punches straight on the launch tick and keeps a slight bend
			# in the hold. A rotation blend keeps aims near straight back continuous.
			var target := Basis.from_euler(Vector3(CAST_ARM-0.12*recoil,arm_yaw,0.104)).get_rotation_quaternion()
			var loco := Basis.from_euler(Vector3(arm_x,0,arm_z)).get_rotation_quaternion()
			_arms[i].quaternion = loco.slerp(target,aim_arm)
			elbow_x = lerpf(elbow_x,CAST_ELBOW*smoothstep(0.0,6.0,float(_tick-newest)),aim_arm)
		else:
			_arms[i].rotation = Vector3(arm_x,0,arm_z)
		_elbows[i].rotation.x = elbow_x
	if _lens_paint:
		# The lens flashes on the launch tick and glows through the hold. Reduced motion keeps only the steady glow.
		var spark := 0.0 if reduced else flash
		_lens_paint.emission_energy_multiplier = GLOW + 0.9*cast + 3.2*spark
		# Extend the shutter with the cast. A held white face reads from above
		# even when reduced motion suppresses recoil and the initial spark.
		var open := smoothstep(0.0,0.74,cast)
		var width := 0.108+0.105*open+0.064*spark
		_lens.scale = Vector3(width,0.03+0.066*open+0.052*spark,width)
