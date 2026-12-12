extends SceneTree

const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")

var failures: Array[String] = []

func expect(value: bool, why: String):
	if not value:
		failures.append(why)
		print("FAIL ", why)

func _initialize():
	run.call_deferred()

func run():
	var admitted := World.compile({"seed":"20261212", "mode":"standard",
		"sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion, "generatorVersion":Source.TUNING.generatorVersion})
	expect(admitted.ok, "compile the 001 fixture")
	expect(ResourceLoader.exists("res://stream.gd"), "streaming seam is available")
	if failures.is_empty():
		var stream = load("res://stream.gd").new()
		expect(stream.cell(-32769, -1) == Vector2i(-2, -1), "negative half-open cells")
		expect(stream.cell(0, 32768) == Vector2i(0, 1), "positive boundaries")
		stream.begin(admitted, 1)
		var req = stream.request(Vector2i(-1, 0))
		stream.drop(Vector2i(-1, 0))
		var replacement = stream.request(Vector2i(-1, 0))
		expect(not stream.accept(req), "reject a retired generation")
		expect(stream.accept(replacement), "replacement installs once")
		expect(not stream.accept(replacement), "reject duplicate completion")
		var old = stream.request(Vector2i(0,0))
		stream.begin(admitted, 2)
		var fresh = stream.request(Vector2i(0,0))
		expect(not stream.accept(old), "reject old run with identical recipe")
		var wrong = fresh.duplicate()
		wrong.digest = "untrusted"
		expect(not stream.accept(wrong), "reject another recipe")
		expect(stream.accept(fresh), "valid result survives unrelated rejection")
		expect(stream.request(Vector2i(800,7)).is_empty(), "outside map")
		expect(stream.request(Vector2i(0,0)).is_empty(), "resident cannot queue twice")
	if failures.is_empty():
		print("PASS chunk generation")
		expect(ResourceLoader.exists("res://city.gd"), "district presenter available")
	if failures.is_empty():
		var city = load("res://city.gd").new()
		root.add_child(city)
		expect(city.reset(admitted.recipe, 42), "admit city")
		var bad = admitted.recipe.duplicate(true)
		bad.surfaces[0].x += 1
		expect(not city.reset(bad, 43), "bad reset is atomic")
		var closed = city.present(frame(-64, 0, 0), [], "performance")
		expect(closed.district == "Residential Wedge", "western hub")
		expect(closed.solids == 23 and closed.locks == 6, "all cover and both ends of three locked links")
		expect(closed.surface_count == 7 and closed.link_count == 7, "ground remains regardless of jobs")
		var on_link := frame(-64,1,32)
		on_link.player["surface"] = "31"
		var ramp = city.present(on_link, [], "high")
		expect(ramp.feet == Vector3(-64,1,32), "halfway up ramp 31")
		expect(ramp.ramp_centers["31"].is_equal_approx(Vector3(-64,1,32)), "geometry underneath the runner")
		check_feet(city, ramp.feet)
		on_link.tick += 1
		on_link.player.z += 24
		on_link.player.y += 3
		var moving = city.present(on_link, [], "high")
		check_feet(city, moving.feet)
		var stride := transforms(city)
		city.present(on_link, [], "high")
		expect(transforms(city) == stride, "duplicate renderer sample must preserve stride")
		on_link.tick += 1
		city.present(on_link, [], "high")
		expect(transforms(city) != stride, "stationary next tick should settle")
		var unlocked = frame(128,4,0)
		unlocked.gates.append("daemon")
		var next = city.present(unlocked, [], "high")
		expect(next.solids == 22 and next.locks == 4, "Daemon removes only Court barrier")
		expect(next.district == "Authority Court", "correct east hub")
		expect(next.cell == Vector2i(1,0), "half-open chunk ownership")
		expect(next.digest == admitted.recipeDigest, "failed admission preserved previous run")
		var west: Dictionary = await settle(city, frame(-64,0,0), "high")
		expect(west.get("chunks", []) == [Vector2i(-1,-1),Vector2i(-1,0)], "prefetch across z zero only")
		expect(west.get("detail",0) > 0, "detailed architecture on screen")
		if failures.is_empty():
			var low: Dictionary = await settle(city, frame(-64,0,0), "performance")
			expect(low.detail < west.detail and low.detail > 0, "reduce trim without removing nearby architecture")
			var seam: Dictionary = await settle(city, frame(0,2,0), "high")
			expect(seam.chunks.size() == 4, "four cells at origin")
			var east: Dictionary = await settle(city, frame(192,2,0), "high")
			expect(east.chunks == [Vector2i(1,-1),Vector2i(1,0)], "unload distant frontage")
			expect(east.solids == 23 and east.digest == west.digest, "unloaded visuals retain all authority")
			for i in 24:
				var jump = city.present(frame(192 if i%2 else -64, 2 if i%2 else 0, 0), [], "high")
				expect(jump.active_jobs <= 2, "bounded async jobs")
			expect(city.reset(admitted.recipe,43), "retry during streaming")
			var replay: Dictionary = await settle(city, frame(-64,0,0), "high")
			expect(replay.chunks == west.chunks and replay.detail == west.detail, "old work cannot leak into restart")
			print("PASS stream density ", [west.detail,low.detail,seam.detail,east.detail])
			expect(east.get("atmosphere") == "harbor", "waterfront palette")
			expect(west.get("atmosphere") == "clear", "daylight in Residential")
			var wet = city.present(frame(0,4,64), [], "high")
			var grid = city.present(frame(64,4,0), [], "high")
			expect(wet.get("atmosphere") == "wet" and grid.get("atmosphere") == "night", "weather shows district")
			expect(grid.get("feet") == Vector3(64,4,0), "night did not move the player")
			var covered = city.present(frame(-45,0,-16), [], "high")
			expect(covered.get("cutaways",0) >= 1, "occluding wall reveals courier")
			var clear = city.present(frame(-45,0,-9), [], "high")
			expect(clear.get("cutaways",-1) == 0, "restore wall after crossing")
		check_harbor(admitted.recipe.surfaces)
		var approach := frame(59,4,0)
		await settle(city, approach, "high")
		expect(frontages(city, 2).has(1), "59 m Civic detail remains visible")
		approach.player.x = 60*256
		await settle(city, approach, "high")
		expect(frontages(city, 2) == [0], "60 m only Civic massing remains")
		approach.player.x = 95*256
		await settle(city, approach, "high")
		expect(frontages(city, 2) == [0], "95 m Civic still visible")
		approach.player.x = 96*256
		var cutoff: Dictionary = await settle(city, approach, "high")
		expect(Vector2i(0,0) in cutoff.chunks and frontages(city, 2).is_empty(), "96 m hide geometry in a resident cell")
		city.reset(admitted.recipe,44)
		var first = city.present(approach, [], "high")
		expect(first.active_jobs > 0,"queued first batch")
		root.remove_child(city)
		root.add_child(city)
		var rejoined: Dictionary = await settle(city, approach, "high")
		expect(rejoined.idle and rejoined.chunks == cutoff.chunks, "detached city can resume")
		city.free()
	if failures.is_empty():
		print("PASS resident world")
	quit(0 if failures.is_empty() else 1)

func frame(x: int, y: int, z: int) -> Dictionary:
	return {"player":{"x":x*256,"y":y*256,"z":z*256},"gates":["open"],"tick":10}

func settle(city, pose: Dictionary, quality: String) -> Dictionary:
	var report: Dictionary
	for i in 800:
		report = city.present(pose, [], quality)
		if report.get("idle",true):
			return report
		await process_frame
	expect(false, "worker starvation")
	return report

# Observe the courier's soles and surrounding rim independently of the report.
func transforms(city: Node) -> Array:
	var result := []
	for n in city.find_children("*","MeshInstance3D",true,false):
		result.append(n.global_transform)
	return result

func check_feet(city: Node, at: Vector3):
	var normal := Vector3(0,8,-1).normalized()
	var contact := INF
	var ring := false
	for n in city.find_children("*","MeshInstance3D",true,false):
		if n.mesh is TorusMesh:
			ring = n.global_basis.y.is_equal_approx(normal)
		if n.mesh is BoxMesh and n.global_position.distance_to(at) < 0.85:
			if not is_equal_approx(n.scale.y,0.036):
				continue
			for i in 8:
				var point: Vector3 = n.global_transform*n.mesh.get_aabb().get_endpoint(i)
				contact = minf(contact, (point-at).dot(normal))
	expect(ring, "link 31 marker follows the 1:8 incline")
	expect(absf(contact)<0.002, "lowest sole corner touches ramp")

func check_harbor(pads: Array):
	var kit = load("res://frontage.gd")
	var piles := 0
	var boats := 0
	for key in [Vector2i(1,-1),Vector2i(1,0)]:
		var scene = kit.bake({"key":key},pads)
		for k in scene.rows:
			if k.x != 6:
				continue
			var buffer: PackedFloat32Array = scene.rows[k]
			for begin in range(0,buffer.size(),16):
				var bottom := buffer[begin+7] - buffer[begin+5]*0.5
				var top := buffer[begin+7] + buffer[begin+5]*0.5
				if bottom < -4.0 and top > -4.0:
					if top > 2.0:
						piles += 1
					else:
						boats += 1
	expect(piles >= 36 and boats >= 4,"all harbor piles and four hulls intersect the water")

func frontages(city: Node, index: int) -> Array:
	var levels := []
	for n in city.find_children("*","MultiMeshInstance3D",true,false):
		if n.is_visible_in_tree() and n.get_meta("district",-1)==index:
			var detail := int(n.get_meta("level",-1))
			if not levels.has(detail):
				levels.append(detail)
	return levels
