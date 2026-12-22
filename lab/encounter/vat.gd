extends RefCounted
## DENSITY-2: Deterministic offline procedural VAT baker for all 6 Civic Seam
## mass-horde silhouettes aligned with docs/art/CHARACTER_DESIGN_BIBLE.md and
## docs/art/ART_DIRECTION.md (matte civic navy/charcoal/slate/brass hulls with
## rationed red/amber practicals, zero off-palette purple/magenta emissives,
## no required external assets, zero Skeleton3D/AnimationPlayer). The optional
## Tatami study supplies its own materials without changing the animation bake.

const VAT_FRAMES := 16
const VAT_TRACKS := 3 # 0 = idle/patrol, 1 = pursuit/hover or planted walk, 2 = one-shot attack clip
# Track 2 frames 0..11 build the anticipation, frame 12 is the strike that lands on the kernel hitTick,
# frames 13..15 recover. HordeMesh encodes clip progress so frame 12 is reached exactly at hitTick.
const CLIP_HIT_FRAME := 12
const CLIP_HIT_PROGRESS := float(CLIP_HIT_FRAME) / float(VAT_FRAMES - 1)

const ARCH_VENDOR := 0     # victorianVendor (bill clerk + ticket reel + release press)
const ARCH_DRONE := 1      # interceptorDrone (municipal surveillance twin-rotor drone)
const ARCH_CLOUD := 2      # fogAnalyticsCloud (overcast 6-pod vapour cluster + brass gimbal ring)
const ARCH_WARDEN := 3     # relayWarden (heavy civic enforcer + twin barricade shields)
const ARCH_INFORMANT := 4  # autonomousInformant (screen-headed fast pursuer + whip antenna)
const ARCH_WITCH := 5      # sutroSignalWitch (cloaked caster + red-and-white Sutro lattice mast)
const ARCH_COUNT := 6
const LOD_TIERS := 3 # 0 = near (all detail), 1 = mid (silhouette and paint breakup), 2 = far (silhouette masses)

# Metres travelled per full two-step walk cycle. Walkers advance their gait phase by distance / stride so
# planted feet do not skate at kernel speed (Vendor and Warden 2.0 m/s, Informant 3.3 m/s).
const GAIT_STRIDE := [0.8, 0.0, 0.0, 1.1, 1.4, 0.0]
const GAIT_ARCHES := [0, 3, 4]
# Wide parts are pulled in toward the kernel's 1 m enemy separation (see docs/art/ENEMY_SILHOUETTES.md).
const DRONE_NACELLE := 0.60
const WARDEN_SHIELD := 0.48

# Backward-compatible aliases used by tests.
const ARCH_KIOSK := ARCH_VENDOR
const ARCH_CASTER := ARCH_WITCH

# Study registration: U offset, V offset, metres per tile in the rest pose.
const TATAMI_UV := {
	ARCH_VENDOR: Vector3(0.25, 0.21, 0.56),
	ARCH_DRONE: Vector3(0.5, 0.5, 0.60),
	ARCH_CLOUD: Vector3(0.651, 0.393, 0.34),
	ARCH_WARDEN: Vector3(0.75, 0.62, 0.68),
	ARCH_INFORMANT: Vector3(0.75, 0.75, 0.39),
	ARCH_WITCH: Vector3(0.5, 0.5, 0.51),
}

const KIND_TO_ARCH := {
	"victorianVendor": ARCH_VENDOR,
	"interceptorDrone": ARCH_DRONE,
	"fogAnalyticsCloud": ARCH_CLOUD,
	"relayWarden": ARCH_WARDEN,
	"autonomousInformant": ARCH_INFORMANT,
	"sutroSignalWitch": ARCH_WITCH,
}

# Neutral instance multiplier so baked per-part linear vertex colors stay 100% faithful.
const KIND_TINT := {
	"victorianVendor": Color.WHITE,
	"interceptorDrone": Color.WHITE,
	"fogAnalyticsCloud": Color.WHITE,
	"relayWarden": Color.WHITE,
	"autonomousInformant": Color.WHITE,
	"sutroSignalWitch": Color.WHITE,
}

# Civic Seam palette shared with docs/art/CHARACTER_DESIGN_BIBLE.md & lab/corridor/parts.gd.
const PALETTE := {
	"receipt": "db8d78",
	"ink": "141a22", "navy": "26323f", "steel": "3a4754", "slate": "55626e", "fog": "8f9aa0",
	"char": "34373a", "bone": "cfc5ae", "stone": "a89f8c", "maroon": "6e2a2c", "teal": "3c6663",
	"brass": "a68449", "gold": "d29a37", "white": "d9d6cc", "red": "a83d39",
	# Emissive practical roles only (marked with emissive = 1.0 in UV2.y).
	"g_red": "ff4a44", "g_amber": "ffb648", "g_cyan": "45d8e6", "g_gold": "ffd070",
}

var meshes: Array[ArrayMesh] = []
var distant_vendor: ArrayMesh
var _distant_vendor_triangles := 0
# Prefix levels of each baked mesh. They share its vertex order, UV2 indices and VAT texture.
var lod_mid: Array[ArrayMesh] = []
var lod_far: Array[ArrayMesh] = []
var _lod_triangles: Array = []
var pos_textures: Array[ImageTexture] = []
var norm_textures: Array[ImageTexture] = []
var materials: Array[ShaderMaterial] = []
var _vertex_counts: Array[int] = []
var _digest := ""


func _init(vendor_skin: Dictionary = {}):
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	var shader: Shader = preload("res://vat.gdshader")
	for arch in ARCH_COUNT:
		var geo := _build_geometry(arch, vendor_skin)
		var mesh := _commit_mesh(geo)
		lod_far.append(_commit_mesh(geo, geo.tiers[0]))
		lod_mid.append(_commit_mesh(geo, geo.tiers[1]))
		_lod_triangles.append([geo.verts.size() / 3, geo.tiers[1] / 3, geo.tiers[0] / 3])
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
		mat.set_shader_parameter("tatami_enabled", false)
		meshes.append(mesh)
		pos_textures.append(baked.pos_tex)
		norm_textures.append(baked.norm_tex)
		materials.append(mat)
		_vertex_counts.append(geo.verts.size())
	_digest = hasher.finish().hex_encode()


# All chunks for this kind already reference the same VAT shader material.
func set_tatami(kind: String, surface: StandardMaterial3D, enabled: bool) -> void:
	var arch := archetype_for(kind)
	if arch < 0:
		return
	var mat := materials[arch]
	var ready := (enabled and surface != null and surface.albedo_texture != null
		and surface.normal_texture != null and surface.roughness_texture != null and surface.ao_texture != null)
	if ready:
		mat.set_shader_parameter("tatami_albedo", surface.albedo_texture)
		mat.set_shader_parameter("tatami_normal", surface.normal_texture)
		mat.set_shader_parameter("tatami_roughness", surface.roughness_texture)
		mat.set_shader_parameter("tatami_ao", surface.ao_texture)
		mat.set_shader_parameter("tatami_metallic", surface.metallic)
		mat.set_shader_parameter("tatami_normal_scale", surface.normal_scale)
		mat.set_shader_parameter("tatami_roughness_scale", surface.roughness)
	mat.set_shader_parameter("tatami_enabled", ready)


func set_flags(reduced: bool, high_contrast: bool, neon_boost := 0.0):
	for mat in materials:
		mat.set_shader_parameter("reduced_motion", reduced)
		mat.set_shader_parameter("high_contrast", high_contrast)
		mat.set_shader_parameter("neon_boost", neon_boost)


