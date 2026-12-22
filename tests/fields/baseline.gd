extends SceneTree
## CS-1B A03, A04, A07. Reproduce the 001 world used by both original rulesets.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const Contact := preload("res://contact.gd")
const Nodes := preload("res://nodes.gd")


func compile_seed(seed: int, mode: String) -> Dictionary:
	return World.compile({"generatorVersion":"uss-worldgen-001", "arenaVersion":"uss-civic-seam-001",
		"seed":str(seed), "mode":mode, "sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT})


func initial_layouts() -> bool:
	var layouts := {}
	var pairs := 0
	var overlaps := 0
	var gap := 1 << 30
	var outside := 0
	var recipes := 0
	for mode in ["quick", "standard", "daily"]:
		for seed in 100:
			var world := compile_seed(seed, mode)
			if not world.ok:
				print("FAIL ", mode, seed, world)
				return false
			recipes += 1
			var cameras: Array = Contact.new().reset(world.recipe).cameras
			layouts[JSON.stringify(cameras).sha256_text()] = true
			var relay: Dictionary = world.recipe.sockets.filter(func(p): return p.id == "79")[0]
			var in_plaza := false
			for i in cameras.size():
				var a: Dictionary = cameras[i]
				if a.surface == relay.surface:
					for rect in a.field:
						if rect.x0 <= relay.x and relay.x <= rect.x1 and rect.z0 <= relay.z and relay.z <= rect.z1:
							in_plaza = true
				for j in range(i + 1, cameras.size()):
					var b: Dictionary = cameras[j]
					if a.surface != b.surface:
						continue
					pairs += 1
					var intersect := false
					for p in a.field:
						for q in b.field:
							if maxi(p.z0, q.z0) <= mini(p.z1, q.z1):
								var distance := maxi(q.x0 - p.x1, p.x0 - q.x1)
								gap = mini(gap, distance)
								intersect = intersect or distance <= 0
					overlaps += int(intersect)
			outside += int(not in_plaza)
	var measured := [recipes, layouts.size(), pairs, overlaps, gap, outside]
	print("001 [recipes, layouts, pairs, overlaps, minGapQ8, plazaOutside] ", measured)
	return measured == [300, 1, 2100, 0, 4096, 300]


func at_socket(interact: bool) -> Dictionary:
	var recipe: Dictionary = compile_seed(0, "standard").recipe
	var player: Dictionary = recipe.sockets.filter(func(p): return p.id == "71")[0].duplicate()
	player.id = "124"
	var nodes := Nodes.new()
	var contact := Contact.new()
	nodes.reset(recipe)
	contact.reset(recipe, true)
	var trail := []
	for tick in range(1, 91):
		var result := nodes.step(tick, player, {"interact":interact, "targetCycle":false}, false)
		var seen := contact.step(tick, player, result.disabled)
		for event in result.events + seen.events:
			if event.eventType.begins_with("alert") or event.eventType == "nodeSuppressed":
				trail.append([tick, event.eventType, event.primaryId, event.secondaryId, event.payload.get("sequence", 0)])
	return {"trail":trail, "exposure":contact.snapshot().exposure}


func _initialize():
	var ok := initial_layouts()
	var held := at_socket(true)
	var idle := at_socket(false)
	print("001 socket 71 held ", held, " idle ", idle)
	var expected := [
		[34, "alertEmitted", "71", "71", 1],
		[46, "alertDelivered", "71", "73", 1],
		[58, "alertDelivered", "73", "76", 1],
		[59, "alertEmitted", "71", "71", 2],
		[60, "nodeSuppressed", "71", "124", 0],
		[60, "alertDropped", "71", "73", 2],
		[70, "alertDelivered", "76", "79", 1],
		[82, "alertDelivered", "79", "82", 1]]
	ok = ok and held.trail == expected and held.exposure == 166 and idle.exposure == 264
	print("PASS 001 field and report audit" if ok else "FAIL old-world measurements changed")
	quit(0 if ok else 1)
