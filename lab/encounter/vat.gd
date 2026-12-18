extends RefCounted
## DENSITY-2: Deterministic offline procedural VAT baker for all 6 Civic Seam
## mass-horde silhouettes aligned with docs/art/CHARACTER_DESIGN_BIBLE.md and
## docs/art/ART_DIRECTION.md (matte civic navy/charcoal/slate/brass hulls with
## rationed red/amber practicals, zero off-palette purple/magenta emissives,
## zero external assets, zero Skeleton3D/AnimationPlayer).

const VAT_FRAMES := 16
const VAT_TRACKS := 3 # 0 = idle/patrol, 1 = pursuit/hover, 2 = windup/cast

const ARCH_VENDOR := 0     # victorianVendor (walking civic kiosk + striped awning + mine drawer)
const ARCH_DRONE := 1      # interceptorDrone (municipal surveillance twin-rotor drone)
const ARCH_CLOUD := 2      # fogAnalyticsCloud (overcast 6-pod vapour cluster + brass gimbal ring)
const ARCH_WARDEN := 3     # relayWarden (heavy civic enforcer + twin barricade shields)
const ARCH_INFORMANT := 4  # autonomousInformant (screen-headed fast pursuer + whip antenna)
const ARCH_WITCH := 5      # sutroSignalWitch (cloaked caster + red-and-white Sutro lattice mast)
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
	"ink": "141a22", "navy": "26323f", "steel": "3a4754", "slate": "55626e", "fog": "8f9aa0",
	"char": "34373a", "bone": "cfc5ae", "stone": "a89f8c", "maroon": "6e2a2c", "teal": "3c6663",
	"brass": "a68449", "gold": "d29a37", "white": "d9d6cc", "red": "a83d39",
	# Emissive practical roles only (marked with emissive = 1.0 in UV2.y).
	"g_red": "ff4a44", "g_amber": "ffb648", "g_cyan": "45d8e6", "g_gold": "ffd070",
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


# Emit a convex collection of polygon faces oriented away from their shared centroid
# with Godot 4.7.2 CW outward front-face winding.
func _emit_convex(geo: Dictionary, polys: Array, role: String, part_id: int):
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
				geo.colors.append(lin)
				geo.emissive.append(em)
				geo.parts.append(part_id)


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
		part_id: int, sides := 6, cap := true):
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
	_emit_convex(geo, polys, role, part_id)


# Thin extruded panel (awnings, cloak hems).
func _add_panel(geo: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, role: String,
		part_id: int, thickness := 0.02):
	var n := (b - a).cross(d - a).normalized() * thickness
	var polys := [
		[a, b, c, d],
		[d + n, c + n, b + n, a + n],
		[b, a, a + n, b + n],
		[c, b, b + n, c + n],
		[d, c, c + n, d + n],
		[a, d, d + n, a + n],
	]
	_emit_convex(geo, polys, role, part_id)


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


