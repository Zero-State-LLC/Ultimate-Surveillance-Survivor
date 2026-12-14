extends RefCounted
## DENSITY-2: Deterministic offline procedural VAT baker and silhouette meshes.
## Zero third-party plugins, zero external assets, zero Skeleton3D/AnimationPlayer.

const VAT_FRAMES := 16
const VAT_TRACKS := 3 # 0 = idle/patrol, 1 = pursuit/hover, 2 = windup/cast

const ARCH_KIOSK := 0   # victorianVendor, relayWarden
const ARCH_DRONE := 1   # interceptorDrone, autonomousInformant
const ARCH_CASTER := 2  # fogAnalyticsCloud, sutroSignalWitch
const ARCH_COUNT := 3

const KIND_TO_ARCH := {
	"victorianVendor": ARCH_KIOSK,
	"relayWarden": ARCH_KIOSK,
	"interceptorDrone": ARCH_DRONE,
	"autonomousInformant": ARCH_DRONE,
	"fogAnalyticsCloud": ARCH_CASTER,
	"sutroSignalWitch": ARCH_CASTER,
}

const KIND_TINT := {
	"victorianVendor": Color("d82852"),
	"relayWarden": Color("ec954a"),
	"interceptorDrone": Color("32d8ff"),
	"autonomousInformant": Color("ff784f"),
	"fogAnalyticsCloud": Color("9b6fe0"),
	"sutroSignalWitch": Color("c74fff"),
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
	return KIND_TINT.get(kind, Color("c52d52"))


# Append an axis-aligned box with flat normals and per-part role tag (for VAT animation).
func _add_box(geo: Dictionary, center: Vector3, ext: Vector3, shade: Color, emissive: float, part_id: int):
	var hx := ext.x * 0.5
	var hy := ext.y * 0.5
	var hz := ext.z * 0.5
	# Godot 4.7.2 ArrayMesh front faces use CW winding: (v2 - v0).cross(v1 - v0) aligns with outward normal.
	var faces := [
		[Vector3.UP,      [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)]],
		[Vector3.DOWN,    [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)]],
		[Vector3.FORWARD, [Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)]],
		[Vector3.BACK,    [Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)]],
		[Vector3.LEFT,    [Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz)]],
		[Vector3.RIGHT,   [Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)]],
	]
	for face in faces:
		var n: Vector3 = face[0]
		var q: Array = face[1]
		for idx in [0, 1, 2, 0, 2, 3]:
			geo.verts.append(center + q[idx])
			geo.norms.append(n)
			geo.colors.append(shade)
			geo.emissive.append(emissive)
			geo.parts.append(part_id)


