extends RefCounted
## Versioned WorldRecipe. All arguments are materialized values.

const Source := preload("res://world_source.gd")
const Stream := preload("res://world_rng.gd")
const Geometry := preload("res://world_geometry.gd")
const PLAN := Source.PLAN
const U := Source.TUNING.unit
const TUNING := Source.TUNING


static func civic_request(seed: String, mode: String) -> Dictionary:
	return {"generatorVersion":Source.CIVIC_TUNING.generatorVersion,
		"arenaVersion":Source.CIVIC_TUNING.arenaVersion, "seed":seed, "mode":mode,
		"sourceDigest":Source.CIVIC_SOURCE, "contentDigest":Source.CIVIC_CONTENT}


static func _error(code: String, path: String) -> Dictionary:
	return {"ok": false, "error": {"code": code, "path": path}}


static func _request_error(request: Variant) -> Dictionary:
	if typeof(request) != TYPE_DICTIONARY or request.size() != 6:
		return _error("shape", "request")
	for key in request:
		if typeof(key) != TYPE_STRING:
			return _error("shape", "request")
	var civic: bool = typeof(request.get("generatorVersion")) == TYPE_STRING and request.generatorVersion == Source.CIVIC_TUNING.generatorVersion
	var tuning := Source.CIVIC_TUNING if civic else TUNING
	for key in ["generatorVersion", "arenaVersion", "seed", "mode", "sourceDigest", "contentDigest"]:
		var value: Variant = request.get(key)
		if key == "seed":
			if not Stream.valid_seed(value):
				return _error("seed", "request.seed")
		elif typeof(value) != TYPE_STRING:
			return _error("shape", "request." + key)
		elif key == "mode":
			if value not in ["quick", "standard", "daily"]:
				return _error("mode", "request.mode")
		elif key == "sourceDigest" or key == "contentDigest":
			var pin := Source.SOURCE if key == "sourceDigest" else Source.CONTENT
			if civic:
				pin = Source.CIVIC_SOURCE if key == "sourceDigest" else Source.CIVIC_CONTENT
			if value != pin:
				return _error("digest", "request." + key)
		elif value != tuning[key]:
			return _error("version", "request." + key)
	if JSON.stringify(PLAN).sha256_text() != Source.SOURCE:
		return _error("digest", "request.sourceDigest")
	if civic:
		if JSON.stringify({"base":Source.SOURCE, "plan":Source.CIVIC_PLAN}).sha256_text() != Source.CIVIC_SOURCE:
			return _error("digest", "request.sourceDigest")
		if JSON.stringify({"base":Source.CONTENT, "tuning":tuning}).sha256_text() != Source.CIVIC_CONTENT:
			return _error("digest", "request.contentDigest")
	return {}


static func compile(request: Variant) -> Dictionary:
	var problem := _request_error(request)
	if not problem.is_empty():
		return problem
	return _admit(_build(request))


static func validate(recipe: Variant) -> Dictionary:
	if typeof(recipe) != TYPE_DICTIONARY:
		return _error("shape", "recipe")
	var problem := _request_error(recipe.get("request"))
	if not problem.is_empty():
		return problem
	var expected := _build(recipe.request)
	problem = _shape(recipe, expected, "")
	if not problem.is_empty():
		return problem
	return _admit(recipe, expected)


# Bound depth and length by the requested edition before reading caller values.
static func _shape(value: Variant, template: Variant, path: String) -> Dictionary:
	if typeof(value) != typeof(template):
		return _error("shape", path)
	match typeof(template):
		TYPE_DICTIONARY:
			if value.size() != template.size():
				return _error("shape", path if path else "recipe")
			for key in value:
				if typeof(key) != TYPE_STRING:
					return _error("shape", path if path else "recipe")
			for key in template:
				var child: String = path + "/" + key if path else key
				var issue := _shape(value.get(key), template[key], child)
				if not issue.is_empty():
					return issue
				if key in ["id", "sector", "district", "surface", "mount", "target", "destination", "from", "to"] and value[key] != template[key]:
					return _error("reference", child)
		TYPE_ARRAY:
			if value.size() != template.size():
				return _error("shape", path)
			for i in template.size():
				var row: Variant = template[i]
				var label: String = row.get("id", str(i)) if row is Dictionary else str(i)
				var issue := _shape(value[i], row, path + "/" + label)
				if not issue.is_empty():
					return issue
		TYPE_INT:
			if value < -1048576 or value > 1048576:
				return _error("extent", path)
		TYPE_STRING:
			if value.length() > 64:
				return _error("shape", path)
	return {}


