extends SceneTree
## CS-1B. Integer fields and playability through admitted World, Nodes and Contact.
const World := preload("res://world_recipe.gd")
const Contact := preload("res://contact.gd")
const Nodes := preload("res://nodes.gd")
const U := 256
var failures := 0


func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)


func pose(pad: Dictionary, x: int, z: int) -> Dictionary:
	return {"id":"124", "surface":pad.id, "x":pad.x+x, "y":pad.y, "z":pad.z+z}


func seen(frame: Dictionary) -> Array:
	var ids := []
	for camera in frame.cameras:
		if camera.contact:
			ids.append(camera.id)
	return ids


func crossing(recipe: Dictionary):
	var sim := Contact.new()
	sim.reset(recipe, true)
	var transit: Dictionary = recipe.surfaces[1]
	var first := sim.step(1, pose(transit, 0, -10*U), {})
	var seam := sim.step(2, pose(transit, 0, -7*U), {})
	var second := sim.step(3, pose(transit, 0, -3*U), {})
	check(seen(first.snapshot) == ["74"] and seen(seam.snapshot) == [] and seen(second.snapshot) == ["75"],
		"A03 narrow opposing Traffic Readers with an open seam")
	var plaza: Dictionary = recipe.surfaces[2]
	var relay: Dictionary = recipe.sockets[8]
	check(relay.id == "79" and relay.kind == "relay" and relay.surface == plaza.id and relay.x == 0 and relay.z == 6*U
		and recipe.slots[3].target == "85", "A09 Plaza relay and Grid disruption remain distinct")
	sim.reset(recipe, true)
	var both := sim.step(1, pose(plaza, 0, 6*U), {})
	var one := sim.step(2, pose(plaza, 3*U + 1, 6*U), {})
	check(seen(both.snapshot) == ["77","78"] and both.snapshot.exposure == 4 and both.events.size() == 2
		and both.events[0].primaryId == "77" and both.events[1].primaryId == "78"
		and seen(one.snapshot) == ["78"] and one.snapshot.exposure == 6,
		"A03 local brass rosettes overlap and resolve in camera ID order")


func pocket(recipe: Dictionary):
	var sim := Contact.new()
	sim.reset(recipe, true)
	var pad: Dictionary = recipe.surfaces[0]
	var start := sim.step(1, pose(pad, -8*U, 0), {})
	var exposed := sim.step(2, pose(pad, -8*U, -4*U), {})
	var back := sim.step(3, pose(pad, -8*U, -U), {})
	check(seen(start.snapshot) == [] and seen(exposed.snapshot) == ["71"] and seen(back.snapshot) == []
		and back.snapshot.cameras[0].confidence == 6, "A03 enter at the HVAC corner, break contact behind it")
	var side := sim.step(4, pose(pad, 12*U, -11*U), {})
	var obscured := sim.step(5, pose(pad, 12*U, -14*U), {})
	check(seen(side.snapshot) == ["72"] and seen(obscured.snapshot) == [], "A03 mist masks Storefront contact")


func _initialize():
	var world := World.compile(World.civic_request("0", "standard"))
	if not world.ok:
		print("FAIL civic recipe ", world)
		quit(1)
		return
	var recipe: Dictionary = world.recipe
	check(recipe.request.generatorVersion == "uss-worldgen-002" and recipe.request.arenaVersion == "uss-civic-seam-002"
		and World.validate(recipe) == world, "A04 opt-in civic recipe")
	var mixed: Dictionary = recipe.request.duplicate()
	mixed.arenaVersion = "uss-civic-seam-001"
	check(not World.compile(mixed).ok, "A12 no old arena on new generator")
	crossing(recipe)
	pocket(recipe)
	quit(1 if failures else 0)
