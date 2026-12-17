extends RefCounted
## Low-poly builder shared by the cast recipes. Everything the cast shows is generated here at
## load: there are no model files. Space is the game's: X right, Y up, Z back, forward is -Z,
## metres. Colour is stored per vertex (linear). Two surfaces separate lit paint ("matte") from
## emissive practicals ("glow"); a surface is named for its role.

const PALETTE := {
	# Civic Seam families, sRGB hex. See docs/art/CHARACTER_DESIGN_BIBLE.md.
	"ink": "141a22", "navy": "26323f", "steel": "3a4754", "slate": "55626e", "fog": "8f9aa0",
	"char": "34373a", "olive": "5a6247", "coat": "4a5143", "ochre": "c9942f", "hide": "6a4a33",
	"bone": "cfc5ae", "stone": "a89f8c", "brick": "5e4540", "maroon": "6e2a2c", "teal": "3c6663",
	"brass": "a68449", "gold": "d29a37", "white": "d9d6cc", "red": "a83d39", "violet": "4b3e5c",
	# Emissive roles. Only these go on the glow surface.
	"g_red": "ff4a44", "g_amber": "ffb648", "g_cyan": "45d8e6", "g_mint": "5cf2cf",
	"g_gold": "ffd070", "g_ivory": "fff0cb",
}

var _faces: Array[PackedVector3Array] = []
var _tints: PackedStringArray = []
var _bones: PackedStringArray = []

func face(points: Array, color: String, bone := "") -> void:
	_faces.append(PackedVector3Array(points))
	_tints.append(color)
	_bones.append(bone)

static func _newell(points: PackedVector3Array) -> Vector3:
	var normal := Vector3.ZERO
	for k in points.size():
		var a := points[k]
		var b := points[(k + 1) % points.size()]
		normal += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return normal

static func _mean(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in points:
		sum += p
	return sum / points.size()

## Every primitive here is convex: make each new face point away from the centroid.
func _orient(start: int) -> void:
	var centre := Vector3.ZERO
	var count := 0
	for i in range(start, _faces.size()):
		for p in _faces[i]:
			centre += p
			count += 1
	if count == 0:
		return
	centre /= count
	for i in range(start, _faces.size()):
		if _newell(_faces[i]).dot(_mean(_faces[i]) - centre) < 0.0:
			_faces[i].reverse()

## Faceted tube from a to b. r0 and r1 are radii; squash flattens the second axis.
func frustum(a: Vector3, b: Vector3, r0: float, r1: float, color: String, sides := 8, bone := "",
		cap := true, squash := 1.0, up := Vector3(0, 0, 1), spin := 0.0) -> void:
	var start := _faces.size()
	var axis := (b - a).normalized()
	var ref := up
	if absf(axis.dot(ref)) > 0.95:
		ref = Vector3(1, 0, 0)
	var u := axis.cross(ref).normalized()
	var w := axis.cross(u).normalized()
	var lo := []
	var hi := []
	for i in sides:
		var turn := spin + i * TAU / sides
		var spoke := u * cos(turn) + w * sin(turn) * squash
		lo.append(a + spoke * r0)
		hi.append(b + spoke * r1)
	for i in sides:
		var j := (i + 1) % sides
		face([lo[i], lo[j], hi[j], hi[i]], color, bone)
	if cap:
		if r1 > 1e-5:
			face(hi, color, bone)
		if r0 > 1e-5:
			var under := lo.duplicate()
			under.reverse()
			face(under, color, bone)
	_orient(start)

## The house octagonal block: size is the full extent, taper scales the top.
func prism(center: Vector3, size: Vector3, color: String, taper := 1.0, bevel := 0.72, bone := "",
		pitch := 0.0, yaw := 0.0) -> void:
	var start := _faces.size()
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var h := Vector3(0, size.y * 0.5, 0)
	var ring := [Vector2(1, bevel), Vector2(bevel, 1), Vector2(-bevel, 1), Vector2(-1, bevel),
		Vector2(-1, -bevel), Vector2(-bevel, -1), Vector2(bevel, -1), Vector2(1, -bevel)]
	var lo := []
	var hi := []
	for p: Vector2 in ring:
		lo.append(center + rot * (Vector3(p.x * size.x * 0.5, 0, p.y * size.z * 0.5) - h))
		hi.append(center + rot * (Vector3(p.x * size.x * 0.5 * taper, 0, p.y * size.z * 0.5 * taper) + h))
	for i in 8:
		var j := (i + 1) % 8
		face([lo[j], lo[i], hi[i], hi[j]], color, bone)
	face(hi, color, bone)
	face(lo, color, bone)
	_orient(start)

func box(center: Vector3, size: Vector3, color: String, bone := "", pitch := 0.0, yaw := 0.0,
		roll := 0.0) -> void:
	var start := _faces.size()
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var e := size * 0.5
	var p := []
	for v in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
			Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + rot * (v * e))
	for quad in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [0, 4, 7, 3]]:
		face([p[quad[0]], p[quad[1]], p[quad[2]], p[quad[3]]], color, bone)
	_orient(start)

