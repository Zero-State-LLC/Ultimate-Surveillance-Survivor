extends Node3D
## DENSITY-3: Pre-allocated MultiMeshInstance3D projectile layer.
## Projects player projectiles, hostile line projectiles, and uss-rules-002
## pattern volleys from read-only kernel snapshots. Zero physics or authority mutation.

const MAX_PROJECTILES := 2048
const STRIDE := 20
const BUF_FLOATS := MAX_PROJECTILES * STRIDE
const Q := 256.0

const PLAYER_TINT := Color("79ffda")
const SYNC_TINT := Color("ffda75")
const HOSTILE_TINT := Color("ff496c")
const PATTERN_TINT := Color("ff8c3a")

var disabled := false
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _buf := PackedFloat32Array()
var _visible := 0
var _mat := StandardMaterial3D.new()


func _ready():
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.28, 0.22, 0.78)
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = false

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mm.instance_count = MAX_PROJECTILES
	_mm.visible_instance_count = 0

	_buf.resize(BUF_FLOATS)
	_node = MultiMeshInstance3D.new()
	_node.multimesh = _mm
	_node.material_override = _mat
	_node.custom_aabb = AABB(Vector3(-512, -16, -512), Vector3(1024, 48, 1024))
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_node)


func reset():
	if _mm:
		_mm.visible_instance_count = 0
	_visible = 0


func _write_slot(idx: int, pos: Vector3, dir_x: float, dir_z: float, scale_xyz: Vector3, tint: Color):
	var yaw := atan2(dir_x, dir_z)
	var c := cos(yaw)
	var s := sin(yaw)
	var lin := tint.srgb_to_linear()
	var off := idx * STRIDE
	_buf[off + 0] = c * scale_xyz.x
	_buf[off + 1] = 0.0
	_buf[off + 2] = s * scale_xyz.z
	_buf[off + 3] = pos.x
	_buf[off + 4] = 0.0
	_buf[off + 5] = scale_xyz.y
	_buf[off + 6] = 0.0
	_buf[off + 7] = pos.y
	_buf[off + 8] = -s * scale_xyz.x
	_buf[off + 9] = 0.0
	_buf[off + 10] = c * scale_xyz.z
	_buf[off + 11] = pos.z
	_buf[off + 12] = lin.r
	_buf[off + 13] = lin.g
	_buf[off + 14] = lin.b
	_buf[off + 15] = 1.0
	_buf[off + 16] = 0.0
	_buf[off + 17] = 0.0
	_buf[off + 18] = 0.0
	_buf[off + 19] = 1.0


func present(state: Dictionary, high_contrast := false):
	if not _mm:
		return
	if disabled:
		if _visible != 0:
			_mm.visible_instance_count = 0
			_visible = 0
		return
	var pulse: Dictionary = state.get("pulse", {})
	var tick: int = int(state.get("tick", 0))
	var count := 0
	var boost := 1.25 if high_contrast else 1.0

	# 1. Player projectiles
	for shot in pulse.get("projectiles", []):
		if count >= MAX_PROJECTILES:
			break
		var pos := Vector3(float(shot.x), float(shot.get("y", 256)), float(shot.z)) / Q
		var tint := SYNC_TINT if shot.get("sync", false) else PLAYER_TINT
		_write_slot(count, pos, float(shot.get("vx", 0)), float(shot.get("vz", 1)), Vector3(boost, boost, 1.3 * boost), tint)
		count += 1

	# 2. Active hostile line projectiles (from forecasts)
	for f in pulse.get("forecasts", []):
		if count >= MAX_PROJECTILES:
			break
		if not f.get("projectile", false) or f.get("spent", false):
			continue
		if tick < int(f.get("hitTick", 0)):
			continue
		var pos := Vector3(float(f.get("frontX", f.x)), float(f.get("y", 0)) + 256.0, float(f.get("frontZ", f.z))) / Q
		var dx := float(f.x - f.get("originX", f.x))
		var dz := float(f.z - f.get("originZ", f.z))
		_write_slot(count, pos, dx, dz, Vector3(1.1 * boost, 1.1 * boost, 1.2 * boost), HOSTILE_TINT)
		count += 1

	# 3. uss-rules-002 density pattern projectiles (rings, spirals, walls)
	for pshot in pulse.get("patternProjectiles", []):
		if count >= MAX_PROJECTILES:
			break
		if tick < int(pshot.get("hitTick", 0)):
			continue
		var pos := Vector3(float(pshot.x), float(pshot.get("y", 0)) + 280.0, float(pshot.z)) / Q
		_write_slot(count, pos, float(pshot.get("vx", 0)), float(pshot.get("vz", 1)), Vector3(1.25 * boost, 1.25 * boost, 1.15 * boost), PATTERN_TINT)
		count += 1

	if count > 0:
		_mm.buffer = _buf
		_mm.visible_instance_count = count
	elif _visible != 0:
		_mm.visible_instance_count = 0
	_visible = count


func stats() -> Dictionary:
	return {
		"allocated": MAX_PROJECTILES,
		"buffer_floats": BUF_FLOATS,
		"visible": _visible,
		"physics_nodes": find_children("*", "CollisionObject3D", true, false).size(),
	}
