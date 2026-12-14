extends RefCounted
## DENSITY-2: Deterministic offline procedural VAT baker and 6 faithful toy-scale
## enemy silhouettes matching the Civic Pulse enamel/ink/brass/lamp art direction.
## Zero third-party plugins, zero external assets, zero Skeleton3D/AnimationPlayer.

const VAT_FRAMES := 16
const VAT_TRACKS := 3 # 0 = idle/patrol, 1 = pursuit/hover, 2 = windup/cast

const ARCH_VENDOR := 0     # victorianVendor (7-layer octagonal scalloped kiosk)
const ARCH_DRONE := 1      # interceptorDrone (ink chassis + twin brass nacelles)
const ARCH_CLOUD := 2      # fogAnalyticsCloud (5-point radial violet cloud + glowing core)
const ARCH_WARDEN := 3     # relayWarden (biped + twin tall brass shields + crimson armor)
const ARCH_INFORMANT := 4  # autonomousInformant (swift biped + crimson enamel cloak)
const ARCH_WITCH := 5      # sutroSignalWitch (biped + violet robe + twin Sutro spire horns)
const ARCH_COUNT := 6

# Backward-compatible aliases used by tests.
const ARCH_KIOSK := ARCH_VENDOR
const ARCH_CASTER := ARCH_WITCH

const KIND_TO_ARCH := {
	"victorianVendor": ARCH_VENDOR,
	"interceptorDrone": ARCH_DRONE,
	"fogAnalyticsCloud": ARCH_CLOUD,
	"relayWarden": ARCH_WARDEN,
	"autonomousInformant": ARCH_INFORMANT,
	"sutroSignalWitch": ARCH_WITCH,
}

# Neutral instance multiplier so baked per-part linear vertex colors (ink, enamel,
# brass, violet, warm lamp visors) stay 100% faithful without monochrome tint washout.
const KIND_TINT := {
	"victorianVendor": Color.WHITE,
	"interceptorDrone": Color.WHITE,
	"fogAnalyticsCloud": Color.WHITE,
	"relayWarden": Color.WHITE,
	"autonomousInformant": Color.WHITE,
	"sutroSignalWitch": Color.WHITE,
}

var meshes: Array[ArrayMesh] = []
var pos_textures: Array[ImageTexture] = []
var norm_textures: Array[ImageTexture] = []
var materials: Array[ShaderMaterial] = []
var _vertex_counts: Array[int] = []
var _digest := ""


func _init():
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	var shader: Shader = preload("res://vat.gdshader")
	for arch in ARCH_COUNT:
		var geo := _build_geometry(arch)
		var mesh := _commit_mesh(geo)
		var baked := _bake_vat(geo, arch, hasher)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("vat_pos", baked.pos_tex)
		mat.set_shader_parameter("vat_norm", baked.norm_tex)
		mat.set_shader_parameter("vat_frames", VAT_FRAMES)
		mat.set_shader_parameter("vat_tracks", VAT_TRACKS)
		mat.set_shader_parameter("vat_time", 0.0)
		mat.set_shader_parameter("high_contrast", false)
		mat.set_shader_parameter("reduced_motion", false)
		mat.set_shader_parameter("neon_boost", 0.0)
		meshes.append(mesh)
		pos_textures.append(baked.pos_tex)
		norm_textures.append(baked.norm_tex)
		materials.append(mat)
		_vertex_counts.append(geo.verts.size())
	_digest = hasher.finish().hex_encode()


func set_flags(reduced: bool, high_contrast: bool, neon_boost := 0.0):
	for mat in materials:
		mat.set_shader_parameter("reduced_motion", reduced)
		mat.set_shader_parameter("high_contrast", high_contrast)
		mat.set_shader_parameter("neon_boost", neon_boost)


func set_time(vat_time: float):
	for mat in materials:
		mat.set_shader_parameter("vat_time", vat_time)


func vat_digest() -> String:
	return _digest


func vat_summary() -> Dictionary:
	return {
		"archetypes": ARCH_COUNT,
		"frames": VAT_FRAMES,
		"tracks": VAT_TRACKS,
		"vertex_counts": _vertex_counts.duplicate(),
		"digest": _digest,
	}