func _build_geometry(arch: int) -> Dictionary:
	var geo := {"verts": PackedVector3Array(), "norms": PackedVector3Array(),
		"colors": PackedColorArray(), "emissive": PackedFloat32Array(), "parts": PackedInt32Array()}
	var dark := Color("46536b")
	var mid := Color("d6dfe8")
	var bright := Color("fff4b8")
	match arch:
		ARCH_KIOSK:
			# Base pedestal (part 0), torso/waist band (part 1), rotating enamel canopy (part 2)
			_add_box(geo, Vector3(0, 0.35, 0), Vector3(0.82, 0.70, 0.82), dark, 0.0, 0)
			_add_box(geo, Vector3(0, 1.05, 0), Vector3(0.76, 0.64, 0.76), mid, 0.15, 1)
			_add_box(geo, Vector3(0, 1.44, 0), Vector3(0.84, 0.14, 0.84), bright, 1.0, 1)
			_add_box(geo, Vector3(0, 1.76, 0), Vector3(1.24, 0.36, 1.24), mid, 0.1, 2)
		ARCH_DRONE:
			# Chassis core (part 0), left/right stabilizer wings (part 1 & 2), optic visor (part 3)
			_add_box(geo, Vector3(0, 1.38, 0), Vector3(0.95, 0.34, 0.62), dark, 0.0, 0)
			_add_box(geo, Vector3(-0.62, 1.50, 0), Vector3(0.32, 0.20, 0.98), mid, 0.25, 1)
			_add_box(geo, Vector3(0.62, 1.50, 0), Vector3(0.32, 0.20, 0.98), mid, 0.25, 2)
			_add_box(geo, Vector3(0, 1.42, 0.34), Vector3(0.56, 0.16, 0.08), bright, 1.0, 3)
		_:
			# Caster core (part 0), 3 orbiting signal spires (parts 1, 2, 3)
			_add_box(geo, Vector3(0, 1.02, 0), Vector3(0.72, 0.84, 0.72), dark, 0.1, 0)
			_add_box(geo, Vector3(0, 1.66, 0), Vector3(0.46, 0.44, 0.46), bright, 1.0, 0)
			_add_box(geo, Vector3(-0.52, 1.42, 0.18), Vector3(0.28, 0.76, 0.28), mid, 0.35, 1)
			_add_box(geo, Vector3(0.52, 1.42, 0.18), Vector3(0.28, 0.76, 0.28), mid, 0.35, 2)
			_add_box(geo, Vector3(0.0, 1.50, -0.52), Vector3(0.28, 0.82, 0.28), mid, 0.35, 3)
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
		ARCH_KIOSK:
			# Track 0: gentle rotating canopy; Track 1: heavy march gait; Track 2: telegraph lift & pulse.
			if part == 2:
				var spin := ang if track == 0 else (sin(ang) * 0.35 if track == 1 else ang * 2.0)
				var rot := Basis(Vector3.UP, spin)
				pos = Vector3(pos.x, 0, pos.z)
				pos = rot * pos + Vector3(0, v.y, 0)
				norm = rot * norm
			if track == 1:
				var bob := absf(sin(ang)) * 0.14
				var sway := sin(ang) * 0.08 * (v.y * 0.5)
				pos += Vector3(sway, bob, 0)
			elif track == 2:
				var pulse := 1.0 + 0.12 * sin(ang)
				pos = Vector3(pos.x * pulse, pos.y + 0.18 * maxf(0.0, sin(ang)), pos.z * pulse)
		ARCH_DRONE:
			# Track 0: hover bob; Track 1: forward pursuit bank & wing flutter; Track 2: weapon lock flare.
			var hover := sin(ang) * (0.12 if track == 0 else 0.18)
			var bank := sin(ang) * (0.06 if track == 0 else (0.22 if track == 1 else 0.10))
			if part == 1:
				pos.y += sin(ang * 2.0) * 0.08
			elif part == 2:
				pos.y -= sin(ang * 2.0) * 0.08
			var tilt := Basis(Vector3.FORWARD, bank)
			if track == 1:
				tilt = tilt * Basis(Vector3.RIGHT, 0.18)
			elif track == 2:
				var flare := 1.0 + 0.14 * maxf(0.0, sin(ang))
				pos.x *= flare
			var pivot := Vector3(0, 1.4, 0)
			pos = tilt * (pos - pivot) + pivot + Vector3(0, hover, 0)
			norm = tilt * norm
		_:
			# Caster: orbiting satellite spires + vertical pulse.
			if part >= 1:
				var speed := 1.0 if track == 0 else (2.0 if track == 1 else 3.0)
				var rot := Basis(Vector3.UP, ang * speed)
				var lift := sin(ang + float(part) * 2.094) * (0.14 if track != 2 else 0.28)
				var radial := 1.0 + (0.24 * maxf(0.0, sin(ang)) if track == 2 else 0.0)
				var local := Vector3(pos.x * radial, 0, pos.z * radial)
				pos = rot * local + Vector3(0, v.y + lift, 0)
				norm = rot * norm
			else:
				pos.y += sin(ang) * (0.08 if track == 0 else 0.16)
	return {"pos": pos, "norm": norm}
