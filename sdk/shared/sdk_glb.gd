extends RefCounted
## Read only the Studio rigid-mesh subset. No glTF scene loader, external references or resource imports.
const SIZE_LIMIT := 262144
const META_LIMIT := 16384
const ELEMENTS := 384
const PART := "declaration.parts"
const GLB := 0x46546c67
const JSON_CHUNK := 0x4e4f534a
const BIN_CHUNK := 0x004e4942

static func _fail(message: String) -> Dictionary:
	return {"ok": false, "error": {"code": "glb", "severity": "error", "path": PART, "message": message}}

static func _fields(d: Variant, allowed: Array) -> bool:
	if not d is Dictionary:
		return false
	for key in d:
		if key not in allowed:
			return false
		if key in ["name", "generator"] and not d[key] is String:
			return false
	return true

static func _one(d: Variant) -> bool:
	return d is Array and d.size() == 1 and d[0] is Dictionary

static func _pair(d: Variant) -> bool:
	return d is Array and d.size() == 2 and d[0] is Dictionary and d[1] is Dictionary

static func _uint(n: Variant, limit := SIZE_LIMIT) -> bool:
	return (n is float or n is int) and is_finite(n) and n >= 0 and n <= limit and n == floor(n)

static func _members(value: Variant) -> int:
	var count := 0
	if value is Array:
		for item in value:
			count += _members(item)
	elif value is Dictionary:
		count += value.size()
		for item in value.values():
			count += _members(item)
	return count

static func _metadata(bytes: PackedByteArray) -> Dictionary:
	var text := bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return {}
	var depth := 0
	var fields := 0
	var quoted := false
	var escaped := false
	var previous := ""
	for ch in text:
		if escaped:
			escaped = false
		elif quoted and ch == "\\":
			escaped = true
		elif ch == '"':
			quoted = not quoted
		elif not quoted:
			if ch in ["{", "["]:
				depth += 1
				if depth > 10:
					return {}
			if ch in ["}", "]"]:
				depth -= 1
				if depth < 0 or previous == ",":
					return {}
			if ch == ":":
				fields += 1
				if fields > 96:
					return {}
		if not quoted and ch not in [" ", "\t", "\n", "\r"]:
			previous = ch
	var json := JSON.new()
	if depth != 0 or quoted or json.parse(text) != OK or not json.data is Dictionary:
		return {}
	# The engine JSON parser keeps only the last value of a duplicate member.
	return json.data if _members(json.data) == fields else {}

static func _layout(d: Dictionary) -> Dictionary:
	if not _fields(d, ["asset", "scene", "scenes", "nodes", "meshes", "accessors", "bufferViews", "buffers"]):
		return {}
	if not _fields(d.get("asset"), ["version", "generator"]) or not d.asset.get("version") is String or d.asset.version != "2.0":
		return {}
	if not _uint(d.get("scene"), 0) or not _one(d.get("scenes")) or not _one(d.get("nodes")) or not _one(d.get("meshes")):
		return {}
	var scene: Dictionary = d.scenes[0]
	if not _fields(scene, ["name", "nodes"]) or not scene.get("nodes") is Array or scene.nodes.size() != 1 or not _uint(scene.nodes[0], 0):
		return {}
	if not _fields(d.nodes[0], ["name", "mesh"]) or not _uint(d.nodes[0].get("mesh"), 0):
		return {}
	if not _fields(d.meshes[0], ["name", "primitives"]) or not _one(d.meshes[0].get("primitives")):
		return {}
	var primitive: Dictionary = d.meshes[0].primitives[0]
	if not _fields(primitive, ["attributes", "indices", "mode"]) or not _uint(primitive.get("mode", 4), 4) or primitive.get("mode", 4) != 4:
		return {}
	if not _fields(primitive.get("attributes"), ["POSITION"]) or not _uint(primitive.attributes.get("POSITION"), 1):
		return {}
	if not _uint(primitive.get("indices"), 1) or primitive.indices == primitive.attributes.POSITION:
		return {}
	if not _pair(d.get("accessors")) or not _pair(d.get("bufferViews")) or not _one(d.get("buffers")):
		return {}
	if not _fields(d.buffers[0], ["byteLength"]) or not _uint(d.buffers[0].get("byteLength")):
		return {}
	return {"vertices": int(primitive.attributes.POSITION), "indices": int(primitive.indices),
		"size": int(d.buffers[0].byteLength)}

