extends RefCounted
## Creator SDK 001. Only these stock roles can receive presentation data.
const GLB := preload("res://sdk_glb.gd")
# Millimetres from the bone head, in the unrotated corridor rest frame.
const SOCKETS := {
	"head": [[-220, 220], [0, 420], [-270, 220]],
	"chest": [[-225, 225], [-200, 240], [-230, 310]],
	"upper_arm_L": [[-145, 120], [-270, 95], [-140, 140]],
	"upper_arm_R": [[-120, 145], [-270, 95], [-140, 140]],
}
const ROLES := {
	"player": ["courier", "courier-1", "harbor", "pilot"],
	"enemy": ["victorianVendor", "vendor-1", "moss", "guard"],
	"boss": ["algorithmicModerate", "moderate-1", "slate", "pilot"],
}
const FIELDS := ["role", "binding", "rig", "palette", "shape", "parts"]

static func template(role: String = "player") -> Dictionary:
	if not ROLES.has(role):
		return {}
	var preset: Array = ROLES[role]
	return {"role": role, "binding": preset[0], "rig": preset[1],
		"palette": preset[2], "shape": preset[3], "parts": []}

static func _reject(field: String, message: String) -> Dictionary:
	return {"ok": false, "error": {"code": "character", "severity": "error", "path": "declaration." + field, "message": message}}

static func check(decl: Dictionary) -> Dictionary:
	for key in decl:
		if not (key is String and key in FIELDS):
			return _reject(str(key), "Remove this field. Character kits only change appearance.")
	for key in FIELDS:
		if key != "parts" and not decl.get(key) is String:
			return _reject(key, "Select a value from the character editor.")
	if not ROLES.has(decl.role):
		return _reject("role", "Choose player, enemy or boss.")
	var preset: Array = ROLES[decl.role]
	if decl.binding != preset[0]:
		return _reject("binding", "Select %s for this role." % preset[0])
	if decl.rig != preset[1]:
		return _reject("rig", "Restore the %s rig for this role." % preset[1])
	if decl.palette not in ["slate", "harbor", "moss"]:
		return _reject("palette", "Choose slate, harbor or moss.")
	if decl.shape not in ["standard", "pilot", "guard"]:
		return _reject("shape", "Choose standard, pilot or guard.")
	if not decl.get("parts") is Array or decl.parts.size() > (1 if decl.role == "player" else 0):
		return _reject("parts", "Only the player can wear a single rigid accessory.")
	if decl.parts.is_empty():
		return {"ok": true, "triangles": 0}
	return _part(decl.parts[0])

static func _part(part: Variant) -> Dictionary:
	if not part is Dictionary or part.size() != 4 or not part.get("bone") is String or not SOCKETS.has(part.bone):
		return _reject("parts[0].bone", "Attach one part to the head, chest or upper arm.")
	if not part.get("sha256") is String or part.sha256.length() != 64 or not RegEx.create_from_string("^[0-9a-f]{64}$").search(part.sha256):
		return _reject("parts[0].sha256", "Reimport the original GLB to record its SHA-256.")
	if not part.get("vertices") is Array or part.vertices.size() < 9 or part.vertices.size() > GLB.ELEMENTS*3 or part.vertices.size()%3:
		return _reject("parts[0].vertices", "Use 3 to 384 XYZ vertices.")
	if not part.get("indices") is Array or part.indices.size() < 3 or part.indices.size() > GLB.ELEMENTS or part.indices.size()%3:
		return _reject("parts[0].indices", "Use 1 to 128 triangles.")
	var bounds: Array = SOCKETS[part.bone]
	var points := []
	for i in part.vertices.size():
		var value: Variant = part.vertices[i]
		var axis: Array = bounds[i%3]
		if not value is int or value < axis[0] or value > axis[1]:
			return _reject("parts[0].vertices[%d]" % i, "Keep %s between %d and %d mm from the %s pivot." % ["XYZ"[i%3], axis[0], axis[1], part.bone])
		if i%3 == 2:
			points.append(Vector3(part.vertices[i-2], part.vertices[i-1], value))
	var used := {}
	for i in part.indices.size():
		var n: Variant = part.indices[i]
		if not n is int or n < 0 or n >= points.size():
			return _reject("parts[0].indices[%d]" % i, "Reference an existing vertex.")
		used[n] = true
		if i%3 == 2:
			var a: Vector3 = points[part.indices[i-2]]
			var b: Vector3 = points[part.indices[i-1]]
			var c: Vector3 = points[n]
			if (b-a).cross(c-a).length_squared() < 1.0:
				return _reject("parts[0].indices[%d]" % i, "Remove a zero-area triangle after millimetre rounding.")
	if used.size() != points.size():
		return _reject("parts[0].vertices", "Remove unused points before export.")
	return {"ok": true, "triangles": int(part.indices.size()/3)}

static func bones() -> Array:
	return SOCKETS.keys()

static func cook_glb(path: String, bone: String) -> Dictionary:
	if not SOCKETS.has(bone):
		return _reject("parts[0].bone", "Select a supported courier socket first.")
	var cooked := GLB.cook(path, bone)
	if not cooked.ok:
		return cooked
	var status := _part(cooked.parts[0])
	return cooked if status.ok else status
