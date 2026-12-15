extends Node3D
## DENSITY-3: Pre-allocated MultiMeshInstance3D projectile layer.
## Projects player projectiles, hostile line projectiles, and uss-rules-002
## pattern volleys from read-only kernel snapshots. Zero physics or authority mutation.

const MAX_PROJECTILES := 2048
const STRIDE := 20
const BUF_FLOATS := MAX_PROJECTILES * STRIDE
const INV_Q := 1.0 / 256.0

const PLAYER_TINT := Color("79ffda")
const SYNC_TINT := Color("ffe066")
const HOSTILE_TINT := Color("ff2e63")
const PATTERN_TINT := Color("ff5c33")

var disabled := false
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _buf := PackedFloat32Array()
var _visible := 0
var _mat := StandardMaterial3D.new()
var _player_lin := PLAYER_TINT.srgb_to_linear()
var _sync_lin := SYNC_TINT.srgb_to_linear()
var _hostile_lin := HOSTILE_TINT.srgb_to_linear()
var _pattern_lin := PATTERN_TINT.srgb_to_linear()


func _ready():
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.24, 0.22, 0.68)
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
	for slot in MAX_PROJECTILES:
		var off := slot * STRIDE
		_buf[off + 15] = 1.0
		_buf[off + 19] = 1.0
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
	var buf := _buf

	# 1. Player projectiles
	for shot in pulse.get("projectiles", []):
		if count >= MAX_PROJECTILES:
			break
		var vx: float = float(shot.get("vx", 0))
		var vz: float = float(shot.get("vz", 1))
		var c := 1.0
		var s := 0.0
		var len_sq := vx * vx + vz * vz
		if len_sq > 1e-8:
			var inv_len := 1.0 / sqrt(len_sq)
			c = vz * inv_len
			s = vx * inv_len
		var tint := _sync_lin if shot.get("sync", false) else _player_lin
		var sz := 1.3 * boost
		var off := count * STRIDE
		buf[off + 0] = c * boost
		buf[off + 2] = s * sz
		buf[off + 3] = float(shot.x) * INV_Q
		buf[off + 5] = boost
		buf[off + 7] = float(shot.get("y", 256)) * INV_Q
		buf[off + 8] = -s * boost
		buf[off + 10] = c * sz
		buf[off + 11] = float(shot.z) * INV_Q
		buf[off + 12] = tint.r
		buf[off + 13] = tint.g
		buf[off + 14] = tint.b
		count += 1

	# 2. Active hostile line projectiles (from forecasts)
	var h_sx := 1.1 * boost
	var h_sz := 1.2 * boost
	var hr := _hostile_lin.r
	var hg := _hostile_lin.g
	var hb := _hostile_lin.b
	for f in pulse.get("forecasts", []):
		if count >= MAX_PROJECTILES:
			break
		if not f.get("projectile", false) or f.get("spent", false):
			continue
		if tick < int(f.get("hitTick", 0)):
			continue
		var dx := float(f.x - f.get("originX", f.x))
		var dz := float(f.z - f.get("originZ", f.z))
		var c := 1.0
		var s := 0.0
		var len_sq := dx * dx + dz * dz
		if len_sq > 1e-8:
			var inv_len := 1.0 / sqrt(len_sq)
			c = dz * inv_len
			s = dx * inv_len
		var off := count * STRIDE
		buf[off + 0] = c * h_sx
		buf[off + 2] = s * h_sz
		buf[off + 3] = float(f.get("frontX", f.x)) * INV_Q
		buf[off + 5] = h_sx
		buf[off + 7] = (float(f.get("y", 0)) + 256.0) * INV_Q
		buf[off + 8] = -s * h_sx
		buf[off + 10] = c * h_sz
		buf[off + 11] = float(f.get("frontZ", f.z)) * INV_Q
		buf[off + 12] = hr
		buf[off + 13] = hg
		buf[off + 14] = hb
		count += 1

	# 3. uss-rules-002 density pattern projectiles (rings, spirals, walls)
	var p_sx := 1.25 * boost
	var p_sz := 1.15 * boost
	var pr := _pattern_lin.r
	var pg := _pattern_lin.g
	var pb := _pattern_lin.b
	for pshot in pulse.get("patternProjectiles", []):
		if count >= MAX_PROJECTILES:
			break
		if tick < int(pshot.hitTick):
			continue
		var vx: float = float(pshot.vx)
		var vz: float = float(pshot.vz)
		var c := 1.0
		var s := 0.0
		var len_sq := vx * vx + vz * vz
		if len_sq > 1e-8:
			var inv_len := 1.0 / sqrt(len_sq)
			c = vz * inv_len
			s = vx * inv_len
		var off := count * STRIDE
		buf[off + 0] = c * p_sx
		buf[off + 2] = s * p_sz
		buf[off + 3] = float(pshot.x) * INV_Q
		buf[off + 5] = p_sx
		buf[off + 7] = (float(pshot.y) + 300.0) * INV_Q
		buf[off + 8] = -s * p_sx
		buf[off + 10] = c * p_sz
		buf[off + 11] = float(pshot.z) * INV_Q
		buf[off + 12] = pr
		buf[off + 13] = pg
		buf[off + 14] = pb
		count += 1

	if count > 0:
		_mm.buffer = buf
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