## Thin two-sided quad (cloth, flaps, blades), extruded so it survives backface culling.
func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: String, bone := "",
		thickness := 0.012) -> void:
	var start := _faces.size()
	var n := (b - a).cross(d - a).normalized() * thickness
	face([a, b, c, d], color, bone)
	face([d + n, c + n, b + n, a + n], color, bone)
	for edge in [[a, b], [b, c], [c, d], [d, a]]:
		face([edge[1], edge[0], edge[0] + n, edge[1] + n], color, bone)
	_orient(start)

## Four-post tapering truss with cross braces. alt colours alternate bays (aviation paint).
func lattice(a: Vector3, b: Vector3, r0: float, r1: float, color: String, alt := "", bays := 4,
		bone := "") -> void:
	for k in bays:
		var t0 := float(k) / bays
		var t1 := float(k + 1) / bays
		var tint := alt if (alt != "" and k % 2 == 1) else color
		var lo := _corners(a.lerp(b, t0), r0 + (r1 - r0) * t0)
		var hi := _corners(a.lerp(b, t1), r0 + (r1 - r0) * t1)
		for i in 4:
			frustum(lo[i], hi[i], 0.012, 0.012, tint, 4, bone, false)
			frustum(lo[i], hi[(i + 1) % 4], 0.008, 0.008, tint, 3, bone, false)
			frustum(hi[i], hi[(i + 1) % 4], 0.008, 0.008, tint, 3, bone, false)

static func _corners(p: Vector3, r: float) -> Array:
	return [p + Vector3(r, 0, r), p + Vector3(-r, 0, r), p + Vector3(-r, 0, -r), p + Vector3(r, 0, -r)]

func triangles() -> int:
	var total := 0
	for points in _faces:
		total += points.size() - 2
	return total

## The finished mesh, with vertices relative to pivot. Pass a bone index table to skin it
## rigidly: every face follows the one bone it names, or the first bone when it names none.
func build(pivot := Vector3.ZERO, skeleton := {}) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for slot in ["matte", "glow"]:
		var at := PackedVector3Array()
		var normals := PackedVector3Array()
		var paint := PackedColorArray()
		var joints := PackedInt32Array()
		var weights := PackedFloat32Array()
		for i in _faces.size():
			if _tints[i].begins_with("g_") != (slot == "glow"):
				continue
			var points := _faces[i]
			var normal := _newell(points).normalized()
			var tint := Color(PALETTE[_tints[i]]).srgb_to_linear()
			var joint: int = skeleton.get(_bones[i], 0)
			# Faces are counter-clockwise seen from outside. The engine's front face is clockwise.
			for k in range(1, points.size() - 1):
				for p in [points[0], points[k + 1], points[k]]:
					at.append(p - pivot)
					normals.append(normal)
					paint.append(tint)
					if not skeleton.is_empty():
						joints.append_array([joint, 0, 0, 0])
						weights.append_array([1.0, 0.0, 0.0, 0.0])
		if at.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = paint
		if not skeleton.is_empty():
			arrays[Mesh.ARRAY_BONES] = joints
			arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(mesh.get_surface_count() - 1, slot)
	return mesh
