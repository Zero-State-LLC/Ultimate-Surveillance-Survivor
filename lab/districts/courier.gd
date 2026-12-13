extends Node3D

const CHARCOAL := "15253c"
const HONEY := "ffae18"
const FOAM := "dcfff3"
const COPPER := "cf5625"
var _legs: Array[Node3D]
var _arms: Array[Node3D]
var _soles: Array[MeshInstance3D]
var _pose: Node3D
var _step := 0.0
var _last_tick := -1

func _joint(parent: Node3D, where: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = where
	parent.add_child(n)
	return n

func _part(parent: Node3D, where: Vector3, size: Vector3, paint: String, box := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	if box:
		n.mesh = BoxMesh.new()
	else:
		var body := SphereMesh.new()
		body.radial_segments = 12
		body.rings = 6
		n.mesh = body
	n.scale = size
	n.position = where
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(paint)
	if paint == HONEY or paint == FOAM:
		material.emission_enabled = true
		material.emission = Color(paint)
		material.emission_energy_multiplier = 0.5
	n.material_override = material
	parent.add_child(n)
	return n

func _ready():
	_pose = _joint(self, Vector3.ZERO)
	for side: int in [-1,1]:
		var leg := _joint(_pose,Vector3(side*0.132,0.83,0))
		_legs.append(leg)
		_part(leg,Vector3(0,-0.19,0),Vector3(0.25,0.57,0.26),CHARCOAL)
		_part(leg,Vector3(0,-0.56,0),Vector3(0.20,0.43,0.23),"243858")
		_part(leg,Vector3(0,-0.74,-0.053),Vector3(0.21,0.145,0.36),CHARCOAL,true)
		_soles.append(_part(leg,Vector3(0,-0.799,-0.053),Vector3(0.21,0.036,0.36),FOAM,true))
		var arm := _joint(_pose,Vector3(side*0.318,1.335,-0.036))
		_arms.append(arm)
		_part(arm,Vector3(0,-0.12,0),Vector3(0.22,0.45,0.26),HONEY)
		_part(arm,Vector3(0,-0.318,-0.12),Vector3(0.171,0.21,0.41),COPPER)
		_part(arm,Vector3(0,-0.298,-0.34),Vector3(0.16,0.183,0.17),CHARCOAL)
	_part(_pose,Vector3(0,1.15,0),Vector3(0.67,0.84,0.48),HONEY)
	_part(_pose,Vector3(0,0.93,0),Vector3(0.55,0.19,0.44),COPPER,true)
	_part(_pose,Vector3(0,1.18,0.255),Vector3(0.445,0.523,0.209),CHARCOAL,true)
	_part(_pose,Vector3(0,1.14,0.368),Vector3(0.37,0.12,0.032),FOAM,true)
	_part(_pose,Vector3(0,1.482,-0.02),Vector3(0.59,0.254,0.53),COPPER)
	_part(_pose,Vector3(0,1.70,-0.09),Vector3(0.498,0.50,0.512),HONEY)
	_part(_pose,Vector3(0,1.68,-0.267),Vector3(0.41,0.36,0.296),CHARCOAL)
	_part(_pose,Vector3(0,1.728,-0.395),Vector3(0.28,0.071,0.073),FOAM,true)
	var halo := MeshInstance3D.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.72
	rim.outer_radius = 0.782
	rim.rings = 32
	rim.ring_segments = 6
	halo.mesh = rim
	var beacon := StandardMaterial3D.new()
	beacon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon.albedo_color = Color("fff19e")
	halo.material_override = beacon
	halo.position.y = 0.026
	add_child(halo)

func pose(at: Vector3, normal: Vector3, tick: int):
	if tick == _last_tick and position == at:
		return
	_last_tick = tick
	var delta := at-position
	var stride := Vector2(delta.x,delta.z).length()
	if stride > 0.001 and stride < 1.0:
		_step += stride*3.6
		_pose.rotation.y = atan2(-delta.x,-delta.z)
	else:
		_step = 0.0
	for i in 2:
		var swing := sin(_step)*(1.0 if i == 0 else -1.0)
		_legs[i].rotation.x = swing*0.49
		_arms[i].rotation.x = -swing*0.56
	# Lift the body until the lowest animated sole meets the local support plane.
	var contact := INF
	for i in _legs.size():
		var bounds := _soles[i].mesh.get_aabb()
		var pose_to_ground := _legs[i].transform * _soles[i].transform
		for index in 8:
			contact = minf(contact, (pose_to_ground * bounds.get_endpoint(index)).y)
	_pose.position.y = -contact
	basis = Basis(Quaternion(Vector3.UP,normal))
	position = at