static func archetype_for(kind: String) -> int:
	return KIND_TO_ARCH.get(kind, -1)


static func tint_for(kind: String) -> Color:
	return KIND_TINT.get(kind, Color.WHITE)


# Append an optionally rotated box with flat CW outward normals and linear vertex colors.
func _add_box(geo: Dictionary, center: Vector3, ext: Vector3, shade: Color, emissive: float,
		part_id: int, rot := Basis.IDENTITY):
	var hx := ext.x * 0.5
	var hy := ext.y * 0.5
	var hz := ext.z * 0.5
	var lin := shade.srgb_to_linear()
	# Godot 4.7.2 ArrayMesh front faces use CW winding: (v2 - v0).cross(v1 - v0) aligns with outward normal.
	var faces := [
		[Vector3.UP,      [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)]],
		[Vector3.DOWN,    [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)]],
		[Vector3.FORWARD, [Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)]],
		[Vector3.BACK,    [Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz)]],
		[Vector3.LEFT,    [Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz)]],
		[Vector3.RIGHT,   [Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)]],
	]
	for face in faces:
		var n: Vector3 = (rot * (face[0] as Vector3)).normalized()
		var q: Array = face[1]
		for idx in [0, 1, 2, 0, 2, 3]:
			geo.verts.append(center + rot * (q[idx] as Vector3))
			geo.norms.append(n)
			geo.colors.append(lin)
			geo.emissive.append(emissive)
			geo.parts.append(part_id)


# Append a tapered octagonal cylinder with verified CW outward winding (matches CylinderMesh radial_segments=8).
# Hidden interior/bottom caps are omitted by default to halve triangle count while keeping exterior identical.
func _add_cylinder(geo: Dictionary, center_y: float, height: float, r_bot: float, r_top: float,
		shade: Color, emissive: float, part_id: int, cap_top := true, cap_bottom := false, segments := 8):
	var y_bot := center_y - height * 0.5
	var y_top := center_y + height * 0.5
	var lin := shade.srgb_to_linear()
	var c_top := Vector3(0.0, y_top, 0.0)
	var c_bot := Vector3(0.0, y_bot, 0.0)
	for s in segments:
		var a0 := TAU * float(s) / float(segments)
		var a1 := TAU * float(s + 1) / float(segments)
		var am := 0.5 * (a0 + a1)
		var t0 := Vector3(cos(a0) * r_top, y_top, sin(a0) * r_top)
		var t1 := Vector3(cos(a1) * r_top, y_top, sin(a1) * r_top)
		var b0 := Vector3(cos(a0) * r_bot, y_bot, sin(a0) * r_bot)
		var b1 := Vector3(cos(a1) * r_bot, y_bot, sin(a1) * r_bot)
		if cap_top:
			# Top cap: (c_top, t0, t1) -> (t1 - c_top).cross(t0 - c_top) points +Y (CW outward).
			for v in [c_top, t0, t1]:
				geo.verts.append(v)
				geo.norms.append(Vector3.UP)
				geo.colors.append(lin)
				geo.emissive.append(emissive)
				geo.parts.append(part_id)
		if cap_bottom:
			# Bottom cap: (c_bot, b1, b0) -> (b0 - c_bot).cross(b1 - c_bot) points -Y (CW outward).
			for v in [c_bot, b1, b0]:
				geo.verts.append(v)
				geo.norms.append(Vector3.DOWN)
				geo.colors.append(lin)
				geo.emissive.append(emissive)
				geo.parts.append(part_id)
		# Side quad: [t1, t0, b0, b1] -> CW outward normal along sloped radial vector.
		var side_n := Vector3(cos(am) * height, r_bot - r_top, sin(am) * height).normalized()
		for v in [t1, t0, b0, t1, b0, b1]:
			geo.verts.append(v)
			geo.norms.append(side_n)
			geo.colors.append(lin)
			geo.emissive.append(emissive)
			geo.parts.append(part_id)