func _build_geometry(arch: int) -> Dictionary:
	var geo := {"verts": PackedVector3Array(), "norms": PackedVector3Array(),
		"colors": PackedColorArray(), "emissive": PackedFloat32Array(), "parts": PackedInt32Array()}
	# All encounter archetypes face +Z toward the player (matching HordeMesh yaw = atan2(dx, dz)).
	match arch:
		ARCH_VENDOR:
			# Civic Seam walking kiosk: slate/teal body, bone pilasters, striped maroon/bone awning,
			# amber fascia sign, red receipt slots & sliding mine drawer, sturdy walker legs.
			_add_box(geo, Vector3(0, 0.82, 0), Vector3(0.76, 0.66, 0.60), "slate", 0)
			_add_box(geo, Vector3(0, 0.52, 0), Vector3(0.80, 0.07, 0.64), "teal", 0)
			_add_box(geo, Vector3(0, 1.12, 0), Vector3(0.80, 0.06, 0.64), "teal", 0)
			for sx in [-1.0, 1.0]:
				_add_box(geo, Vector3(0.37 * sx, 0.82, 0.29), Vector3(0.055, 0.60, 0.055), "bone", 0)
				_add_box(geo, Vector3(0.39 * sx, 0.84, -0.02), Vector3(0.02, 0.34, 0.34), "ink", 0) # side shutters
			_add_box(geo, Vector3(0, 0.94, 0.305), Vector3(0.56, 0.24, 0.02), "ink", 0)
			_add_box(geo, Vector3(0, 0.80, 0.34), Vector3(0.62, 0.04, 0.10), "brass", 0)
			# Displayed vendor goods on the brass counter ledge (parcel stacks + ticket canisters).
			_add_box(geo, Vector3(-0.20, 0.86, 0.345), Vector3(0.11, 0.08, 0.07), "bone", 0)
			_add_box(geo, Vector3(-0.07, 0.85, 0.345), Vector3(0.09, 0.06, 0.065), "gold", 0)
			_add_box(geo, Vector3(0.09, 0.87, 0.345), Vector3(0.08, 0.10, 0.07), "teal", 0)
			_add_box(geo, Vector3(0.22, 0.855, 0.345), Vector3(0.09, 0.07, 0.07), "maroon", 0)
			_add_box(geo, Vector3(0, 1.21, 0), Vector3(0.66, 0.12, 0.52), "navy", 0)
			_add_box(geo, Vector3(0, 1.30, 0), Vector3(0.50, 0.06, 0.36), "steel", 0)
			_add_box(geo, Vector3(0, 1.26, 0.265), Vector3(0.36, 0.075, 0.02), "g_amber", 0)
			_add_frustum(geo, Vector3(0.22, 1.33, -0.10), Vector3(0.22, 1.54, -0.10), 0.032, 0.022, "ink", 0, 5)
			for i in 3:
				_add_box(geo, Vector3(-0.20 + i * 0.20, 0.98, 0.315), Vector3(0.10, 0.032, 0.018), "g_red", 0)
			# Part 3: Striped maroon & bone front awning + hanging valance facing +Z.
			for i in 6:
				var x0 := -0.42 + i * 0.14
				var x1 := x0 + 0.14
				var stripe := "maroon" if (i % 2 == 1) else "bone"
				var valance := "bone" if (i % 2 == 1) else "maroon"
				_add_panel(geo, Vector3(x0, 1.15, 0.30), Vector3(x1, 1.15, 0.30),
					Vector3(x1, 0.99, 0.62), Vector3(x0, 0.99, 0.62), stripe, 3, 0.024)
				_add_panel(geo, Vector3(x0, 0.99, 0.62), Vector3(x1, 0.99, 0.62),
					Vector3(x1, 0.93, 0.62), Vector3(x0, 0.93, 0.62), valance, 3, 0.020)
			# Part 4: Front mine drawer (+Z).
			_add_box(geo, Vector3(0, 0.64, 0.28), Vector3(0.50, 0.16, 0.14), "navy", 4)
			_add_box(geo, Vector3(0, 0.64, 0.355), Vector3(0.20, 0.035, 0.025), "brass", 4)
			_add_box(geo, Vector3(0, 0.70, 0.352), Vector3(0.42, 0.022, 0.018), "g_red", 4)
			# Parts 1 & 2: Sturdy walker legs grounded at y=0.
			_add_legs(geo, Vector3(0.24, 0.49, 0.0), Vector3(0.27, 0.26, 0.06), -0.02, 0.088, "ink", 0.16)

		ARCH_DRONE:
			# Civic Seam municipal twin-rotor enforcement drone (navy/ink hull, bone sunshield,
			# red enforcement stripe, brass rotor shrouds, ventral red camera lens, amber pips).
			_add_prism(geo, Vector3(0, 1.44, 0), Vector3(0.74, 0.28, 0.66), "navy", 0, 0.85, 0.5)
			_add_box(geo, Vector3(0, 1.60, 0.04), Vector3(0.78, 0.045, 0.72), "bone", 0)       # sunshield cowl
			_add_box(geo, Vector3(0, 1.44, 0.02), Vector3(0.78, 0.055, 0.52), "red", 0)        # civic stripe
			_add_box(geo, Vector3(0, 1.28, 0.14), Vector3(0.32, 0.16, 0.36), "ink", 0)         # optic turret
			_add_box(geo, Vector3(0, 1.28, 0.33), Vector3(0.18, 0.09, 0.03), "g_red", 0)       # forward lens
			_add_box(geo, Vector3(0, 1.48, 0.34), Vector3(0.30, 0.045, 0.025), "g_amber", 0)   # status bar
			_add_box(geo, Vector3(0, 1.50, -0.35), Vector3(0.24, 0.12, 0.16), "steel", 0)      # tail pack
			_add_box(geo, Vector3(0, 1.50, -0.44), Vector3(0.10, 0.04, 0.025), "g_amber", 0)   # rear strobe
			for sx in [-1.0, 1.0]:
				_add_box(geo, Vector3(0.22 * sx, 1.24, -0.04), Vector3(0.03, 0.14, 0.22), "steel", 0) # ventral fins (flush to y=1.30 hull)
			# Parts 1 & 2: Left/right arm struts + brass ducted nacelles.
			for idx in 2:
				var sx := -1.0 if idx == 0 else 1.0
				var pid := 1 + idx
				_add_box(geo, Vector3(0.50 * sx, 1.46, 0.0), Vector3(0.34, 0.08, 0.16), "steel", pid)
				_add_prism(geo, Vector3(0.70 * sx, 1.50, 0.0), Vector3(0.36, 0.22, 0.64), "brass", pid, 0.92, 0.55)
				_add_box(geo, Vector3(0.70 * sx, 1.50, 0.33), Vector3(0.18, 0.07, 0.025), "g_amber", pid)
				_add_box(geo, Vector3(0.70 * sx, 1.62, 0.0), Vector3(0.30, 0.022, 0.07), "ink", 3)
				_add_box(geo, Vector3(0.70 * sx, 1.62, 0.0), Vector3(0.07, 0.022, 0.42), "ink", 3)

		ARCH_CLOUD:
			# Civic Seam overcast vapour emitter: navy/ink core, brass gimbal ring,
			# 6 pale overcast fog/slate pods, red pulse aperture (ZERO off-palette violet).
			_add_prism(geo, Vector3(0, 1.16, 0), Vector3(0.46, 0.28, 0.46), "navy", 0, 0.78, 0.5)
			_add_prism(geo, Vector3(0, 0.98, 0), Vector3(0.36, 0.12, 0.36), "ink", 0, 1.2, 0.5)
			_add_frustum(geo, Vector3(0, 0.92, 0), Vector3(0, 0.86, 0), 0.21, 0.23, "steel", 0, 8)
			_add_frustum(geo, Vector3(0, 0.86, 0), Vector3(0, 0.82, 0), 0.16, 0.16, "g_red", 0, 8)
			_add_frustum(geo, Vector3(0, 1.30, 0), Vector3(0, 1.48, 0), 0.055, 0.03, "steel", 0, 6)
			_add_box(geo, Vector3(0, 1.51, 0), Vector3(0.07, 0.05, 0.07), "g_red", 0)
			for i in 3:
				var na := float(i) * TAU / 3.0 + 0.5
				var np := Vector3(0.17 * cos(na), 0.84, 0.17 * sin(na))
				_add_frustum(geo, np, Vector3(np.x * 1.25, 0.66, np.z * 1.25), 0.032, 0.046, "slate", 0, 4) # ventral vapour nozzles
			# Part 1: Brass 8-segment gimbal ring + 3 steel clamps.
			for i in 8:
				var a0 := float(i) * TAU / 8.0
				var a1 := float(i + 1) * TAU / 8.0
				_add_frustum(geo, Vector3(0.40 * cos(a0), 1.06, 0.40 * sin(a0)),
					Vector3(0.40 * cos(a1), 1.06, 0.40 * sin(a1)), 0.022, 0.022, "brass", 1, 4, false)
			for i in 3:
				var a := float(i) * TAU / 3.0
				_add_box(geo, Vector3(0.42 * cos(a), 1.06, 0.42 * sin(a)),
					Vector3(0.06, 0.11, 0.06), "steel", 1, 0.0, -a)
			# Parts 2..4: Six faceted overcast fog/slate vapour pods around core.
			var pod_sizes := [0.36, 0.29, 0.34, 0.27, 0.35, 0.30]
			for i in 6:
				var s: float = pod_sizes[i]
				var a := float(i) * TAU / 6.0 + 0.26
				var c := Vector3(0.32 * cos(a), 1.22 + 0.08 * float(i % 2) + 0.04 * float(i % 3), 0.32 * sin(a))
				var pid := 2 + (i % 3)
				_add_prism(geo, c, Vector3(s, s * 0.82, s), "fog", pid, 0.62, 0.48)
				_add_prism(geo, Vector3(c.x, c.y - s * 0.48, c.z), Vector3(s * 0.82, s * 0.28, s * 0.82), "slate", pid, 1.2, 0.48)

		ARCH_WARDEN:
			# Civic Seam heavy barricade enforcer: navy/char armored chassis, steel pauldrons,
			# ink helmet + amber visor, dorsal brass relay pack, twin civic riot shields.
			_add_prism(geo, Vector3(0, 1.08, 0), Vector3(0.68, 0.72, 0.48), "navy", 0, 0.88, 0.5)
			_add_box(geo, Vector3(0, 1.12, -0.24), Vector3(0.48, 0.54, 0.18), "char", 0)        # dorsal carapace
			_add_box(geo, Vector3(0, 1.46, -0.24), Vector3(0.28, 0.18, 0.14), "brass", 0)       # relay pack
			for sx in [-1.0, 1.0]:
				_add_box(geo, Vector3(0.18 * sx, 1.12, -0.34), Vector3(0.05, 0.42, 0.04), "brass", 0) # dorsal capacitor ribs
			_add_box(geo, Vector3(0, 1.58, -0.24), Vector3(0.08, 0.08, 0.08), "g_red", 0)       # beacon
			_add_box(geo, Vector3(0, 1.14, 0.25), Vector3(0.56, 0.09, 0.03), "red", 0)          # enforcement bar
			_add_prism(geo, Vector3(0, 1.62, 0.02), Vector3(0.42, 0.34, 0.40), "ink", 0, 0.85, 0.5)
			_add_box(geo, Vector3(0, 1.64, 0.23), Vector3(0.32, 0.07, 0.025), "g_amber", 0)     # visor slit
			for sx in [-1.0, 1.0]:
				_add_box(geo, Vector3(0.40 * sx, 1.38, 0.0), Vector3(0.22, 0.18, 0.34), "steel", 0)
			# Parts 3 & 4: Twin tall civic barricade shields (navy + brass trim + red warning strip).
			for idx in 2:
				var sx := -1.0 if idx == 0 else 1.0
				var pid := 3 + idx
				_add_box(geo, Vector3(0.54 * sx, 1.00, 0.22), Vector3(0.16, 1.44, 0.54), "navy", pid, 0.0, sx * 0.20)
				_add_box(geo, Vector3(0.56 * sx, 1.68, 0.22), Vector3(0.20, 0.08, 0.56), "brass", pid, 0.0, sx * 0.20)
				_add_box(geo, Vector3(0.56 * sx, 0.34, 0.22), Vector3(0.20, 0.08, 0.56), "steel", pid, 0.0, sx * 0.20)
				_add_box(geo, Vector3(0.61 * sx, 1.14, 0.28), Vector3(0.04, 0.12, 0.44), "red", pid, 0.0, sx * 0.20)
				_add_box(geo, Vector3(0.625 * sx, 1.38, 0.26), Vector3(0.03, 0.09, 0.30), "steel", pid, 0.0, sx * 0.20)
				_add_box(geo, Vector3(0.642 * sx, 1.38, 0.27), Vector3(0.018, 0.042, 0.22), "g_amber", pid, 0.0, sx * 0.20) # viewport slit
			# Parts 1 & 2: Heavy armored legs grounded at y=0.
			_add_legs(geo, Vector3(0.21, 0.74, 0.0), Vector3(0.23, 0.40, 0.06), 0.02, 0.085, "navy", 0.15)

		ARCH_INFORMANT:
			# Civic Seam fast pursuer (lab/corridor/hostiles.gd _informant facing +Z):
			# narrow pitched navy chassis, steel battery hump, red stripe, bone clipboard visor,
			# red lens, flank form pads, trailing whip antenna, digitigrade legs.
			_add_prism(geo, Vector3(0, 1.02, -0.02), Vector3(0.32, 0.34, 0.52), "navy", 0, 0.8, 0.5, 0.42)
			_add_prism(geo, Vector3(0, 1.10, -0.20), Vector3(0.26, 0.20, 0.22), "steel", 0, 0.7, 0.5, 0.42)
			_add_box(geo, Vector3(0, 0.92, 0.02), Vector3(0.36, 0.055, 0.46), "red", 0, 0.42)
			_add_prism(geo, Vector3(0, 1.26, 0.24), Vector3(0.22, 0.16, 0.28), "ink", 0, 0.9, 0.5, 0.20)
			_add_box(geo, Vector3(0, 1.35, 0.27), Vector3(0.30, 0.026, 0.36), "bone", 0, 0.20)   # clipboard visor
			_add_box(geo, Vector3(0, 1.25, 0.39), Vector3(0.14, 0.055, 0.025), "g_red", 0, 0.20) # single lens
			_add_frustum(geo, Vector3(0, 1.20, 0.36), Vector3(0, 1.16, 0.46), 0.036, 0.020, "steel", 0, 5) # snout sensor barrel
			for sx in [-1.0, 1.0]:
				_add_box(geo, Vector3(0.18 * sx, 1.05, 0.05), Vector3(0.035, 0.16, 0.22), "bone", 0, 0.42)
				_add_box(geo, Vector3(0.20 * sx, 1.08, 0.08), Vector3(0.016, 0.035, 0.055), "g_amber", 0, 0.42)
			# Part 3: Whip antenna trailing toward -Z.
			_add_frustum(geo, Vector3(0.08, 1.20, -0.26), Vector3(0.10, 1.84, -0.44), 0.016, 0.008, "ink", 3, 4)
			_add_box(geo, Vector3(0.10, 1.85, -0.44), Vector3(0.05, 0.05, 0.05), "g_red", 3)
			# Parts 1 & 2: Quick digitigrade walker legs grounded at y=0.
			_add_legs(geo, Vector3(0.14, 0.93, -0.06), Vector3(0.16, 0.52, 0.12), 0.04, 0.058, "navy", 0.11)

		_:
			# ARCH_WITCH (sutroSignalWitch): tallest ranged silhouette on the street (2.48 m).
			# Charcoal cloaked cone, tattered hem, red signal sash, hooded head with amber eye,
			# iconic red-and-white Sutro Tower lattice mast with twin arms & red aviation beacons,
			# plus shoulder-mounted bone dish (ZERO off-palette violet robe).
			_add_prism(geo, Vector3(0, 0.62, 0), Vector3(0.70, 1.04, 0.64), "char", 0, 0.38, 0.45)
			_add_prism(geo, Vector3(0, 1.18, 0), Vector3(0.42, 0.14, 0.38), "navy", 0, 0.8, 0.45)
			_add_frustum(geo, Vector3(0, 0.02, 0), Vector3(0, 0.16, 0), 0.12, 0.18, "ink", 0, 6)
			_add_box(geo, Vector3(0, 0.94, 0.25), Vector3(0.06, 0.38, 0.025), "red", 0)          # signal sash
			for sx in [-1.0, 1.0]:
				_add_box(geo, Vector3(0.11 * sx, 1.12, 0.22), Vector3(0.05, 0.04, 0.04), "brass", 0) # cloak clasps
			for i in 6:
				var a := float(i) * TAU / 6.0 + 0.25
				var ca := cos(a)
				var sa := sin(a)
				_add_panel(geo,
					Vector3(0.31 * ca - 0.07 * sa, 0.14, 0.29 * sa + 0.07 * ca),
					Vector3(0.31 * ca + 0.07 * sa, 0.14, 0.29 * sa - 0.07 * ca),
					Vector3(0.34 * ca + 0.05 * sa, 0.04, 0.32 * sa - 0.05 * ca),
					Vector3(0.34 * ca - 0.05 * sa, 0.04, 0.32 * sa + 0.05 * ca), "ink", 0, 0.018)
			# Hooded head.
			_add_prism(geo, Vector3(0, 1.38, -0.02), Vector3(0.34, 0.30, 0.34), "char", 0, 0.7, 0.5)
			_add_prism(geo, Vector3(0, 1.56, -0.04), Vector3(0.22, 0.10, 0.22), "navy", 0, 0.3, 0.5)
			_add_box(geo, Vector3(0, 1.38, 0.15), Vector3(0.055, 0.045, 0.025), "g_amber", 0)
			# Part 3: Red-and-white Sutro Tower spire mast + twin side prongs + red beacons (compact high-readability truss).
			_add_box(geo, Vector3(0, 1.24, -0.22), Vector3(0.24, 0.12, 0.14), "steel", 3)
			var bays := 4
			for b_idx in bays:
				var t0 := float(b_idx) / float(bays)
				var t1 := float(b_idx + 1) / float(bays)
				var y0 := lerpf(1.26, 2.42, t0)
				var y1 := lerpf(1.26, 2.42, t1)
				var r0 := lerpf(0.085, 0.024, t0)
				var r1 := lerpf(0.085, 0.024, t1)
				var col := "white" if (b_idx % 2 == 1) else "red"
				_add_frustum(geo, Vector3(0, y0, -0.22 - t0 * 0.05), Vector3(0, y1, -0.22 - t1 * 0.05), r0, r1, col, 3, 4)
			_add_box(geo, Vector3(0, 2.46, -0.27), Vector3(0.06, 0.08, 0.06), "g_red", 3)
			for sx in [-1.0, 1.0]:
				_add_frustum(geo, Vector3(0.0, 1.54, -0.23), Vector3(0.22 * sx, 1.86, -0.25), 0.045, 0.032, "red", 3, 4)
				_add_frustum(geo, Vector3(0.22 * sx, 1.86, -0.25), Vector3(0.38 * sx, 2.14, -0.26), 0.032, 0.018, "white", 3, 4)
				_add_box(geo, Vector3(0.38 * sx, 2.17, -0.26), Vector3(0.055, 0.065, 0.055), "g_red", 3)
				_add_frustum(geo, Vector3(0.0, 1.94, -0.25), Vector3(0.30 * sx, 2.02, -0.25), 0.012, 0.012, "ink", 3, 3, false)
			# Part 4: Shoulder radar dish facing +Z.
			_add_frustum(geo, Vector3(0.28, 1.34, 0.0), Vector3(0.28, 1.34, 0.09), 0.03, 0.14, "bone", 4, 6)
			_add_box(geo, Vector3(0.28, 1.34, 0.13), Vector3(0.04, 0.04, 0.04), "g_amber", 4)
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
			# Track 0: gentle idle waddle; Track 1: kiosk walker gait; Track 2: mine drawer slides + awning flaps.
			if part == 1 or part == 2:
				var sign_leg := 1.0 if part == 1 else -1.0
				var amp := 0.04 if track == 0 else (0.24 if track == 1 else 0.06)
				var swing := sin(ang) * amp * sign_leg
				var lift := maxf(0.0, cos(ang) * sign_leg) * (0.06 if track == 1 else 0.015)
				var hip := Vector3(0.0, 0.49, 0.0)
				var rot := Basis(Vector3.RIGHT, -swing * 1.4)
				pos = rot * (pos - hip) + hip + Vector3(0.0, lift, swing * 0.16)
				norm = rot * norm
			else:
				var roll := sin(ang) * (0.02 if track == 0 else (0.09 if track == 1 else 0.04))
				var bob := absf(sin(ang)) * (0.015 if track == 0 else (0.075 if track == 1 else 0.05))
				var pivot := Vector3(0.0, 0.50, 0.0)
				var tilt := Basis(Vector3.BACK, roll)
				pos = tilt * (pos - pivot) + pivot + Vector3(0.0, bob, 0.0)
				norm = tilt * norm
				if part == 3:
					var flap := (0.14 * sin(ang * 2.0) if track == 1 else (0.34 * maxf(0.0, sin(ang)) if track == 2 else 0.03 * sin(ang)))
					var hinge := Vector3(0.0, 1.15, 0.30)
					var arot := Basis(Vector3.RIGHT, -flap)
					pos = arot * (pos - hinge) + hinge
					norm = arot * norm
				elif part == 4 and track == 2:
					pos.z += 0.24 * maxf(0.0, sin(ang))
		ARCH_DRONE:
			# Track 0: hover bob + rotor spin; Track 1: forward pitch & bank; Track 2: optic-lock crouch.
			if part == 3:
				var sx := -0.70 if v.x < 0.0 else 0.70
				var hub := Vector3(sx, 1.62, 0.0)
				var spin := Basis(Vector3.UP, ang * (2.0 if track == 0 else 4.0) * (-1.0 if v.x < 0.0 else 1.0))
				pos = spin * (pos - hub) + hub
				norm = spin * norm
			var hover := sin(ang) * (0.09 if track == 0 else 0.15)
			var bank := sin(ang) * (0.04 if track == 0 else (0.17 if track == 1 else 0.07))
			var tilt := Basis(Vector3.FORWARD, bank)
			if track == 1:
				tilt = tilt * Basis(Vector3.RIGHT, 0.18)
			elif track == 2:
				tilt = tilt * Basis(Vector3.RIGHT, 0.26 * maxf(0.0, sin(ang)))
			var pivot := Vector3(0.0, 1.44, 0.0)
			pos = tilt * (pos - pivot) + pivot + Vector3(0.0, hover, 0.0)
			norm = tilt * norm
		ARCH_CLOUD:
			# Track 0: hover & slow gimbal orbit; Track 1: brisk orbit; Track 2: pods draw in then burst out.
			if part == 1:
				var rot := Basis(Vector3.UP, ang * (1.0 if track == 0 else 2.0))
				pos = rot * Vector3(pos.x, 0.0, pos.z) + Vector3(0.0, v.y + sin(ang) * 0.05, 0.0)
				norm = rot * norm
			elif part >= 2:
				var speed := 1.0 if track == 0 else (2.0 if track == 1 else 3.0)
				var rot := Basis(Vector3.UP, ang * speed)
				var lift := sin(ang + float(part) * 2.094) * (0.08 if track != 2 else 0.18)
				var radial := 1.0 + (0.26 * sin(ang) if track == 2 else 0.0)
				pos = rot * Vector3(pos.x * radial, 0.0, pos.z * radial) + Vector3(0.0, v.y + lift, 0.0)
				norm = rot * norm
			else:
				pos.y += sin(ang) * (0.06 if track == 0 else (0.12 if track == 1 else 0.14))
		ARCH_WARDEN:
			# Heavy shielded march + forward shield brace telegraph.
			if part == 1 or part == 2:
				var sign_leg := 1.0 if part == 1 else -1.0
				var amp := 0.03 if track == 0 else (0.20 if track == 1 else 0.05)
				var swing := sin(ang) * amp * sign_leg
				var lift := maxf(0.0, cos(ang) * sign_leg) * (0.07 if track == 1 else 0.015)
				var hip := Vector3(0.0, 0.74, 0.0)
				var rot := Basis(Vector3.RIGHT, -swing * 1.3)
				pos = rot * (pos - hip) + hip + Vector3(0.0, lift, swing * 0.20)
				norm = rot * norm
			else:
				var bob := absf(sin(ang)) * (0.025 if track == 0 else (0.09 if track == 1 else 0.06))
				pos.y += bob
				if track == 1:
					var lean := Basis(Vector3.RIGHT, 0.10)
					var waist := Vector3(0.0, 0.78, 0.0)
					pos = lean * (pos - waist) + waist
					norm = lean * norm
				elif track == 2:
					var flare := maxf(0.0, sin(ang))
					if part == 3:
						pos += Vector3(-0.14 * flare, 0.06 * flare, 0.14 * flare)
					elif part == 4:
						pos += Vector3(0.14 * flare, 0.06 * flare, 0.14 * flare)
					else:
						pos.z += 0.08 * flare
		ARCH_INFORMANT:
			# Quick digitigrade scuttle + trailing whip antenna.
			if part == 1 or part == 2:
				var sign_leg := 1.0 if part == 1 else -1.0
				var amp := 0.04 if track == 0 else (0.30 if track == 1 else 0.12)
				var swing := sin(ang) * amp * sign_leg
				var lift := maxf(0.0, cos(ang) * sign_leg) * (0.09 if track == 1 else 0.02)
				var hip := Vector3(0.0, 0.93, -0.06)
				var rot := Basis(Vector3.RIGHT, -swing * 1.5)
				pos = rot * (pos - hip) + hip + Vector3(0.0, lift, swing * 0.22)
				norm = rot * norm
			else:
				var bob := absf(sin(ang)) * (0.03 if track == 0 else (0.10 if track == 1 else 0.07))
				if part == 3:
					var whip := sin(ang) * (0.06 if track == 0 else (0.28 if track == 1 else 0.20))
					var base := Vector3(0.08, 1.20, -0.26)
					var wrot := Basis(Vector3.BACK, whip) * Basis(Vector3.RIGHT, -0.18 if track == 1 else 0.0)
					pos = wrot * (pos - base) + base
					norm = wrot * norm
				pos.y += bob
				if track == 1:
					var lean := Basis(Vector3.RIGHT, 0.14)
					var waist := Vector3(0.0, 0.90, 0.0)
					pos = lean * (pos - waist) + waist
					norm = lean * norm
				elif track == 2:
					pos.z += 0.14 * maxf(0.0, sin(ang))
		_:
			# ARCH_WITCH: eerie glide hover; mast leans sharply forward (+Z) toward target on Track 2!
			var glide := sin(ang) * (0.05 if track == 0 else (0.10 if track == 1 else 0.08))
			if part == 3:
				var base := Vector3(0.0, 1.20, -0.22)
				var pitch := 0.04 * sin(ang) if track == 0 else (0.12 + 0.08 * sin(ang) if track == 1 else 0.38 * maxf(0.0, sin(ang)))
				var mrot := Basis(Vector3.RIGHT, pitch)
				pos = mrot * (pos - base) + base
				norm = mrot * norm
			elif part == 4:
				var hub := Vector3(0.28, 1.34, 0.0)
				var scan := sin(ang) * (0.25 if track == 0 else (0.15 if track == 1 else 0.05))
				var drot := Basis(Vector3.UP, scan)
				pos = drot * (pos - hub) + hub
				norm = drot * norm
			pos.y += glide
			if track == 1:
				var lean := Basis(Vector3.RIGHT, 0.09)
				var waist := Vector3(0.0, 0.60, 0.0)
				pos = lean * (pos - waist) + waist
				norm = lean * norm
			elif track == 2:
				pos.z += 0.09 * maxf(0.0, sin(ang))
	return {"pos": pos, "norm": norm}
