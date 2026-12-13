extends RefCounted
## Integer geometry for the bounded Civic Seam template.

const Source := preload("res://world_source.gd")
const UNIT := Source.TUNING.unit
const CHUNK := 128 * UNIT
const OPTIONAL_EXITS := {"serviceGate":"restore","transitExit":"token"}


static func chunk_index(q8: int) -> int:
	# Arithmetic shift gives floor even for negative coordinates.
	return q8 >> 15


static func _index(cells: Dictionary, record: Dictionary, kind: String):
	for x in range(chunk_index(record.x0), chunk_index(record.x1 - 1) + 1):
		for z in range(chunk_index(record.z0), chunk_index(record.z1 - 1) + 1):
			var key := Vector2i(x, z)
			if not cells.has(key):
				cells[key] = {"x": x, "z": z, "asset": Source.PLAN.asset,
					"origin": [x * CHUNK, 0, z * CHUNK], "surfaces": [], "solids": [], "links": []}
			cells[key][kind].append(record.id)


static func chunks(recipe: Dictionary) -> Array:
	var cells := {}
	for kind in ["surfaces", "links", "solids"]:
		for record in recipe[kind]:
			_index(cells, record, kind)
	var keys := cells.keys()
	keys.sort()
	var result := []
	for key in keys:
		result.append(cells[key])
	return result
const R := Source.PLAN.clearance * UNIT


static func _fail(code: String, path: String) -> Dictionary:
	return {"ok": false, "error": {"code": code, "path": path}}


static func _inside(s: Dictionary, x: int, z: int, radius: int) -> bool:
	return x - radius >= s.x0 and x + radius <= s.x1 and z - radius >= s.z0 and z + radius <= s.z1


static func _overlap(a: Dictionary, b: Dictionary) -> bool:
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1


static func _registration(r: Dictionary, surfaces: Dictionary) -> Dictionary:
	for s in r.surfaces:
		if not _inside(s, s.x, s.z, R):
			return _fail("extent", "surfaces/" + s.id)
		for other in surfaces.values():
			if _overlap(other, s):
				return _fail("registration", "surfaces/" + s.id)
		surfaces[s.id] = s
	for link in r.links:
		var path: String = "links/" + link.id
		var a: Dictionary = surfaces[link.from]
		var b: Dictionary = surfaces[link.to]
		var horizontal: bool = a.z == b.z
		var start := [a.x1, a.y, a.z] if horizontal else [a.x, a.y, a.z1]
		var end := [b.x0, b.y, b.z] if horizontal else [b.x, b.y, b.z0]
		if link.a != start or link.b != end or link.profile != "linear":
			return _fail("landing", path)
		var run: int = end[0] - start[0] if horizontal else end[2] - start[2]
		if run <= 0 or absi(b.y - a.y) * 4 > run:
			return _fail("slope", path)
		var half: int = link.width >> 1
		if half < R or link.width != half * 2:
			return _fail("clearance", path)
		var dx := 0 if horizontal else half
		var dz := half if horizontal else 0
		if [link.x0, link.z0, link.x1, link.z1] != [start[0]-dx, start[2]-dz, end[0]+dx, end[2]+dz]:
			return _fail("landing", path)
		if not _inside(a, a.x, a.z, half) or not _inside(b, b.x, b.z, half):
			return _fail("clearance", path)
	return {}


static func _solids(r: Dictionary, surfaces: Dictionary) -> Dictionary:
	# At reset every 001 solid coexists, including both closed gates.
	var prior := []
	for box in r.solids:
		var s: Dictionary = surfaces[box.surface]
		var path: String = "solids/" + box.id
		if box.x0 >= box.x1 or box.z0 >= box.z1 or box.y0 != s.y or box.y1 <= box.y0:
			return _fail("extent", path)
		if not _inside(s, box.x0, box.z0, 0) or not _inside(s, box.x1, box.z1, 0):
			return _fail("extent", path)
		for other in prior:
			if _overlap(box, other) and box.y0 < other.y1 and other.y0 < box.y1:
				return _fail("overlap", path)
		if box.coverMask != 7 or (box.kind == "gate") != (box.until in ["daemon", "moderate"]):
			return _fail("cover", path)
		prior.append(box)
	return {}


# Exact for axis-aligned square sweeps on these flat pads. Links span empty gaps.
static func _clear(r: Dictionary, a: Dictionary, b: Dictionary, radius: int, done: Array) -> bool:
	var swept := {"x0": mini(a.x,b.x) - radius, "x1": maxi(a.x,b.x) + radius,
		"z0": mini(a.z,b.z) - radius, "z1": maxi(a.z,b.z) + radius}
	for box in r.solids:
		if box.until not in done and _overlap(swept, box):
			return false
	return true


