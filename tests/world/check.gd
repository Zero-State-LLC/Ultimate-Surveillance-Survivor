extends SceneTree

var failed := false

func expect(condition: bool, label: String):
	if not condition:
		print("FAIL ", label)
		failed = true

func _initialize():
	var script := "res://world_rng.gd"
	expect(ResourceLoader.exists(script), "world RNG required for candidate-001 seed vectors")
	if not failed:
		var rng = load(script)
		var source = rng.new("0")
		for word in ["11091344671253066420", "13793997310169335082", "1900383378846508768", "7684712102626143532"]:
			expect(source.next_decimal() == word, "word " + word)
		for pair in [["0", [2, 4, 5, 2]], ["18446744073709551615", [3, 4, 2, 5]], ["20261212", [6, 0, 0, 2]]]:
			source = rng.new(pair[0])
			for n in pair[1]:
				expect(source.bounded(7) == n, "bounded " + pair[0])
		expect(rng.new("0", 1).next_decimal() == "12966619160104079557", "director isolation")
		source = rng.new("0")
		expect(source.bounded(2147483649) == 442467485, "reject first two high words")
		expect(source.bounded(4294967296) == 1789236465, "full uint32 range")
	expect(ResourceLoader.exists("res://world_recipe.gd"), "WorldRecipe.compile required")
	if not failed:
		var world = load("res://world_recipe.gd")
		var request := {"seed":"0", "mode":"quick", "arenaVersion":"uss-civic-seam-001",
			"generatorVersion":"uss-worldgen-001", "sourceDigest":"2eb924273b0ab2a0a9cf3a3a6c5cca8d29e489d546c60559a373adbf7ca9773a",
			"contentDigest":"eaa00ec3d9e8cc9692eff0317164d6396d179a2ca610292e94f4b88a8b88f6a5"}
		for value in [0, null, false, "", "-1", "00", "+1", "1 ", "1e3", "18446744073709551616"]:
			request.seed = value
			expect(world.compile(request) == {"ok":false,"error":{"code":"seed","path":"request.seed"}}, "invalid seed " + str(value))
		request.seed = "0"
		var result = world.compile(request)
		expect(result.ok, "compile quick seed 0")
		if result.ok:
			expect(result.recipe.districts.size() == 7, "seven districts")
			expect(result.recipe.surfaces[0].x == -16384, "Residential Wedge Q8 centre")
			expect(result.recipe.slots[8].kind == "phoenixSteps", "primary reserved")
			expect(result.recipe.solids[0].x0 == -56 * 256, "seed 0 first column") # first bounded(4) is 2
			expect(world.validate(result.recipe) == result, "validate complete first recipe")
			controls(world, result.recipe)
			matrix(world, request)
	if not failed:
		print("PASS world")
	quit(1 if failed else 0)
func rejected(world, r: Dictionary, code: String, path: String):
	var result = world.validate(r)
	expect(result == {"ok":false, "error":{"code":code, "path":path}}, code + " " + path + " got " + str(result.get("error", "accepted")))
	if result.has("error"):
		print("CONTROL ", code, " ", path)


