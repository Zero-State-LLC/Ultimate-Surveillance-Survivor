extends Node3D
## DENSITY-3: Pre-allocated MultiMeshInstance3D projectile layer.
## Projects player projectiles, hostile line projectiles, and uss-rules-002
## pattern volleys from read-only kernel snapshots using a sleek faceted
## directional dart silhouette aligned with docs/art/ART_DIRECTION.md
## (Surveillance Cyan for player shots, Gold for Sync, Detection Red for threats).
## Zero physics or authority mutation.

const MAX_PROJECTILES := 2048
const STRIDE := 20
const BUF_FLOATS := MAX_PROJECTILES * STRIDE
const INV_Q := 1.0 / 256.0

const PLAYER_TINT := Color("39c8d8")
const SYNC_TINT := Color("ffd070")
const HOSTILE_TINT := Color("ef4b47")
const PATTERN_TINT := Color("ff4a44")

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


static func _build_dart_mesh() -> ArrayMesh:
	# Sleek 8-triangle faceted directional dart pointing along +Z (forward velocity).
	# Bright nose/belly shading multiplies with MultiMesh INSTANCE_COLOR for crisp readability.
	var nose := Vector3(0.0, 0.0, 0.34)
	var tail := Vector3(0.0, 0.0, -0.24)
	var ring := [
		Vector3(0.095, 0.0, 0.06),
		Vector3(0.0, 0.085, 0.06),
		Vector3(-0.095, 0.0, 0.06),
		Vector3(0.0, -0.085, 0.06),
	]
	var c_nose := Color(1.0, 1.0, 1.0, 1.0)
	var c_mid := Color(0.92, 0.92, 0.92, 1.0)
	var c_tail := Color(0.42, 0.42, 0.42, 1.0)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var tris := [
		[nose, ring[0], ring[1], c_nose, c_mid, c_mid],
		[nose, ring[1], ring[2], c_nose, c_mid, c_mid],
		[nose, ring[2], ring[3], c_nose, c_mid, c_mid],
		[nose, ring[3], ring[0], c_nose, c_mid, c_mid],
		[tail, ring[1], ring[0], c_tail, c_mid, c_mid],
		[tail, ring[2], ring[1], c_tail, c_mid, c_mid],
		[tail, ring[3], ring[2], c_tail, c_mid, c_mid],
		[tail, ring[0], ring[3], c_tail, c_mid, c_mid],
	]
	var center := Vector3(0.0, 0.0, 0.04)
	for t: Array in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var ca: Color = t[3]
		var cb: Color = t[4]
		var cc: Color = t[5]
		var n := (c - a).cross(b - a)
		if n.dot((a + b + c) / 3.0 - center) < 0.0:
			var tmp_v := b
			b = c
			c = tmp_v
			var tmp_c := cb
			cb = cc
			cc = tmp_c
			n = -n
		n = n.normalized()
		verts.append_array([a, b, c])
		norms.append_array([n, n, n])
		colors.append_array([ca, cb, cc])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _ready():
	var mesh := _build_dart_mesh()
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
		var sx := 1.05 * boost
		var sz := 1.35 * boost
		var off := count * STRIDE
		buf[off + 0] = c * sx
		buf[off + 2] = s * sz
		buf[off + 3] = float(shot.x) * INV_Q
		buf[off + 5] = sx
		buf[off + 7] = float(shot.get("y", 256)) * INV_Q
		buf[off + 8] = -s * sx
		buf[off + 10] = c * sz
		buf[off + 11] = float(shot.z) * INV_Q
		buf[off + 12] = tint.r
		buf[off + 13] = tint.g
		buf[off + 14] = tint.b
		count += 1

	# 2. Active hostile line projectiles (from forecasts)
	var h_sx := 1.1 * boost
	var h_sz := 1.25 * boost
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
	var p_sx := 1.15 * boost
	var p_sz := 1.25 * boost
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