static func _placements(r: Dictionary, surfaces: Dictionary) -> Dictionary:
	var camera_count := 0
	var fanout := {}
	for edge in r.edges:
		fanout[edge.from] = fanout.get(edge.from, 0) + 1
		if fanout[edge.from] > Source.TUNING.fanout:
			return _fail("fanout", "edges/" + edge.from)
	for kind in ["sockets", "slots", "spawns"]:
		for p in r[kind]:
			var path: String = kind + "/" + p.id
			var s: Dictionary = surfaces[p.surface]
			var radius: int = p.get("radius", R)
			if p.kind == "camera":
				camera_count += 1
			if p.has("holdTicks"):
				var gates := ["moderate"]
				if OPTIONAL_EXITS.has(p.kind):
					gates.append(OPTIONAL_EXITS[p.kind])
				if radius < R or p.requires != gates or Source.TUNING.hold.get(p.kind) != p.holdTicks:
					return _fail("exit", path)
			if p.y != s.y or not _inside(s, p.x, p.z, radius) or not _clear(r,p,p,radius,[]):
				return _fail("placement", path)
			if kind == "spawns":
				if p.warningTicks <= 0:
					return _fail("warning", path)
				for zone in r.slots:
					var dx: int = zone.x - p.x
					var dz: int = zone.z - p.z
					var limit: int = Source.TUNING.spawn * UNIT if zone.kind == "start" else zone.get("radius", R) + R
					if dx * dx + dz * dz < limit * limit:
						return _fail("spawn", path)
			var turn := {"x": p.x, "z": s.z}
			if not _clear(r,s,turn,R,[]) or not _clear(r,turn,p,R,[]):
				return _fail("access", path)
	if camera_count < Source.TUNING.cameras[0] or camera_count > Source.TUNING.cameras[1]:
		return _fail("sockets", "sockets")
	return {}


static func _reach(r: Dictionary, surfaces: Dictionary, origin: String, done: Array) -> Array:
	var queue := [origin]
	var cursor := 0
	while cursor < queue.size():
		var current: String = queue[cursor]
		cursor += 1
		for link in r.links:
			if link.gate not in done or link.direction != "both" or current not in [link.from, link.to]:
				continue
			var next: String = link.to if current == link.from else link.from
			if next not in queue and _clear(r,surfaces[current],surfaces[next],R,done):
				queue.append(next)
	return queue


static func _routes(r: Dictionary, surfaces: Dictionary) -> Dictionary:
	var done := ["open"]
	if r.request.mode == "quick":
		done.append("quick")
	var by_kind := {}
	for point in r.slots:
		by_kind[point.kind] = point
	var here: String = r.slots[0].surface
	for name in ["cache", "pulse", "disrupt", "daemon", "moderate", "phoenixSteps"]:
		if not by_kind.has(name):
			return _fail("route", "slots/" + name)
		var target: Dictionary = by_kind[name]
		if not target.requires.all(func(key): return key in done) or target.surface not in _reach(r,surfaces,here,done):
			return _fail("route", "slots/" + target.id)
		if name == "pulse" and "quick" in done and target.surface not in _reach(r,surfaces,here,["quick"]):
			return _fail("shortcut", "slots/" + target.id)
		here = target.surface
		done.append(name)
	if _reach(r,surfaces,here,done).size() != surfaces.size():
		return _fail("route", "surfaces")
	var initial := ["open", "quick"] if r.request.mode == "quick" else ["open"]
	# Each optional unlock must be obtainable before the Court and lead back to its own exit.
	for exit_kind in OPTIONAL_EXITS:
		var unlock: String = OPTIONAL_EXITS[exit_kind]
		if not by_kind.has(unlock) or not by_kind.has(exit_kind):
			return _fail("exit", "slots")
		var side: Dictionary = by_kind[unlock]
		var exit_slot: Dictionary = by_kind[exit_kind]
		if not side.requires.all(func(key): return key in initial) or side.surface not in _reach(r,surfaces,r.slots[0].surface,initial):
			return _fail("route", "slots/" + side.id)
		if unlock == "restore":
			var bridge: Dictionary = r.links[2 if r.request.mode == "quick" else 1]
			if bridge.to not in _reach(r, surfaces, bridge.from, ["restore"]):
				return _fail("route", "links/" + bridge.id)
		if exit_slot.surface not in _reach(r,surfaces,by_kind.moderate.surface,done + [unlock]):
			return _fail("route", "slots/" + exit_slot.id)
	if not by_kind.has("rescue") or not by_kind.has("refuge"):
		return _fail("route", "slots/122")
	var origin: String = r.slots[0].surface
	for name in ["rescue", "refuge"]:
		var leg: Dictionary = by_kind[name]
		if not leg.requires.all(func(key): return key in initial) or leg.surface not in _reach(r, surfaces, origin, initial):
			return _fail("route", "slots/" + leg.id)
		origin = leg.surface
	return {}


static func check(r: Dictionary) -> Dictionary:
	var surfaces := {}
	for test in [_registration, _solids, _placements, _routes]:
		var failure: Dictionary = test.call(r, surfaces)
		if not failure.is_empty():
			return failure
	if chunks(r) != r.chunks:
		return _fail("projection", "chunks")
	return {}
