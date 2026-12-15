extends Node3D
## DENSITY-5: Pure presentation neon spectacle layer (MultiMesh sparks + wet street glints).
## Driven strictly by read-only state/events; disabled/attenuated cleanly under
## reduced motion and high contrast so critical cues always dominate.

const MAX_PARTICLES := 512
const STRIDE := 20
const BUF_FLOATS := MAX_PARTICLES * STRIDE
const Q := 256.0

const DISTRICT_NEON := [
	Color("ff994a"), # Residential Wedge
	Color("3ce0e0"), # Transit Spine
	Color("6ae09e"), # Civic Plaza
	Color("ffab3d"), # Service Seam
	Color("32faff"), # Relay Grid
	Color("ff5c77"), # Authority Court
	Color("4be8e8"), # Waterfront Quay
]

var disabled := false
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _buf := PackedFloat32Array()
var _mat := StandardMaterial3D.new()
var _bursts: Array[Dictionary] = []
var _visible := 0


func _ready():
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, 0.03, 0.14)
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = false

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mm.instance_count = MAX_PARTICLES
	_mm.visible_instance_count = 0

	_buf.resize(BUF_FLOATS)
	_node = MultiMeshInstance3D.new()
	_node.multimesh = _mm
	_node.material_override = _mat
	_node.custom_aabb = AABB(Vector3(-512, -16, -512), Vector3(1024, 48, 1024))
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_node)


func reset():
	_bursts.clear()
	if _mm:
		_mm.visible_instance_count = 0
	_visible = 0


func consume(state: Dictionary, events: Array):
	var tick: int = int(state.get("tick", 0))
	_bursts = _bursts.filter(func(b): return tick - b.tick < 20)
	for ev in events:
		var kind: String = ev.get("eventType", "")
		if kind in ["evolutionBeam", "decoyField", "subgraphDisable", "patternVolley", "defeated"]:
			var p: Dictionary = state.get("player", {})
			var x := float(ev.get("payload", {}).get("x", p.get("x", 0))) / Q
			var z := float(ev.get("payload", {}).get("z", p.get("z", 0))) / Q
			var y := float(p.get("y", 0)) / Q + 0.8
			var tint := Color("32faff") if kind in ["evolutionBeam", "subgraphDisable"] else (Color("ff8c3a") if kind == "patternVolley" else Color("ffda75"))
			_bursts.append({"tick": tick, "at": Vector3(x, y, z), "tint": tint, "seed": int(ev.get("ordinal", 0)) + tick})
			if _bursts.size() > 24:
				_bursts.pop_front()


func present(state: Dictionary, district_index: int, quality: String, reduced: bool, high_contrast: bool):
	if not _mm:
		return
	if disabled or reduced or high_contrast:
		if _visible != 0:
			_mm.visible_instance_count = 0
			_visible = 0
		return
	var tick: int = int(state.get("tick", 0))
	var p: Dictionary = state.get("player", {})
	var center := Vector3(float(p.get("x", 0)), float(p.get("y", 0)), float(p.get("z", 0))) / Q
	var accent: Color = DISTRICT_NEON[clampi(district_index, 0, DISTRICT_NEON.size() - 1)]
	var count := 0

	# 1. Event-driven neon burst sparks
	for b in _bursts:
		var age := tick - int(b.tick)
		if age < 0 or age >= 20:
			continue
		var frac := float(age) / 20.0
		var sparks := 8 if quality == "high" else 4
		for s_idx in sparks:
			if count >= MAX_PARTICLES:
				break
			var ang := TAU * float(s_idx) / float(sparks) + float(b.seed % 17) * 0.21
			var radius := 0.4 + frac * 2.4
			var pos: Vector3 = b.at + Vector3(cos(ang) * radius, (1.0 - frac) * 0.9, sin(ang) * radius)
			_write(count, pos, ang, 1.0 - frac * 0.6, b.tint)
			count += 1

	# 2. High-quality ambient district wet-pavement neon glints (low ground plane, zero cue occlusion)
	if quality == "high":
		var exposure := float(state.get("contact", {}).get("exposure", 0)) / 1000.0
		var glint_count := 32 + int(exposure * 48.0)
		for g in glint_count:
			if count >= MAX_PARTICLES:
				break
			var phase := fposmod(float(tick) * 0.015 + float(g) * 0.137, 1.0)
			var ang := float(g) * 2.3999632 # golden angle deterministic spread
			var dist := 4.5 + fposmod(float(g) * 1.73, 14.0)
			var pos := Vector3(center.x + cos(ang) * dist, center.y + 0.04 + sin(phase * PI) * 0.06, center.z + sin(ang) * dist)
			_write(count, pos, ang, 0.55 + 0.45 * sin(phase * PI), accent)
			count += 1

	if count > 0:
		_mm.buffer = _buf
		_mm.visible_instance_count = count
	elif _visible != 0:
		_mm.visible_instance_count = 0
	_visible = count


func _write(idx: int, pos: Vector3, yaw: float, sc: float, tint: Color):
	var c := cos(yaw) * sc
	var s := sin(yaw) * sc
	var lin := tint.srgb_to_linear()
	var off := idx * STRIDE
	_buf[off + 0] = c
	_buf[off + 1] = 0.0
	_buf[off + 2] = s
	_buf[off + 3] = pos.x
	_buf[off + 4] = 0.0
	_buf[off + 5] = sc
	_buf[off + 6] = 0.0
	_buf[off + 7] = pos.y
	_buf[off + 8] = -s
	_buf[off + 9] = 0.0
	_buf[off + 10] = c
	_buf[off + 11] = pos.z
	_buf[off + 12] = lin.r
	_buf[off + 13] = lin.g
	_buf[off + 14] = lin.b
	_buf[off + 15] = 1.0
	_buf[off + 16] = 0.0
	_buf[off + 17] = 0.0
	_buf[off + 18] = 0.0
	_buf[off + 19] = 1.0


func stats() -> Dictionary:
	return {"allocated": MAX_PARTICLES, "visible": _visible}