static func _admit(recipe: Dictionary, expected: Dictionary = {}) -> Dictionary:
	var issue := Geometry.check(recipe)
	if not issue.is_empty():
		return issue
	if not expected.is_empty() and recipe != expected:
		return _error("substitution", "recipe")
	var trusted := recipe if expected.is_empty() else expected
	return {"ok": true, "recipe": trusted, "recipeDigest": JSON.stringify(trusted).sha256_text()}


static func _point(s: Dictionary, id: int, x: int, z: int, kind: String) -> Dictionary:
	return {"id": str(id), "surface": s.id, "kind": kind, "x": s.x + x * U, "y": s.y, "z": s.z + z * U}


static func _solid(s: Dictionary, id: int, x: int, z: int, rx: int, rz: int, kind: String, until: String = "") -> Dictionary:
	return {"id": str(id), "surface": s.id, "kind": kind, "until": until, "coverMask": 7,
		"x0": s.x + (x - rx) * U, "x1": s.x + (x + rx) * U,
		"z0": s.z + (z - rz) * U, "z1": s.z + (z + rz) * U, "y0": s.y, "y1": s.y + 3 * U}


static func _civic_station(s: Dictionary, id: String, side: int) -> Array:
	var plan := Source.CIVIC_PLAN
	if plan.cameras.has(id):
		return plan.cameras[id]
	# Mirrored wall pairs outside the three introductory encounters.
	var pair: Array = plan.paired[s.id]
	var inner: int = (16 - pair[1]) * side
	var outer := 18 * side
	return [pair[0], 19 * side, -14, 16 * side, -14, mini(inner,outer), -14 - pair[2],
		maxi(inner,outer), -14 + pair[2]]


static func _district(r: Dictionary, i: int, rng: Stream):
	var row: Array = PLAN.districts[i]
	r.districts.append({"id": str(i + 1), "name": row[0]})
	r.sectors.append({"id": str(i + 11), "district": str(i + 1)})
	var s := {"id": str(i + 21), "sector": str(i + 11), "x": row[1] * U, "y": row[2] * U, "z": row[3] * U,
		"x0": (row[1] - PLAN.half) * U, "x1": (row[1] + PLAN.half) * U,
		"z0": (row[3] - PLAN.half) * U, "z1": (row[3] + PLAN.half) * U}
	r.surfaces.append(s)
	var column: int = PLAN.columns[rng.bounded(PLAN.columns.size())]
	var base := 41 + i * 3
	r.solids.append(_solid(s, base, column, 12, 2, 2, "column"))
	for side in 2:
		var sign_x := 2 * side - 1
		var mount := base + 1 + side
		var id := base + 30 + side
		var camera: Dictionary
		if r.request.generatorVersion == Source.CIVIC_TUNING.generatorVersion:
			var station := _civic_station(s, str(id), sign_x)
			r.solids.append(_solid(s, mount, station[1], station[2], 1, 1, "mount"))
			camera = _point(s, id, station[3], station[4], "camera")
			camera["sensor"] = station[0]
			camera["aperture"] = [s.x + station[5]*U, s.z + station[6]*U, s.x + station[7]*U, s.z + station[8]*U]
		else:
			r.solids.append(_solid(s, mount, 19 * sign_x, -14, 1, 1, "mount"))
			camera = _point(s, id, 16 * sign_x, -14, "camera")
		camera["mount"] = str(mount)
		r.sockets.append(camera)
		r.edges.append({"from": camera.id, "to": str(base + 32)})
	r.sockets.append(_point(s, base + 32, 0, 6, "relay"))
	if i < 6:
		r.edges.append({"from": str(base + 32), "to": str(base + 35)})
	var spawn := _point(s, 101 + i, PLAN.spawns[rng.bounded(PLAN.spawns.size())], -18, "arrival")
	spawn["warningTicks"] = PLAN.warning
	r.spawns.append(spawn)