func set_time(vat_time: float):
	for mat in materials:
		mat.set_shader_parameter("vat_time", vat_time)


# Tier 1 of a trimmed SDK vendor is its stock body, which drops only the optional trim.
func tier_mesh(arch: int, tier: int) -> ArrayMesh:
	if tier <= 0:
		return meshes[arch]
	if tier == 1:
		return distant_vendor if arch == ARCH_VENDOR and distant_vendor else lod_mid[arch]
	return lod_far[arch]


func tier_triangles(arch: int, tier: int) -> int:
	return _distant_vendor_triangles if tier == 1 and arch == ARCH_VENDOR and distant_vendor else _lod_triangles[arch][clampi(tier, 0, 2)]


func vat_digest() -> String:
	return _digest


func vat_summary() -> Dictionary:
	return {
		"archetypes": ARCH_COUNT,
		"frames": VAT_FRAMES,
		"tracks": VAT_TRACKS,
		"vertex_counts": _vertex_counts.duplicate(),
		"lod_triangles": _lod_triangles.duplicate(true),
		"digest": _digest,
	}


static func archetype_for(kind: String) -> int:
	return KIND_TO_ARCH.get(kind, -1)


static func tint_for(kind: String) -> Color:
	return KIND_TINT.get(kind, Color.WHITE)


static func _newell(points: Array) -> Vector3:
	var n := Vector3.ZERO
	var count := points.size()
	for k in count:
		var a: Vector3 = points[k]
		var b: Vector3 = points[(k + 1) % count]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n


static func _mean(points: Array) -> Vector3:
	var s := Vector3.ZERO
	for p: Vector3 in points:
		s += p
	return s / float(points.size())


# Match the material study by part and paint role before vertex colors are quantized.
static func _tatami_face(arch: int, role: String, part_id: int) -> bool:
	match arch:
		ARCH_VENDOR:
			return part_id == 3 and role == "bone"
		ARCH_DRONE:
			return role == "bone"
		ARCH_CLOUD:
			return role == "fog"
		ARCH_WARDEN:
			return role == "navy" and part_id in [0, 3, 4]
		ARCH_INFORMANT:
			return part_id == 0 and role in ["navy", "steel"]
		ARCH_WITCH:
			return role == "char"
	return false


# Project before deformation. Use the polygon normal so both triangles of a
# 45-degree bevel agree on the projection even when the dominant axes nearly tie.
static func _tatami_uv(arch: int, v: Vector3, n: Vector3) -> Vector2:
	var axis := n.abs().max_axis_index()
	var p: Vector2
	if arch == ARCH_VENDOR:
		# Keep one stripe phase across the six folds of the receipt.
		p = Vector2(v.x, -v.y if axis == Vector3.AXIS_Z else v.z)
	elif axis == Vector3.AXIS_Y:
		if arch == ARCH_DRONE:
			# Register a single access panel to the cowl's footprint.
			return Vector2(v.x / 0.462, (v.z - 0.014) / 0.578) + Vector2(0.5, 0.5)
		p = Vector2(v.x, signf(n.y) * v.z)
	elif axis == Vector3.AXIS_X:
		p = Vector2(-signf(n.x) * v.z, -v.y)
	else:
		p = Vector2(signf(n.z) * v.x, -v.y)
	var tile: Vector3 = TATAMI_UV[arch]
	return p / tile.z + Vector2(tile.x, tile.y)


# Emit a convex collection of polygon faces oriented away from their shared centroid
# with Godot 4.7.2 CW outward front-face winding.
# Packed once at rest in the spare UV channel. The first component is
# roughness, the second metallic. Keep UV2 and CUSTOM0 for animation and
# optional study surfaces. Lamp colours remain independent of wear.
func _finish(role: String, arch: int) -> Vector2:
	match role:
		"brass","gold": return Vector2(0.34,0.65)
		"steel","slate": return Vector2(0.42,0.42)
		"fog","receipt": return Vector2(0.93,0.0)
		"char","navy","teal":
			if arch in [ARCH_WITCH,ARCH_VENDOR]:
				return Vector2(0.83,0.0)
			return Vector2(0.39,0.19)
		"bone","white":
			return Vector2(0.88,0.0) if arch==ARCH_VENDOR else Vector2(0.35,0.16)
		"ink": return Vector2(0.74,0.0)
		_: return Vector2(0.76,0.0)

func _emit_convex(geo: Dictionary, polys: Array, role: String, part_id: int, coat := true):
	var centre := Vector3.ZERO
	var pcount := 0
	for poly: Array in polys:
		for p: Vector3 in poly:
			centre += p
			pcount += 1
	if pcount == 0:
		return
	centre /= float(pcount)
	var lin := Color(PALETTE[role]).srgb_to_linear()
	var em := 1.0 if role.begins_with("g_") else 0.0
	var coated := coat and _tatami_face(geo.arch, role, part_id)
	var finish := _finish(role,geo.arch)
	for poly_raw: Array in polys:
		var poly := poly_raw.duplicate()
		var n := _newell(poly)
		if n.length_squared() < 1e-10:
			continue
		if n.dot(_mean(poly) - centre) < 0.0:
			poly.reverse()
			n = -n
		n = n.normalized()
		# Counter-clockwise poly from outside -> emit [p0, p_{k+1}, p_k] for CW outward front face.
		for k in range(1, poly.size() - 1):
			for v: Vector3 in [poly[0], poly[k + 1], poly[k]]:
				geo.verts.append(v)
				geo.norms.append(n)
				# Subtle value falloff under panels. Preserve signal colors and exact
				# SDK palette swatches on the Vendor before customization.
				var value := lin
				var wear := 0.0
				if em == 0.0 and geo.arch != ARCH_VENDOR:
					var rise := v.y-centre.y
					value = value.darkened(clampf(-rise*1.22,0.0,0.48))
					# A worn enamel edge at the top of each plate. Preserve
					# fabric and paper, even on the overriding SDK skins.
					if finish.y>0.0 and rise>0.0:
						wear = clampf(rise*0.54+0.12*n.y,0.0,0.27)
						value = value.lerp(Color(0.24,0.27,0.29),wear)
				geo.colors.append(value)
				geo.finish.append(finish+Vector2(wear*0.28,0.0))
				geo.emissive.append(em)
				geo.parts.append(part_id)
				var uv := _tatami_uv(geo.arch, v, n) if coated else Vector2.ZERO
				geo.tatami.append(uv.x)
				geo.tatami.append(uv.y)
				geo.tatami.append(float(coated))


func _add_box(geo: Dictionary, center: Vector3, ext: Vector3, role: String, part_id: int,
		pitch := 0.0, yaw := 0.0, roll := 0.0):
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var h := ext * 0.5
	var p := []
	for v: Vector3 in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
			Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + rot * (v * h))
	var polys := []
	for q: Array in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [0, 4, 7, 3]]:
		polys.append([p[q[0]], p[q[1]], p[q[2]], p[q[3]]])
	_emit_convex(geo, polys, role, part_id)