static func _stream(d: Dictionary, index: int, points: bool, size: int) -> Dictionary:
	var a: Dictionary = d.accessors[index]
	if not _fields(a, ["bufferView", "type", "count", "componentType", "byteOffset", "min", "max"]):
		return {}
	if not _uint(a.get("bufferView"), 1) or not _uint(a.get("count"), ELEMENTS) or a.count < 3:
		return {}
	if not a.get("type") is String or a.type != ("VEC3" if points else "SCALAR") or not _uint(a.get("componentType"), 5126):
		return {}
	if (points and a.componentType != 5126) or (not points and int(a.componentType) not in [5123,5125]):
		return {}
	var width := 12 if points else (2 if a.componentType == 5123 else 4)
	var length := int(a.count)*width
	var view: Dictionary = d.bufferViews[int(a.bufferView)]
	if not _fields(view, ["buffer", "byteLength", "byteOffset", "target"]) or not _uint(view.get("buffer"), 0):
		return {}
	var target := 34962 if points else 34963
	if not _uint(view.get("target", target)) or view.get("target", target) != target:
		return {}
	if not _uint(view.get("byteLength")) or view.byteLength != length:
		return {}
	if not _uint(view.get("byteOffset", 0)) or not _uint(a.get("byteOffset", 0), 0):
		return {}
	var start := int(view.get("byteOffset", 0))
	if start%4 or start + length > size:
		return {}
	return {"start": start, "end": start+length, "width": width}

static func _bounds(a: Dictionary, low: Array, high: Array) -> bool:
	for key in ["min", "max"]:
		if low.size() == 1 and not a.has(key):
			continue
		var expected := low if key == "min" else high
		if not a.get(key) is Array or a[key].size() != expected.size():
			return false
		for i in expected.size():
			var n: Variant = a[key][i]
			if not (n is float or n is int) or not is_finite(n) or absf(n - expected[i]) > 0.000001:
				return false
	return true

static func cook(path: String, bone: String) -> Dictionary:
	if path.get_extension().to_lower() != "glb" or not FileAccess.file_exists(path):
		return _fail("Choose a local .glb file.")
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 32 or file.get_length() > SIZE_LIMIT:
		return _fail("Choose a readable GLB up to 256 KiB.")
	var size := file.get_length()
	var bytes := file.get_buffer(size)
	file.close()
	if bytes.size() != size or bytes.decode_u32(0) != GLB or bytes.decode_u32(4) != 2 or bytes.decode_u32(8) != size:
		return _fail("Export an intact binary glTF 2.0 file.")
	var meta := bytes.decode_u32(12)
	var begin := 28 + meta
	if meta%4 or meta > META_LIMIT or begin > size or bytes.decode_u32(16) != JSON_CHUNK:
		return _fail("Export a GLB with a single JSON header up to 16 KiB.")
	var length := bytes.decode_u32(begin-8)
	if bytes.decode_u32(begin-4) != BIN_CHUNK or length%4 or begin+length != size:
		return _fail("Embed one binary data block in the GLB.")
	var d := _metadata(bytes.slice(20, 20+meta))
	var layout := _layout(d)
	if not layout or layout.size > length or layout.size < length-3:
		return _fail("Use the Blender helper to export one untransformed rigid mesh with positions and indices only.")
	var points := _stream(d, layout.vertices, true, layout.size)
	var faces := _stream(d, layout.indices, false, layout.size)
	if not points or not faces or (points.start < faces.end and faces.start < points.end):
		return _fail("Use up to 384 vertices and 128 triangles in separate, tightly packed buffer views.")
	var vertices := []
	var indices := []
	var low := [INF, INF, INF]
	var high := [-INF, -INF, -INF]
	for offset in range(begin+points.start, begin+points.end, 4):
		var value := bytes.decode_float(offset)
		if not is_finite(value) or absf(value) > 1.0:
			return _fail("Use finite positions in metres close to the socket origin.")
		var axis := vertices.size()%3
		low[axis] = minf(low[axis], value)
		high[axis] = maxf(high[axis], value)
		vertices.append(roundi(value*1000.0))
	for offset in range(begin+faces.start, begin+faces.end, faces.width):
		indices.append(bytes.decode_u16(offset) if faces.width == 2 else bytes.decode_u32(offset))
	if not _bounds(d.accessors[layout.vertices], low, high) or not _bounds(d.accessors[layout.indices], [indices.min()], [indices.max()]):
		return _fail("Re-export with the correct accessor bounds for this geometry.")
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return {"ok": true, "parts": [{"bone": bone, "vertices": vertices, "indices": indices,
		"sha256": hash.finish().hex_encode()}]}