static func _link(r: Dictionary, i: int):
	var row: Array = PLAN.links[i]
	var a: Dictionary = r.surfaces[row[0] - 1]
	var b: Dictionary = r.surfaces[row[1] - 1]
	var dz: int = signi(b.z - a.z)
	var dx: int = signi(b.x - a.x)
	var width: int = PLAN.width * U
	var ax: int = a.x + dx * PLAN.half * U
	var az: int = a.z + dz * PLAN.half * U
	var bx: int = b.x - dx * PLAN.half * U
	var bz: int = b.z - dz * PLAN.half * U
	var half := width >> 1
	var gate: String = row[3] if row.size() == 4 and r.request.mode == "quick" else row[2]
	r.links.append({"id": str(31 + i), "from": a.id, "to": b.id, "gate": gate, "direction": "both",
		"width": width, "profile": "linear", "a": [ax, a.y, az], "b": [bx, b.y, bz],
		"x0": mini(ax, bx) - dz * half, "x1": maxi(ax, bx) + dz * half,
		"z0": mini(az, bz) - dx * half, "z1": maxi(az, bz) + dx * half})


static func _residential_cover(r: Dictionary):
	var pad: Dictionary = r.surfaces[0]
	var unit: Array = Source.CIVIC_PLAN.hvac
	r.solids.append(_solid(pad, 64, unit[0], unit[1], unit[2], unit[3], "column"))
	# Mist masks a fixed lens only. It is absent from movement and ballistic solids.
	var mist: Array = Source.CIVIC_PLAN.mist
	r["screens"] = [{"id":"65", "surface":pad.id, "kind":"mist", "coverMask":Source.CIVIC_TUNING.sightMask,
		"x0":pad.x + mist[0]*U, "z0":pad.z + mist[1]*U, "x1":pad.x + mist[2]*U, "z1":pad.z + mist[3]*U,
		"y0":pad.y, "y1":pad.y + mist[4]*U}]


static func _build(request: Dictionary) -> Dictionary:
	var rng := Stream.new(request.seed)
	var r := {"request": request.duplicate(), "districts": [], "sectors": [], "surfaces": [], "links": [],
		"solids": [], "sockets": [], "edges": [], "spawns": [], "slots": []}
	for i in PLAN.districts.size():
		_district(r, i, rng)
	for i in PLAN.links.size():
		_link(r, i)
	r.solids.append(_solid(r.surfaces[5], 62, -22, 0, 1, 3, "gate", "daemon"))
	r.solids.append(_solid(r.surfaces[6], 63, -22, 0, 1, 3, "gate", "moderate"))
	if request.generatorVersion == Source.CIVIC_TUNING.generatorVersion:
		_residential_cover(r)
		r["strips"] = Source.CIVIC_TUNING.strips.duplicate(true)
		r["dispatch"] = Source.CIVIC_TUNING.dispatch.duplicate(true)
	for i in PLAN.slots.size():
		var row: Array = PLAN.slots[i]
		var p := _point(r.surfaces[row[1] - 1], 111 + i, row[2], row[3], row[0])
		p["requires"] = [row[4]]
		if TUNING.hold.has(p.kind):
			p["radius"] = 2 * U
			p["holdTicks"] = TUNING.hold[p.kind]
			if row[4] != "moderate":
				p.requires.push_front("moderate")
		if p.kind == "disrupt":
			p["target"] = r.sockets[(row[1] - 1) * 3 + 2].id
		if p.kind == "rescue":
			p["destination"] = "123"
		r.slots.append(p)
	r["chunks"] = Geometry.chunks(r)
	return r