# Civic Seam beveled octagonal prism (matches lab/corridor/parts.gd prism).
func _add_prism(geo: Dictionary, center: Vector3, ext: Vector3, role: String, part_id: int,
		taper := 1.0, bevel := 0.5, pitch := 0.0, yaw := 0.0, cap_top := true, cap_bot := true):
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var h := Vector3(0.0, ext.y * 0.5, 0.0)
	var ring := [Vector2(1, bevel), Vector2(bevel, 1), Vector2(-bevel, 1), Vector2(-1, bevel),
		Vector2(-1, -bevel), Vector2(-bevel, -1), Vector2(bevel, -1), Vector2(1, -bevel)]
	var lo := []
	var hi := []
	for r: Vector2 in ring:
		lo.append(center + rot * (Vector3(r.x * ext.x * 0.5, 0.0, r.y * ext.z * 0.5) - h))
		hi.append(center + rot * (Vector3(r.x * ext.x * 0.5 * taper, 0.0, r.y * ext.z * 0.5 * taper) + h))
	var polys := []
	for i in 8:
		var j := (i + 1) % 8
		polys.append([lo[j], lo[i], hi[i], hi[j]])
	if cap_top:
		polys.append(hi)
	if cap_bot:
		polys.append(lo)
	_emit_convex(geo, polys, role, part_id)


# Faceted tapered tube from a to b.
func _add_frustum(geo: Dictionary, a: Vector3, b: Vector3, r0: float, r1: float, role: String,
		part_id: int, sides := 6, cap := true, coat := true):
	var axis := (b - a).normalized()
	var ref := Vector3(0, 0, 1)
	if absf(axis.dot(ref)) > 0.95:
		ref = Vector3(1, 0, 0)
	var u := axis.cross(ref).normalized()
	var w := axis.cross(u).normalized()
	var lo := []
	var hi := []
	for i in sides:
		var turn := float(i) * TAU / float(sides)
		var spoke := u * cos(turn) + w * sin(turn)
		lo.append(a + spoke * r0)
		hi.append(b + spoke * r1)
	var polys := []
	for i in sides:
		var j := (i + 1) % sides
		polys.append([lo[i], lo[j], hi[j], hi[i]])
	if cap:
		if r1 > 1e-5:
			polys.append(hi)
		if r0 > 1e-5:
			var under := lo.duplicate()
			under.reverse()
			polys.append(under)
	_emit_convex(geo, polys, role, part_id, coat)


# Each cloud lobe is one rounded 28-triangle shell. The two seven-sided
# latitude rings keep the same per-pod budget as the old straight-sided pods.
func _vapour(geo: Dictionary, p: Vector3, radius: float, part: int):
	var top := p+Vector3.UP*radius*0.92
	var swirl := Vector3(-p.z,0,p.x).normalized()*radius
	var base := p-Vector3.UP*radius*0.83+swirl*0.43
	var faces := []
	for i in 7:
		var ah := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/7.0)*radius
		var a := ah
		var bh := Vector3.RIGHT.rotated(Vector3.UP,TAU*((i+1)%7)/7.0)*radius
		var b := bh
		var low := p-Vector3.UP*radius*0.32+swirl*0.31
		var high := p+Vector3.UP*radius*0.494
		a += swirl*swirl.dot(a)*(0.43/(radius*radius))
		b += swirl*swirl.dot(b)*(0.43/(radius*radius))
		faces.append([base,low+a,low+b])
		faces.append([low+a,low+b,high+bh*0.847,high+ah*0.847])
		faces.append([top,high+ah*0.847,high+bh*0.847])
	# Diffuse the light around each bank while keeping the tangent-free
	# projection and the original cap normals on the study atlas.
	var start: int = geo.verts.size()
	_emit_convex(geo,faces,"fog",part)
	for i in range(start,geo.verts.size()):
		var n: Vector3 = geo.norms[i]
		var radial: Vector3 = (geo.verts[i]-p).normalized()
		if n.y<0.85:
			geo.norms[i] = n.lerp(radial,0.78).normalized()

# Thin extruded panel (ticket folds, cloak hems).
func _add_panel(geo: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, role: String,
		part_id: int, thickness := 0.02, coat := true):
	var n := (b - a).cross(d - a).normalized() * thickness
	var polys := [
		[a, b, c, d],
		[d + n, c + n, b + n, a + n],
		[b, a, a + n, b + n],
		[c, b, b + n, c + n],
		[d, c, c + n, d + n],
		[a, d, d + n, a + n],
	]
	_emit_convex(geo, polys, role, part_id, coat)


# Articulated Civic Seam walker legs (part 1 = left -X, part 2 = right +X). Forward is +Z.
func _add_legs(geo: Dictionary, hip: Vector3, knee: Vector3, foot_z: float, thick: float,
		upper_role: String, foot_w := 0.14):
	for idx in 2:
		var sx := -1.0 if idx == 0 else 1.0
		var pid := 1 + idx
		var m := Vector3(sx, 1.0, 1.0)
		var h := hip * m
		var k := knee * m
		var f := Vector3(knee.x * sx, 0.05, foot_z)
		_add_frustum(geo, h, k, thick, thick * 0.82, upper_role, pid, 5, false)
		_add_box(geo, k, Vector3(thick * 1.9, thick * 1.7, thick * 1.9), "brass", pid)
		_add_frustum(geo, k, f, thick * 0.72, thick * 0.56, "steel", pid, 5, false)
		_add_box(geo, Vector3(knee.x * sx, 0.035, foot_z + foot_w * 0.35),
			Vector3(foot_w, 0.07, foot_w * 1.9), "ink", pid)


# The stock walker stays intact. Only opaque paint and new trim change.
# Keep lamp vertices, press, stride, UV2 indices and part IDs identical.
func _finish_vendor(geo: Dictionary, skin: Dictionary):
	var paint: Dictionary = {
		"harbor": {"slate":"274658", "teal":"417d8e", "maroon":"315f73", "bone":"dfc99b"},
		"moss": {"slate":"324337", "teal":"808148", "maroon":"596534", "bone":"e7d4a3"},
		"slate": {"slate":"34475a", "teal":"5c7887", "maroon":"3a4a5a", "bone":"c4cdd0"},
	}[skin.palette]
	var colors := {}
	for token in paint:
		colors[Color(PALETTE[token]).srgb_to_linear()] = Color(paint[token]).srgb_to_linear()
	for i in geo.colors.size():
		if geo.emissive[i] == 0.0:
			geo.colors[i] = colors.get(geo.colors[i], geo.colors[i])
	if skin.shape == "standard":
		return
	# The two levels share an exact vertex prefix and a single animation texture.
	distant_vendor = _commit_mesh(geo)
	_distant_vendor_triangles = geo.verts.size() / 3
	if skin.shape == "guard":
		for side in [-1.0, 1.0]:
			_add_box(geo, Vector3(0.43 * side, 0.87, 0), Vector3(0.085, 0.56, 0.58), "navy", 0)
			_add_box(geo, Vector3(0.43 * side, 1.12, 0), Vector3(0.11, 0.07, 0.60), "brass", 0)
			_add_box(geo, Vector3(0.43 * side, 0.69, 0), Vector3(0.09, 0.045, 0.59), "gold", 0)
		_add_box(geo, Vector3(0, 1.35, 0), Vector3(0.64, 0.04, 0.42), "brass", 0)
		_add_box(geo, Vector3(0, 1.39, 0), Vector3(0.44, 0.045, 0.25), "navy", 0)
	else:
		for side in [-1.0, 1.0]:
			_add_prism(geo, Vector3(0.35 * side, 1.30, -0.04), Vector3(0.13,0.28,0.24), "steel", 0, 0.65)
			_add_box(geo, Vector3(0.35 * side, 1.45, -0.04), Vector3(0.09,0.04,0.14), "gold", 0)