func _build_geometry(arch: int) -> Dictionary:
	var geo := {"verts": PackedVector3Array(), "norms": PackedVector3Array(),
		"colors": PackedColorArray(), "emissive": PackedFloat32Array(), "parts": PackedInt32Array()}
	var ink := Color("182039")
	var brass := Color("ec954a")
	var enamel := Color("c52d52")
	var light := Color("fef48e")
	match arch:
		ARCH_VENDOR:
			# Exact 7-layer octagonal scalloped Victorian kiosk from original _vendor() (exposed caps only).
			_add_cylinder(geo, 0.14, 0.28, 0.54, 0.44, Color("263042"), 0.0, 0, true, false)
			_add_cylinder(geo, 0.73, 0.90, 0.39, 0.39, Color("921637"), 0.0, 1, false, false)
			_add_cylinder(geo, 1.22, 0.08, 0.41, 0.41, Color("ffeb99"), 1.0, 1, false, false)
			_add_cylinder(geo, 1.37, 0.22, 0.40, 0.40, Color("171d29"), 0.0, 1, false, false)
			_add_cylinder(geo, 1.55, 0.14, 0.71, 0.71, Color("ff4164"), 0.0, 2, false, false)
			_add_cylinder(geo, 1.81, 0.38, 0.71, 0.21, Color("b31b45"), 0.0, 2, true, false)
			_add_cylinder(geo, 2.04, 0.10, 0.22, 0.15, Color("ffeb99"), 1.0, 2, true, false)
		ARCH_DRONE:
			# Exact ink chassis + twin brass nacelles + warm headlights & visor.
			_add_box(geo, Vector3(0, 1.45, 0), Vector3(1.35, 0.36, 0.58), ink, 0.0, 0)
			_add_box(geo, Vector3(-0.63, 1.58, 0), Vector3(0.32, 0.24, 1.10), brass, 0.0, 1)
			_add_box(geo, Vector3(0.63, 1.58, 0), Vector3(0.32, 0.24, 1.10), brass, 0.0, 2)
			_add_box(geo, Vector3(-0.63, 1.58, 0.56), Vector3(0.26, 0.12, 0.04), light, 1.0, 1)
			_add_box(geo, Vector3(0.63, 1.58, 0.56), Vector3(0.26, 0.12, 0.04), light, 1.0, 2)
			_add_box(geo, Vector3(0, 1.48, 0.32), Vector3(0.58, 0.19, 0.08), light, 1.0, 3)
		ARCH_CLOUD:
			# Exact 5-point radial angled violet cloud cluster + glowing core ring.
			for i in 5:
				var a := TAU * float(i) / 5.0
				var rot := Basis(Vector3.UP, -a)
				_add_box(geo, Vector3(cos(a) * 0.5, 1.50, sin(a) * 0.5),
					Vector3(0.54, 0.70, 0.54), Color("9265ce"), 0.0, 1 + (i % 3), rot)
			_add_box(geo, Vector3(0, 1.20, 0), Vector3(0.95, 0.15, 0.95), light, 1.0, 0)
		ARCH_WARDEN:
			# Exact biped armored shield-warden: ink legs, tall brass shields, crimson torso, ink helm, visor.
			_add_box(geo, Vector3(-0.19, 0.40, 0), Vector3(0.24, 0.80, 0.31), ink, 0.0, 1)
			_add_box(geo, Vector3(0.19, 0.40, 0), Vector3(0.24, 0.80, 0.31), ink, 0.0, 2)
			_add_box(geo, Vector3(-0.54, 1.00, 0.15), Vector3(0.36, 1.60, 0.55), brass, 0.0, 3)
			_add_box(geo, Vector3(0.54, 1.00, 0.15), Vector3(0.36, 1.60, 0.55), brass, 0.0, 4)
			_add_box(geo, Vector3(0, 1.04, 0), Vector3(0.76, 0.87, 0.55), enamel, 0.0, 0)
			_add_box(geo, Vector3(0, 1.68, 0), Vector3(0.56, 0.46, 0.53), ink, 0.0, 0)
			_add_box(geo, Vector3(0, 1.70, 0.28), Vector3(0.49, 0.11, 0.04), light, 1.0, 0)
		ARCH_INFORMANT:
			# Exact biped swift courier-hunter: ink legs, crimson cloak torso, ink helm, visor.
			_add_box(geo, Vector3(-0.19, 0.40, 0), Vector3(0.24, 0.80, 0.31), ink, 0.0, 1)
			_add_box(geo, Vector3(0.19, 0.40, 0), Vector3(0.24, 0.80, 0.31), ink, 0.0, 2)
			_add_box(geo, Vector3(0, 1.04, 0), Vector3(0.76, 0.87, 0.55), enamel, 0.0, 0)
			_add_box(geo, Vector3(0, 1.68, 0), Vector3(0.56, 0.46, 0.53), ink, 0.0, 0)
			_add_box(geo, Vector3(0, 1.70, 0.28), Vector3(0.49, 0.11, 0.04), light, 1.0, 0)
		_:
			# ARCH_WITCH: Exact biped Sutro-spire caster: ink legs, violet robe, ink helm, visor, twin angled glowing horns.
			_add_box(geo, Vector3(-0.19, 0.40, 0), Vector3(0.24, 0.80, 0.31), ink, 0.0, 1)
			_add_box(geo, Vector3(0.19, 0.40, 0), Vector3(0.24, 0.80, 0.31), ink, 0.0, 2)
			_add_box(geo, Vector3(0, 1.04, 0), Vector3(0.76, 0.87, 0.55), Color("783bcb"), 0.0, 0)
			_add_box(geo, Vector3(0, 1.68, 0), Vector3(0.56, 0.46, 0.53), ink, 0.0, 0)
			_add_box(geo, Vector3(0, 1.70, 0.28), Vector3(0.49, 0.11, 0.04), light, 1.0, 0)
			_add_box(geo, Vector3(-0.34, 1.88, 0), Vector3(0.07, 1.24, 0.07), light, 1.0, 3, Basis(Vector3.BACK, 0.29))
			_add_box(geo, Vector3(0.34, 1.88, 0), Vector3(0.07, 1.24, 0.07), light, 1.0, 4, Basis(Vector3.BACK, -0.29))
	return geo