func controls(world, original: Dictionary):
	var r: Dictionary = original.duplicate(true)
	r.solids[0].x0 = 1.0
	rejected(world, r, "shape", "solids/41/x0")
	r = original.duplicate(true)
	r.surfaces[1].id = "21"
	rejected(world, r, "reference", "surfaces/22/id")
	r = original.duplicate(true)
	r.edges[0].to = "999"
	rejected(world, r, "reference", "edges/0/to")
	r = original.duplicate(true)
	r.links[0].b[1] += 1
	rejected(world, r, "landing", "links/31")
	r = original.duplicate(true)
	r.links[1].width = 1
	rejected(world, r, "clearance", "links/32")
	r = original.duplicate(true)
	r.solids[0].x1 = r.solids[0].x0
	rejected(world, r, "extent", "solids/41")
	for index in [15, 16]:
		r = original.duplicate(true)
		for key in ["x0", "x1", "z0", "z1"]:
			r.solids[index][key] = r.solids[21][key]
		rejected(world, r, "overlap", "solids/62")
	r = original.duplicate(true)
	r.solids[0].coverMask = 0
	rejected(world, r, "cover", "solids/41")
	r = original.duplicate(true)
	r.spawns[0].warningTicks = 0
	rejected(world, r, "warning", "spawns/101")
	r = original.duplicate(true)
	r.spawns[0].x = r.slots[0].x + 256
	r.spawns[0].z = r.slots[0].z
	rejected(world, r, "spawn", "spawns/101")
	r = original.duplicate(true)
	r.slots[1].x = r.solids[0].x0 + 256
	r.slots[1].z = r.solids[0].z0 + 256
	rejected(world, r, "placement", "slots/112")
	r = original.duplicate(true)
	r.slots[8].radius = 0
	rejected(world, r, "exit", "slots/119")
	r = original.duplicate(true)
	r.slots[9].requires[1] = "open"
	rejected(world, r, "exit", "slots/120")
	r = original.duplicate(true)
	r.slots[2].requires[0] = "moderate"
	rejected(world, r, "route", "slots/113")
	r = original.duplicate(true)
	r.links[5].gate = "moderate"
	rejected(world, r, "route", "slots/116")
	r = original.duplicate(true)
	# A transverse wall across the east approach to the Court. Both hubs still exist.
	r.solids[12].x0 = 85 * 256
	r.solids[12].x1 = 86 * 256
	r.solids[12].z0 = -5 * 256
	r.solids[12].z1 = 5 * 256
	rejected(world, r, "route", "slots/116")
	r = original.duplicate(true)
	r.chunks[0].origin[0] += 1
	rejected(world, r, "projection", "chunks")
	r = original.duplicate(true)
	r.request.seed = "1"
	rejected(world, r, "substitution", "recipe")
	r = original.duplicate(true)
	r.slots[6].requires[0] = "restore"
	rejected(world, r, "route", "slots/117")
	r.chunks[0].origin[0] += 1
	rejected(world, r, "route", "slots/117")
	r = original.duplicate(true)
	var trusted = world.validate(r)
	r.slots[6].requires[0] = "broken"
	r.chunks[0].origin[0] += 1
	expect(trusted.recipe == original, "mutation of caller-owned nested records cannot change admitted recipe")


	for mode in ["quick", "standard", "daily"]:
		var input = original.request.duplicate()
		input.mode = mode
		var value = world.compile(input).recipe
		expect(value.links[2 if mode == "quick" else 1].gate == "restore", "restored traversal " + mode)
		expect(value.slots.size() == 13, "rescue origin and protected destination " + mode)
		if value.slots.size() == 13:
			expect(value.slots[11].kind == "rescue" and value.slots[11].destination == value.slots[12].id, "rescue path")
			value.slots[11].requires[0] = "token"
			rejected(world, value, "route", "slots/122")


func matrix(world, request: Dictionary):
	var geo = load("res://world_geometry.gd")
	var points := [-32769, -32768, -1, 0, 32767, 32768]
	for i in points.size():
		expect(geo.chunk_index(points[i]) == [-2, -1, -1, 0, 0, 1][i], "chunk boundary")
	for key in ["generatorVersion", "arenaVersion", "mode", "sourceDigest", "contentDigest"]:
		var broken := request.duplicate()
		broken[key] = "untrusted"
		var code := "version" if key.ends_with("Version") else ("mode" if key == "mode" else "digest")
		expect(world.compile(broken) == {"ok":false, "error":{"code":code, "path":"request." + key}}, key)
	var extra := request.duplicate()
	extra["path"] = "unexpected"
	expect(world.compile(extra) == {"ok":false, "error":{"code":"shape", "path":"request"}}, "no paths")
	var output := FileAccess.open("user://recipes.jsonl", FileAccess.WRITE)
	for mode in ["quick", "standard", "daily"]:
		var layouts := {}
		for i in 100:
			request.mode = mode
			request.seed = str(i) if i < 99 else "18446744073709551615"
			var before := request.duplicate()
			var first = world.compile(request)
			if not first.ok:
				expect(false, "rejected " + str(before) + str(first.error))
				continue
			var wire := JSON.stringify(first.recipe)
			var repeat = world.compile(request)
			expect(request == before and first.recipe.request == before, "request immutable")
			expect(repeat == first and JSON.stringify(repeat.recipe) == wire, "recompile")
			expect(world.validate(first.recipe) == first, "admission")
			expect(wire.sha256_text() == first.recipeDigest, "digest")
			layouts[JSON.stringify(first.recipe.solids).sha256_text()] = true
			output.store_line(first.recipeDigest + " " + wire)
		expect(layouts.size() > 1, "solid variation " + mode)
		print("MATRIX ", mode, " 100 seeds ", layouts.size(), " solid layouts")
	output.close()