# LOD tiers are vertex prefixes of one baked mesh, so every level samples the same VAT rows.
# Emit far-silhouette masses first, then mid detail, then near detail.
func _tier(geo: Dictionary):
	geo.tiers.append(geo.verts.size())


func _build_geometry(arch: int, vendor_skin: Dictionary) -> Dictionary:
	var geo := {"verts": PackedVector3Array(), "norms": PackedVector3Array(),
		"arch": arch, "tatami": PackedFloat32Array(), "tiers": [],
		"colors": PackedColorArray(), "finish": PackedVector2Array(), "emissive": PackedFloat32Array(), "parts": PackedInt32Array()}
	# All encounter archetypes face +Z toward the player (matching HordeMesh yaw = atan2(dx, dz)).
	match arch:
		ARCH_VENDOR:
			# Walking permit clerk. A dark bowler sits in front of an oversized spool.
			# Part 3 carries a six-fold ticket down the left shoulder. Part 4 is the
			# brass hand press that advances on the current disk release.
			_add_prism(geo,Vector3(0,0.69,0),Vector3(0.72,0.57,0.55),"teal",0,0.69)
			_add_prism(geo,Vector3(0,1.14,0.019),Vector3(0.53,0.48,0.40),"teal",0,1.38)
			_add_frustum(geo,Vector3(0,1.34,0.12),Vector3(0,1.59,0.134),0.147,0.173,"stone",0,6)
			_add_frustum(geo,Vector3(0,1.60,0.13),Vector3(0,1.747,0.13),0.195,0.153,"navy",0,8)
			_add_frustum(geo,Vector3(-0.548,1.63,-0.303),Vector3(0.166,1.63,-0.303),0.28,0.28,"receipt",0,10)
			_add_legs(geo,Vector3(0.17,0.49,0),Vector3(0.181,0.26,0.053),0.01,0.10,"ink",0.18)
			_add_frustum(geo,Vector3(0.317,1.34,0.038),Vector3(0.425,0.837,0.15),0.146,0.092,"navy",5,6)
			_add_box(geo,Vector3(0.421,0.831,0.22),Vector3(0.221,0.205,0.279),"brass",4)
			_add_box(geo,Vector3(0,1.519,0.288),Vector3(0.205,0.042,0.039),"g_amber",0)
			# Exchange trim behind the paper for the whole folded strip in the
			# far tier without increasing any triangle or animation budget.
			# The loose end is wide enough to read from overhead even in a dense crowd.
			var strip := [Vector3(-0.353,1.87,-0.38),Vector3(-0.353,1.913,-0.213),
				Vector3(-0.353,1.82,-0.043),Vector3(-0.474,1.542,0.153),
				Vector3(-0.609,1.339,-0.118),Vector3(-0.626,1.057,0.227),Vector3(-0.602,0.803,0.094)]
			var edge := Vector3(0.094,0,0)
			for i in 6:
				var a: Vector3 = strip[i]
				var b: Vector3 = strip[i+1]
				var top := edge*(1.0+0.158*maxi(0,i-1))
				var bottom := edge*(1.0+0.158*i)
				_add_panel(geo,a-top,a+top,b+bottom,b-bottom,"bone",3,0.017)
			_tier(geo)
			_add_frustum(geo,Vector3(0,1.566,0.13),Vector3(0,1.603,0.13),0.271,0.25,"ink",0,8)
			_add_box(geo,Vector3(-0.055,1.224,-0.289),Vector3(0.45,0.65,0.275),"char",0)
			_add_box(geo,Vector3(0.421,0.864,0.362),Vector3(0.194,0.109,0.045),"g_red",4,-0.38)
			_add_frustum(geo,Vector3(-0.317,1.34,0.038),Vector3(-0.425,0.837,0.15),0.146,0.092,"navy",0,6)
			for side in [-1.0,1.0]:
				var x: float = -0.182 + side*0.365
				_add_frustum(geo,Vector3(x-0.017,1.63,-0.303),Vector3(x+0.017,1.63,-0.303),0.313,0.313,"brass",0,8)
				_add_box(geo,Vector3(0.097*side,1.235,0.26),Vector3(0.086,0.298,0.031),"slate",0,-0.14,0,-side*0.54)
			_tier(geo)
			_add_frustum(geo,Vector3(-0.593,1.63,-0.303),Vector3(0.23,1.63,-0.303),0.087,0.087,"ink",0,6)
			_add_box(geo,Vector3(-0.425,0.77,0.158),Vector3(0.171,0.167,0.172),"stone",0)
			for i in 2:
				_add_box(geo,Vector3(0,0.852+0.098*i,0.236),Vector3(0.038,0.04,0.05),"gold",0)
				_add_box(geo,Vector3(-0.353,1.932-i*0.017,-0.215+i*0.048),Vector3(0.154,0.017,0.027),"maroon",3)
			if vendor_skin:
				_finish_vendor(geo,vendor_skin)

		ARCH_DRONE:
			# High twin-rotor scout with a slung gimbal. Recessed cowl and swept
			# outrigger arms keep negative space between body and blades.
			_add_prism(geo,Vector3(0,1.932,0),Vector3(0.579,0.26,0.766),"navy",0,0.85,0.48)
			_add_box(geo,Vector3(0,2.071,0.014),Vector3(0.462,0.049,0.578),"bone",0)
			_add_frustum(geo,Vector3(0,1.914,0.248),Vector3(0,1.9,0.493),0.143,0.136,"ink",0,8)
			_add_frustum(geo,Vector3(0,1.9,0.489),Vector3(0,1.915,0.61),0.113,0.082,"g_red",0,6)
			for i in 2:
				var sx := -1.0 if i == 0 else 1.0
				var center := Vector3(DRONE_NACELLE * sx,2.216,0)
				_add_box(geo,Vector3(0.414*sx,2.03,0),Vector3(0.48,0.107,0.161),"steel",i+1,0,0,0.302*sx)
				_add_frustum(geo,center-Vector3.UP*0.182,center,0.094,0.124,"ink",i+1,6)
				_add_box(geo,center,Vector3(0.966,0.06,0.148),"fog",3,0,0.60*sx)
				_add_box(geo,center,Vector3(0.151,0.06,0.934),"steel",3,0,0.60*sx)
			_add_box(geo,Vector3(0,1.991,-0.418),Vector3(0.242,0.126,0.281),"steel",0,0.54)
			_tier(geo)
			_add_box(geo,Vector3(0,1.858,0.187),Vector3(0.194,0.167,0.192),"steel",0)
			_add_box(geo,Vector3(0,1.99,0.365),Vector3(0.29,0.054,0.022),"g_red",0)
			for sx in [-1.0,1.0]:
				var pid := 1 if sx < 0.0 else 2
				_add_box(geo,Vector3(DRONE_NACELLE*sx,2.067,0.08),Vector3(0.125,0.04,0.039),"g_red",pid)
			_tier(geo)
			for sx in [-1.0,1.0]:
				_add_box(geo,Vector3(0.201*sx,1.865,-0.125),Vector3(0.052,0.163,0.386),"steel",0,0,0,sx*0.2)
				_add_box(geo,Vector3(DRONE_NACELLE*sx,2.25,0),Vector3(0.141,0.067,0.117),"brass",3)

		ARCH_CLOUD:
			# Six independent banks of fog round an open gimbal and a bell weight.
			_add_prism(geo,Vector3(0,1.442,0),Vector3(0.598,0.594,0.57),"teal",0,1.19)
			_add_frustum(geo,Vector3(0,1.521,0.241),Vector3(0,1.659,0.43),0.274,0.259,"ink",0,8)
			_add_frustum(geo,Vector3(0,1.654,0.426),Vector3(0,1.715,0.486),0.169,0.152,"g_amber",0,6)
			_add_frustum(geo,Vector3(0,0.355,0),Vector3(0,0.68,0),0.134,0.09,"brass",0,6)
			var pod_sizes := [0.451,0.464,0.57,0.553,0.469,0.591]
			for i in 6:
				var s: float = pod_sizes[i]
				var angle := float(i)*TAU/6.0+0.21
				var orbit := 0.488 if i==0 else 0.646
				var p := Vector3(orbit*cos(angle),1.242 if i==0 else 1.11+0.101*float(i%2),orbit*sin(angle))
				_vapour(geo,p,s*0.572,2+(i%3))
			_add_frustum(geo,Vector3(0,1.594,0),Vector3(0,1.975,0),0.105,0.059,"steel",0,6)
			_add_box(geo,Vector3(0,1.975,0),Vector3(0.132,0.093,0.132),"g_red",0)
			_tier(geo)
			for i in 8:
				var a0 := float(i)*TAU/8
				var a1 := float(i+1)*TAU/8
				_add_frustum(geo,Vector3(0.445*cos(a0),1.06,0.445*sin(a0)),
					Vector3(0.445*cos(a1),1.06,0.445*sin(a1)),0.043,0.043,"brass",1,4,false)
			for i in 3:
				var angle := float(i)*TAU/3.0+0.5
				var p := Vector3(0.335*cos(angle),1.08,0.335*sin(angle))
				_add_frustum(geo,p,Vector3(0,0.62,0),0.023,0.014,"ink",0,4,false)
			_add_prism(geo,Vector3(0,1.772,0),Vector3(0.696,0.173,0.704),"steel",0,0.59)
			_tier(geo)
			for i in 3:
				var angle := float(i)*TAU/3.0
				var p := Vector3(0.284*cos(angle),0.97,0.284*sin(angle))
				_add_frustum(geo,p,Vector3(p.x*1.25,0.827,p.z*1.25),0.042,0.055,"slate",0,4)
				_add_box(geo,Vector3(0.45*cos(angle),1.06,0.45*sin(angle)),
					Vector3(0.052,0.105,0.064),"steel",1,0.0,-angle)

		ARCH_WARDEN:
			# Broad asymmetric frontal shield, heavy shoulder plates and an exposed
			# free hand. The off-hand fist swings separately during the slam.
			_add_prism(geo,Vector3(0,1.117,0),Vector3(0.65,0.818,0.512),"navy",0,1.17)
			_add_prism(geo,Vector3(0,1.707,0.068),Vector3(0.461,0.431,0.475),"steel",0,0.79)
			_add_box(geo,Vector3(0,1.743,0.287),Vector3(0.417,0.094,0.058),"g_red",0,-0.23)
			_add_legs(geo,Vector3(0.208,0.74,0),Vector3(0.224,0.398,0.082),0.012,0.132,"char",0.238)
			_add_box(geo,Vector3(0.618,1.044,0.572),Vector3(0.707,1.296,0.19),"navy",4,0.0,0.318)
			_add_frustum(geo,Vector3(0.41,1.391,0.02),Vector3(0.593,1.056,0.531),0.153,0.132,"steel",5,5,false)
			_add_box(geo,Vector3(-0.586,1.007,0.229),Vector3(0.295,0.469,0.331),"navy",3,-0.50,0,-0.25)
			_add_box(geo,Vector3(0,1.264,-0.278),Vector3(0.522,0.709,0.22),"char",0)
			for side in [-1.0,1.0]:
				_add_prism(geo,Vector3(side*0.46,1.427,0.007),Vector3(0.503,0.448,0.59),"slate",0,0.49,0.49,-0.08)
			_tier(geo)
			_add_box(geo,Vector3(-0.51,1.213,0.084),Vector3(0.213,0.439,0.249),"steel",3,-0.28,0,-0.117)
			_add_box(geo,Vector3(-0.652,0.797,0.368),Vector3(0.252,0.261,0.297),"ink",3,-0.45)
			_add_box(geo,Vector3(0,1.654,-0.307),Vector3(0.137,0.069,0.131),"g_cyan",0)
			_add_box(geo,Vector3(0,1.337,0.258),Vector3(0.16,0.105,0.062),"g_cyan",0)
			_add_box(geo,Vector3(0.65,1.37,0.687),Vector3(0.54,0.215,0.07),"steel",4,0.0,0.318)
			_add_box(geo,Vector3(0.659,1.37,0.729),Vector3(0.394,0.094,0.042),"g_amber",4,0.0,0.318)
			for h in [0.421,1.667]:
				_add_box(geo,Vector3(0.618,h,0.572),Vector3(0.739,0.092,0.223),"brass",4,0.0,0.318)
			_tier(geo)
			for x in [-0.165,0.0,0.165]:
				_add_box(geo,Vector3(0.651+x,1.01,0.673-0.329*x),Vector3(0.106,0.223,0.041),"gold",4,0.0,0.318,-0.45)
			for side in [-1.0,1.0]:
				_add_box(geo,Vector3(0.184*side,1.16,-0.396),Vector3(0.051,0.559,0.038),"brass",0)


		ARCH_INFORMANT:
			# Forward-pitched inspection head. A horizontal slot and trailing antenna
			# break up the body from above while the narrow legs scuttle forward.
			# Keep the cowl lip registered to the study UVs. Widen the battery
			# end only, then carry the scanner and brass reveals around the flare.
			const BASE := 1.286
			_add_prism(geo,Vector3(0,1.063,0.06),Vector3(0.608*BASE,0.552,0.558*BASE),"navy",0,0.974/BASE,0.643,0.208)
			_add_box(geo,Vector3(0,1.164,0.389),Vector3(0.671,0.211,0.118),"ink",0,0.208)
			_add_box(geo,Vector3(0.131,1.17,0.457),Vector3(0.271,0.122,0.046),"g_red",0,0.08)
			_add_frustum(geo,Vector3(0.076,1.23,-0.123),Vector3(0.24,1.971,-0.496),0.043,0.029,"brass",3,4)
			_add_box(geo,Vector3(0.24,1.986,-0.496),Vector3(0.151,0.124,0.151),"g_red",3)
			_add_legs(geo,Vector3(0.179,0.93,-0.037),Vector3(0.208,0.438,-0.113),0.084,0.104,"navy",0.207)
			_tier(geo)
			_add_prism(geo,Vector3(0,1.246,-0.074),Vector3(0.573,0.218,0.422),"steel",0,0.721,0.622,0.208)
			_add_prism(geo,Vector3(0,0.822,0.013),Vector3(0.611,0.311,0.57),"bone",0,1.226,0.536,0.208)
			for side in [-1.0,1.0]:
				_add_box(geo,Vector3(0.344*side,1.056,0.05),Vector3(0.033,0.107,0.449),"gold",0,0.208)
			_tier(geo)
			_add_frustum(geo,Vector3(0,0.866,0.276),Vector3(0,0.84,0.374),0.065,0.056,"steel",0,5,true,false)
			for side in [-1.0,1.0]:
				_add_box(geo,Vector3(0.315*side,1.227,0.08),Vector3(0.016,0.045,0.188),"ink",0,0.208)

		_:
			# ARCH_WITCH (sutroSignalWitch): tallest ranged silhouette on the street (2.48 m).
			# Charcoal cloaked cone, tattered hem, red signal sash, hooded head with amber eye,
			# iconic red-and-white Sutro Tower lattice mast with twin arms & red aviation beacons,
			# plus shoulder-mounted bone dish (ZERO off-palette violet robe).
			_add_prism(geo, Vector3(0, 0.62, 0), Vector3(0.819, 1.04, 0.733), "char", 0, 0.38, 0.45)
			_add_prism(geo, Vector3(0, 1.18, 0), Vector3(0.671, 0.233, 0.515), "navy", 0, 0.8, 0.45)
			_add_prism(geo, Vector3(0, 1.38, -0.02), Vector3(0.403, 0.355, 0.42), "char", 0, 0.7, 0.5)
			# A light enamel dish held to one side points at the committed line.
			_add_frustum(geo,Vector3(0.166,1.216,0.045),Vector3(0.632,1.232,0.166),0.135,0.091,"ink",5,5)
			_add_frustum(geo,Vector3(0.63,1.232,0.135),Vector3(0.668,1.349,0.301),0.139,0.419,"bone",4,8)
			_add_frustum(geo,Vector3(0.668,1.349,0.276),Vector3(0.711,1.513,0.523),0.12,0.052,"g_amber",4,5)
			_add_frustum(geo,Vector3(-0.205,1.247,0.019),Vector3(-0.508,0.697,0.079),0.151,0.115,"navy",0,6)
			var bays := 4
			for b_idx in bays:
				var t0 := float(b_idx) / float(bays)
				var t1 := float(b_idx + 1) / float(bays)
				var y0 := lerpf(1.26, 2.42, t0)
				var y1 := lerpf(1.26, 2.42, t1)
				var r0 := lerpf(0.095, 0.034, t0)
				var r1 := lerpf(0.095, 0.034, t1)
				var col := "white" if (b_idx % 2 == 1) else "red"
				_add_frustum(geo, Vector3(0, y0, -0.22 - t0 * 0.05), Vector3(0, y1, -0.22 - t1 * 0.05), r0, r1, col, 3, 4)
			_add_box(geo, Vector3(0, 2.46, -0.27), Vector3(0.096, 0.095, 0.096), "g_red", 3)
			for sx in [-1.0, 1.0]:
				_add_frustum(geo, Vector3(0.0, 1.54, -0.23), Vector3(0.299 * sx, 1.86, -0.25), 0.071, 0.061, "red", 3, 4)
				_add_frustum(geo, Vector3(0.299 * sx, 1.86, -0.25), Vector3(0.537 * sx, 2.165, -0.26), 0.061, 0.044, "white", 3, 4)
				_add_box(geo, Vector3(0.537 * sx, 2.178, -0.26), Vector3(0.103, 0.105, 0.103), "g_red", 3)
			_tier(geo)
			_add_frustum(geo, Vector3(0, 0.02, 0), Vector3(0, 0.16, 0), 0.12, 0.18, "ink", 0, 6)
			_add_box(geo, Vector3(0, 0.942, 0.23), Vector3(0.104, 0.482, 0.042), "red", 0, -0.213)          # signal sash
			_add_prism(geo, Vector3(0, 1.621, -0.019), Vector3(0.305, 0.233, 0.304), "navy", 0, 0.17, 0.5)
			_add_box(geo, Vector3(0, 1.38, 0.177), Vector3(0.154, 0.053, 0.034), "g_amber", 0)
			_add_box(geo, Vector3(0, 1.24, -0.22), Vector3(0.24, 0.12, 0.14), "steel", 3)
			_add_box(geo,Vector3(-0.506,0.651,0.079),Vector3(0.161,0.182,0.146),"ink",0)
			_tier(geo)
			for sx in [-1.0, 1.0]:
				_add_box(geo, Vector3(0.126 * sx, 1.12, 0.213), Vector3(0.072, 0.064, 0.056), "brass", 0) # cloak clasps
				_add_frustum(geo, Vector3(0.0, 1.94, -0.25), Vector3(0.419 * sx, 2.02, -0.25), 0.033, 0.036, "ink", 3, 3, false)
			for i in 3:
				var a := float(i) * TAU / 3.0 - 0.45
				var ca := cos(a)
				var sa := sin(a)
				_add_panel(geo,
					Vector3(0.251 * ca - 0.053 * sa, 0.89, 0.231 * sa + 0.053 * ca),
					Vector3(0.251 * ca + 0.053 * sa, 0.89, 0.231 * sa - 0.053 * ca),
					Vector3(0.435 * ca + 0.085 * sa, 0.043, 0.39 * sa - 0.085 * ca),
					Vector3(0.435 * ca - 0.085 * sa, 0.043, 0.39 * sa + 0.085 * ca), "navy", 0, 0.026)
			_add_box(geo, Vector3(0.675,1.362,0.316),Vector3(0.349,0.348,0.068),"navy",4,-0.63,0.1,0.785)
	return geo