func _commit_mesh(geo: Dictionary) -> ArrayMesh:
	var n: int = geo.verts.size()
	var uv2 := PackedVector2Array()
	uv2.resize(n)
	for i in n:
		uv2[i] = Vector2(float(i), geo.emissive[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = geo.verts
	arrays[Mesh.ARRAY_NORMAL] = geo.norms
	arrays[Mesh.ARRAY_COLOR] = geo.colors
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _bake_vat(geo: Dictionary, arch: int, hasher: HashingContext) -> Dictionary:
	var width: int = geo.verts.size()
	var height: int = VAT_FRAMES * VAT_TRACKS
	var pos_img := Image.create(width, height, false, Image.FORMAT_RGBAF)
	var norm_img := Image.create(width, height, false, Image.FORMAT_RGBAF)
	for track in VAT_TRACKS:
		for frame in VAT_FRAMES:
			var t := float(frame) / float(VAT_FRAMES)
			var ang := TAU * t
			var row := track * VAT_FRAMES + frame
			for vid in width:
				var v: Vector3 = geo.verts[vid]
				var n: Vector3 = geo.norms[vid]
				var part: int = geo.parts[vid]
				var deformed := _deform(arch, track, ang, v, n, part)
				var dp: Vector3 = deformed.pos - v
				var dn: Vector3 = deformed.norm.normalized()
				pos_img.set_pixel(vid, row, Color(dp.x, dp.y, dp.z, 1.0))
				norm_img.set_pixel(vid, row, Color(dn.x, dn.y, dn.z, 1.0))
	hasher.update(pos_img.get_data())
	hasher.update(norm_img.get_data())
	return {
		"pos_tex": ImageTexture.create_from_image(pos_img),
		"norm_tex": ImageTexture.create_from_image(norm_img),
	}


func _deform(arch: int, track: int, ang: float, v: Vector3, n: Vector3, part: int) -> Dictionary:
	var pos := v
	var norm := n
	match arch:
		ARCH_VENDOR:
			# Track 0: gentle rotating canopy; Track 1: patrol gait bob; Track 2: telegraph lift & pulse.
			if part == 2:
				var spin := ang if track == 0 else (sin(ang) * 0.25 if track == 1 else ang * 2.0)
				var rot := Basis(Vector3.UP, spin)
				pos = rot * Vector3(pos.x, 0.0, pos.z) + Vector3(0.0, v.y, 0.0)
				norm = rot * norm
			if track == 1:
				pos += Vector3(sin(ang) * 0.05 * (v.y * 0.5), absf(sin(ang)) * 0.10, 0.0)
			elif track == 2:
				var pulse := 1.0 + 0.10 * sin(ang)
				pos = Vector3(pos.x * pulse, pos.y + 0.14 * maxf(0.0, sin(ang)), pos.z * pulse)
		ARCH_DRONE:
			# Track 0: hover bob; Track 1: pursuit forward pitch & bank; Track 2: optic lock flare.
			var hover := sin(ang) * (0.10 if track == 0 else 0.16)
			var bank := sin(ang) * (0.05 if track == 0 else (0.18 if track == 1 else 0.08))
			if part == 1:
				pos.y += sin(ang * 2.0) * 0.05
			elif part == 2:
				pos.y -= sin(ang * 2.0) * 0.05
			var tilt := Basis(Vector3.FORWARD, bank)
			if track == 1:
				tilt = tilt * Basis(Vector3.RIGHT, 0.16)
			elif track == 2:
				pos.x *= 1.0 + 0.12 * maxf(0.0, sin(ang))
			var pivot := Vector3(0.0, 1.48, 0.0)
			pos = tilt * (pos - pivot) + pivot + Vector3(0.0, hover, 0.0)
			norm = tilt * norm
		ARCH_CLOUD:
			# Orbiting 5-point cloud cluster + bob + radial expansion on windup.
			if part >= 1:
				var speed := 1.0 if track == 0 else (2.0 if track == 1 else 3.0)
				var rot := Basis(Vector3.UP, ang * speed)
				var lift := sin(ang + float(part) * 2.094) * (0.10 if track != 2 else 0.22)
				var radial := 1.0 + (0.20 * maxf(0.0, sin(ang)) if track == 2 else 0.0)
				pos = rot * Vector3(pos.x * radial, 0.0, pos.z * radial) + Vector3(0.0, v.y + lift, 0.0)
				norm = rot * norm
			else:
				pos.y += sin(ang) * (0.06 if track == 0 else 0.12)
		ARCH_WARDEN, ARCH_INFORMANT, ARCH_WITCH:
			# Biped gait: alternating legs (parts 1 & 2), torso bob/lean, shield/horn telegraph (parts 3 & 4).
			var stride_amp := 0.04 if track == 0 else (0.22 if track == 1 else 0.08)
			if part == 1 or part == 2:
				var sign_leg := 1.0 if part == 1 else -1.0
				var swing := sin(ang) * stride_amp * sign_leg
				var lift := maxf(0.0, cos(ang) * sign_leg) * (0.08 if track == 1 else 0.02)
				var hip := Vector3(0.0, 0.80, 0.0)
				var rot := Basis(Vector3.RIGHT, swing * 1.4)
				pos = rot * (pos - hip) + hip + Vector3(0.0, lift, swing * 0.25)
				norm = rot * norm
			else:
				var bob := absf(sin(ang)) * (0.03 if track == 0 else (0.10 if track == 1 else 0.06))
				pos.y += bob
				if track == 1:
					var lean := Basis(Vector3.RIGHT, 0.12)
					var waist := Vector3(0.0, 0.82, 0.0)
					pos = lean * (pos - waist) + waist
					norm = lean * norm
				elif track == 2:
					var flare := maxf(0.0, sin(ang))
					if part == 3:
						pos += Vector3(-0.14 * flare, 0.12 * flare, 0.08 * flare)
					elif part == 4:
						pos += Vector3(0.14 * flare, 0.12 * flare, 0.08 * flare)
					else:
						pos.y += 0.10 * flare
	return {"pos": pos, "norm": norm}