func _commit_mesh(geo: Dictionary, count := -1) -> ArrayMesh:
	var n: int = geo.verts.size() if count < 0 else count
	var uv2 := PackedVector2Array()
	uv2.resize(n)
	for i in n:
		uv2[i] = Vector2(float(i), geo.emissive[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = geo.verts.slice(0, n)
	arrays[Mesh.ARRAY_NORMAL] = geo.norms.slice(0, n)
	arrays[Mesh.ARRAY_COLOR] = geo.colors.slice(0, n)
	arrays[Mesh.ARRAY_TEX_UV] = geo.finish.slice(0,n)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_CUSTOM0] = geo.tatami.slice(0, n * 3) # Rest U, V and face mask. UV2 remains VAT-only.
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


func _bake_vat(geo: Dictionary, arch: int, hasher: HashingContext) -> Dictionary:
	var width: int = geo.verts.size()
	var height: int = VAT_FRAMES * VAT_TRACKS
	var pos_img := Image.create(width, height, false, Image.FORMAT_RGBAF)
	var norm_img := Image.create(width, height, false, Image.FORMAT_RGBAF)
	for track in VAT_TRACKS:
		for frame in VAT_FRAMES:
			var row := track * VAT_FRAMES + frame
			for vid in width:
				var v: Vector3 = geo.verts[vid]
				var n: Vector3 = geo.norms[vid]
				var part: int = geo.parts[vid]
				var deformed := _deform(arch, track, frame, v, n, part)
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


# Track 2 is a one-shot attack clip, not a loop. Anticipation eases out so the pose reads early, the strike
# frame is the contact pose HordeMesh lands on the kernel hitTick, and the last three frames recover.
static func clip_weights(frame: int) -> Vector2:
	if frame < CLIP_HIT_FRAME:
		var u := 1.0 - float(frame) / float(CLIP_HIT_FRAME - 1)
		return Vector2(1.0 - u * u, 0.0)
	return Vector2(0.0, [1.0, 0.7, 0.32, 0.0][mini(frame - CLIP_HIT_FRAME, 3)])


static func _about(pos: Vector3, norm: Vector3, pivot: Vector3, rot: Basis) -> Array:
	return [rot * (pos - pivot) + pivot, rot * norm]


# 0 at the hip, 1 on the foot. Legs shear rather than rotate so soles stay level on the ground.
static func _leg_weight(y: float, hip_y: float) -> float:
	return clampf((hip_y - y) / (hip_y - 0.08), 0.0, 1.0)


# Walk cycle with a planted stance: the foot slides back at a constant rate for half the cycle and swings
# forward in the other half, so HordeMesh can advance the phase by distance / stride without foot skate.
# The hip end follows the body bob; the foot follows the stance and swing.
static func _stride_leg(part: int, t: float, hip_y: float, stride: float, lift_h: float, bob: float,
		pos: Vector3, norm: Vector3) -> Array:
	var phi := fposmod(t + (0.5 if part == 2 else 0.0), 1.0)
	var reach := stride * 0.25
	var z := 0.0
	var lift := 0.0
	if phi < 0.5:
		z = reach * (1.0 - 4.0 * phi)
	else:
		var u := (phi - 0.5) * 2.0
		z = -reach + 2.0 * reach * smoothstep(0.0, 1.0, u)
		lift = lift_h * sin(PI * u)
	var w := _leg_weight(pos.y, hip_y)
	var theta := atan2(z, hip_y - 0.08)
	return [pos + Vector3(0.0, lift * w + bob * (1.0 - w), z * w), Basis(Vector3.RIGHT, -theta) * norm]


func _deform(arch: int, track: int, frame: int, v: Vector3, n: Vector3, part: int) -> Dictionary:
	var ang := TAU * float(frame) / float(VAT_FRAMES)
	var t := float(frame) / float(VAT_FRAMES)
	var w := clip_weights(frame) if track == 2 else Vector2.ZERO
	var a := w.x
	var s := w.y
	var pos := v
	var norm := n
	var legs := part == 1 or part == 2
	var r: Array
	match arch:
		ARCH_VENDOR:
			if track == 1:
				# Clerk gait: planted stride, two bobs and a side roll per cycle.
				var bob := 0.03 * (0.5 - 0.5 * cos(2.0 * ang))
				if legs:
					r = _stride_leg(part, t, 0.49, GAIT_STRIDE[ARCH_VENDOR], 0.07, bob, pos, norm)
				else:
					r = _about(pos, norm, Vector3(0.0, 0.50, 0.0), Basis(Vector3.BACK, 0.06 * sin(ang)))
					r[0] += Vector3(0.0, bob, 0.0)
					if part == 3:
						r = _about(r[0], r[1], Vector3(0.0, 1.84 + bob, -0.13), Basis(Vector3.RIGHT, -0.12 * sin(2.0 * ang)))
				pos = r[0]
				norm = r[1]
			elif track == 2:
				# Telegraph: lift the loose end of the receipt and thrust the press on release.
				var rise := 0.05 * a - 0.05 * s
				if legs:
					pos.y += rise * (1.0 - _leg_weight(pos.y, 0.49))
				else:
					r = _about(pos, norm, Vector3(0.0, 0.50, 0.0), Basis(Vector3.RIGHT, -0.2 * a + 0.15 * s))
					r[0] += Vector3(0.0, rise, 0.0)
					if part == 3:
						var hinge: Vector3 = Basis(Vector3.RIGHT, -0.2 * a + 0.15 * s) * Vector3(-0.353,1.413,-0.213) + Vector3(0.0,0.50+rise,0.0)
						r = _about(r[0],r[1],hinge,Basis(Vector3.BACK,-0.795*a+0.24*s))
					elif part == 4 or part == 5:
						var extension := clampf((1.34-v.y)/0.503,0.0,1.0) if part == 5 else 1.0
						r[0] += Vector3(0.08*a,0.31*a-0.21*s,0.25*a+0.465*s)*extension
					pos = r[0]
					norm = r[1]
			else:
				if legs:
					var sign_leg := 1.0 if part == 1 else -1.0
					var swing := sin(ang) * 0.04 * sign_leg
					var lift := maxf(0.0, cos(ang) * sign_leg) * 0.015
					r = _about(pos, norm, Vector3(0.0, 0.49, 0.0), Basis(Vector3.RIGHT, -swing * 1.4))
					pos = r[0] + Vector3(0.0, lift, swing * 0.16)
					norm = r[1]
				else:
					r = _about(pos, norm, Vector3(0.0, 0.50, 0.0), Basis(Vector3.BACK, sin(ang) * 0.02))
					pos = r[0] + Vector3(0.0, absf(sin(ang)) * 0.015, 0.0)
					norm = r[1]
					if part == 3:
						r = _about(pos, norm, Vector3(0.0, 1.84, -0.13), Basis(Vector3.RIGHT, -0.03 * sin(ang)))
						pos = r[0]
						norm = r[1]
		ARCH_DRONE:
			# Track 0: hover bob + rotor spin; Track 1: forward pitch & bank; Track 2: nose-down aim, spin-up, recoil.
			if part == 3:
				var sx := -DRONE_NACELLE if v.x < 0.0 else DRONE_NACELLE
				var spin_angle := ang * (2.0 if track == 0 else 4.0)
				if track == 2:
					spin_angle = 7.0 * a + 1.2 * s
				r = _about(pos, norm, Vector3(sx, 2.216, 0.0), Basis(Vector3.UP, spin_angle * (-1.0 if v.x < 0.0 else 1.0)))
				pos = r[0]
				norm = r[1]
			if track == 2 and part >= 1 and part <= 3:
				# Nacelles fold up into a V while aiming (narrower from above), then snap flat past level on the shot.
				var side := -1.0 if v.x < 0.0 else 1.0
				r = _about(pos, norm, Vector3(0.40 * side, 1.98, 0.0), Basis(Vector3.BACK, (0.87 * a - 0.27 * s) * side))
				pos = r[0]
				norm = r[1]
			var tilt := Basis.IDENTITY
			var rise := 0.0
			if track == 2:
				tilt = Basis(Vector3.RIGHT, 0.32 * a - 0.28 * s)
				rise = 0.412 * a + 0.069 * s
				pos.z -= 0.24 * s
			else:
				rise = sin(ang) * (0.09 if track == 0 else 0.15)
				tilt = Basis(Vector3.FORWARD, sin(ang) * (0.04 if track == 0 else 0.17))
				if track == 1:
					tilt = tilt * Basis(Vector3.RIGHT, 0.18)
			r = _about(pos, norm, Vector3(0.0, 1.932, 0.0), tilt)
			pos = r[0] + Vector3(0.0, rise, 0.0)
			norm = r[1]
		ARCH_CLOUD:
			# Track 0: hover & slow gimbal orbit; Track 1: brisk orbit; Track 2: pods draw in and rise, then burst out.
			if track == 2:
				var radial := 1.0 - 0.23 * a + 0.49 * s
				if part == 1:
					var rot := Basis(Vector3.UP, 0.9 * a) * Basis(Vector3.RIGHT, 0.35 * a)
					var ring := 1.0 - 0.15 * a + 0.28 * s
					r = _about(Vector3(pos.x * ring, pos.y, pos.z * ring), norm, Vector3(0.0, 1.06, 0.0), rot)
					pos = r[0]
					norm = r[1]
				elif part >= 2:
					var rot := Basis(Vector3.UP, 0.7 * a + 0.25 * s)
					# Offset the banks vertically as they pack into a single column.
					var bank := 0.171*float(part-3)
					pos = rot * Vector3(pos.x * radial, 0.0, pos.z * radial) + Vector3(0.0, v.y + (0.16+bank) * a - 0.13 * s, 0.0)
					norm = rot * norm
				else:
					pos.y += 0.268 * a - 0.088 * s
			elif part == 1:
				var rot := Basis(Vector3.UP, ang * (1.0 if track == 0 else 2.0))
				pos = rot * Vector3(pos.x, 0.0, pos.z) + Vector3(0.0, v.y + sin(ang) * 0.05, 0.0)
				norm = rot * norm
			elif part >= 2:
				var rot := Basis(Vector3.UP, ang * (1.0 if track == 0 else 2.0))
				var lift := sin(ang + float(part) * 2.094) * 0.08
				pos = rot * Vector3(pos.x, 0.0, pos.z) + Vector3(0.0, v.y + lift, 0.0)
				norm = rot * norm
			else:
				pos.y += sin(ang) * (0.06 if track == 0 else 0.12)
		ARCH_WARDEN:
			if track == 1:
				# Heavy planted march with a forward lean.
				var bob := 0.035 * (0.5 - 0.5 * cos(2.0 * ang))
				if legs:
					r = _stride_leg(part, t, 0.74, GAIT_STRIDE[ARCH_WARDEN], 0.08, bob, pos, norm)
				else:
					r = _about(pos, norm, Vector3(0.0, 0.76, 0.0), Basis(Vector3.RIGHT, 0.10))
					r[0] += Vector3(0.0, bob, 0.0)
				pos = r[0]
				norm = r[1]
			elif track == 2:
				# Telegraph: open the stance, raise the shield, then slam forward and down.
				var rise := 0.06 * a - 0.09 * s
				if legs:
					pos.y += rise * (1.0 - _leg_weight(pos.y, 0.74))
				else:
					r = _about(pos, norm, Vector3(0.0, 0.74, 0.0), Basis(Vector3.RIGHT, -0.1 * a + 0.2 * s))
					pos = r[0] + Vector3(0.0, rise, 0.0)
					norm = r[1]
					if part >= 3:
						var grip := clampf((1.391-v.y)/0.335,0.0,1.0) if part == 5 else 1.0
						var side := -1.0 if part == 3 else 1.0
						r = _about(pos, norm, Vector3(side * WARDEN_SHIELD, 1.0, 0.22), Basis(Vector3.UP, side * (0.4 * a - 0.25 * s)))
						# Raise the handle well above the helmet and counterbalance
						# with the free hand. The original feet and actor anchor hold.
						var lift := 0.648 if side>0 else 0.064
						pos = pos.lerp(r[0] + Vector3(side * (0.16 * a - 0.08 * s), lift * a - 0.109 * s, 0.041 * a + 0.37 * s),grip)
						norm = r[1]
			else:
				if legs:
					var sign_leg := 1.0 if part == 1 else -1.0
					var swing := sin(ang) * 0.03 * sign_leg
					var lift := maxf(0.0, cos(ang) * sign_leg) * 0.015
					r = _about(pos, norm, Vector3(0.0, 0.74, 0.0), Basis(Vector3.RIGHT, -swing * 1.3))
					pos = r[0] + Vector3(0.0, lift, swing * 0.20)
					norm = r[1]
				else:
					pos.y += absf(sin(ang)) * 0.025
		ARCH_INFORMANT:
			if track == 1:
				# Quick digitigrade scuttle with a planted stride and a trailing whip antenna.
				var bob := 0.04 * (0.5 - 0.5 * cos(2.0 * ang))
				if legs:
					r = _stride_leg(part, t, 0.93, GAIT_STRIDE[ARCH_INFORMANT], 0.1, bob, pos, norm)
				else:
					r = [pos, norm]
					if part == 3:
						r = _about(pos, norm, Vector3(0.076,1.23,-0.123), Basis(Vector3.BACK, sin(ang) * 0.28) * Basis(Vector3.RIGHT, -0.18))
					r = _about(r[0], r[1], Vector3(0.0, 0.92, 0.0), Basis(Vector3.RIGHT, 0.28))
					r[0] += Vector3(0.0, bob, 0.0)
				pos = r[0]
				norm = r[1]
			elif track == 2:
				# Telegraph: coil low with the antenna laid back, then lunge forward through the arc.
				var hip_shift := Vector3(0.0, -0.15 * a + 0.04 * s, 0.42 * s)
				if legs:
					var foot_shift := Vector3(0.0, 0.0, 0.42 * s if part == 1 else 0.0)
					pos += hip_shift.lerp(foot_shift, _leg_weight(pos.y, 0.93))
				else:
					r = [pos, norm]
					if part == 3:
						r = _about(pos, norm, Vector3(0.076,1.23,-0.123), Basis(Vector3.RIGHT, -0.71 * a + 0.57 * s))
					r = _about(r[0], r[1], Vector3(0.0, 0.92, 0.0), Basis(Vector3.RIGHT, -0.22 * a + 0.34 * s))
					pos = r[0] + hip_shift
					norm = r[1]
			else:
				if legs:
					var sign_leg := 1.0 if part == 1 else -1.0
					var swing := sin(ang) * 0.04 * sign_leg
					var lift := maxf(0.0, cos(ang) * sign_leg) * 0.02
					r = _about(pos, norm, Vector3(0.0, 0.93, -0.06), Basis(Vector3.RIGHT, -swing * 1.5))
					pos = r[0] + Vector3(0.0, lift, swing * 0.22)
					norm = r[1]
				else:
					if part == 3:
						r = _about(pos, norm, Vector3(0.076,1.23,-0.123), Basis(Vector3.BACK, sin(ang) * 0.06))
						pos = r[0]
						norm = r[1]
					pos.y += absf(sin(ang)) * 0.03
		_:
			# ARCH_WITCH: eerie glide hover; Track 2 draws the mast back, then whips it toward the target (+Z).
			if track == 2:
				if part == 3:
					r = _about(pos, norm, Vector3(0.0, 1.20, -0.22), Basis(Vector3.RIGHT, -0.5 * a + 0.6 * s))
					pos = r[0]
					norm = r[1]
				elif part == 4 or part == 5:
					r = _about(pos, norm, Vector3(0.197,1.216,0.045), Basis(Vector3.RIGHT, -0.597*a+0.34*s))
					var reach := clampf((v.x-0.166)/0.466,0,1) if part==5 else 1.0
					pos = r[0]+Vector3(0.216*a,0.24*a,0.418*s)*reach
					norm = r[1]
				r = _about(pos, norm, Vector3(0.0, 0.60, 0.0), Basis(Vector3.RIGHT, -0.08 * a + 0.12 * s))
				pos = r[0] + Vector3(0.0, 0.06 * a + 0.006 * s, 0.0)
				norm = r[1]
			else:
				if part == 3:
					var pitch := 0.04 * sin(ang) if track == 0 else 0.12 + 0.08 * sin(ang)
					r = _about(pos, norm, Vector3(0.0, 1.20, -0.22), Basis(Vector3.RIGHT, pitch))
					pos = r[0]
					norm = r[1]
				elif part == 4 or part == 5:
					var scan := sin(ang) * (0.25 if track == 0 else 0.15)
					r = _about(pos, norm, Vector3(0.197,1.216,0.045), Basis(Vector3.UP, scan))
					pos = r[0]
					norm = r[1]
				pos.y += sin(ang) * (0.05 if track == 0 else 0.10)
				if track == 1:
					r = _about(pos, norm, Vector3(0.0, 0.60, 0.0), Basis(Vector3.RIGHT, 0.09))
					pos = r[0]
					norm = r[1]
	return {"pos": pos, "norm": norm}
