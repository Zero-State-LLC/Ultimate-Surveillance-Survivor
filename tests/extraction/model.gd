extends SceneTree
## U-14 / A09, A10, A12. One step per living tick on an admitted recipe.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const LOCKED := {"routes":[], "active":"", "hold":0, "won":false}
var failed := false
var recipe: Dictionary
var slots := {}


func check(ok: bool, label: String):
	if not ok:
		failed = true
		printerr("FAIL ", label)


func _initialize():
	if not ResourceLoader.exists("res://extraction.gd"):
		printerr("FAIL missing Extraction model")
		quit(1)
		return
	var world := World.compile({"mode":"standard", "seed":"0", "sourceDigest":Source.SOURCE,
		"contentDigest":Source.CONTENT, "arenaVersion":Source.TUNING.arenaVersion,
		"generatorVersion":Source.TUNING.generatorVersion})
	recipe = world.recipe
	for slot in recipe.slots:
		slots[slot.kind] = slot
	for test in [eligibility, occupancy, countdowns]:
		check(test.call() == true, "incomplete " + str(test.get_method()))
	if not failed:
		print("EXTRACTION_MODEL_OK")
	quit(int(failed))


func ready_state() -> Dictionary:
	return {"gates":["open","daemon","moderate"], "contracts":{"core":"done","history":{}},
		"player":slots.serviceGate.duplicate()}


func eligibility():
	var model = load("res://extraction.gd").new(recipe)
	for gate in ["daemon","moderate"]:
		var locked := ready_state()
		locked.gates.erase(gate)
		check(model.step(locked) == LOCKED, "missing " + gate)
	var state := ready_state()
	state.contracts.core = "disrupt"
	check(model.step(state) == LOCKED, "unfinished core")
	state.contracts.core = "done"
	state.contracts.history.token = "failed"
	var s: Dictionary = model.step(state)
	check(s.routes.size() == 1 and s.routes[0].kind == "phoenixSteps" and s.active == "",
		"primary guaranteed, locked service zone ignored")
	state.contracts.history.token = "complete"
	s = model.step(state)
	check(s.routes.size() == 2 and s.routes[1].kind == "transitExit", "token alone")
	state.contracts.history.clear()
	state.gates.append("restore")
	s = model.step(state)
	check(s.routes.size() == 2 and s.routes[1].kind == "serviceGate", "restore alone")
	return true


func occupancy():
	var input := recipe.duplicate(true)
	var model = load("res://extraction.gd").new(input)
	for slot in input.slots:
		slot.x += 1024
	var state := ready_state()
	state.gates.append("restore")
	state.player.x += 512
	var s: Dictionary = model.step(state)
	check(s.active == "serviceGate" and s.hold == 1, "edge counts on first tick")
	s.routes[1].radius = 0
	s.routes.clear()
	s.hold = 999
	s = model.step(state)
	check(s.routes[1].radius == 512 and s.hold == 2, "detached geometry and progress")
	state.player.z += 1
	s = model.step(state)
	check(s.active == "" and s.hold == 0 and not s.won, "outside disk by one squared unit")
	state.player = slots.serviceGate.duplicate()
	check(model.step(state).hold == 1, "fresh countdown after reentry")
	check(model.step(state).hold == 2, "consecutive occupancy")
	state.player = slots.phoenixSteps.duplicate()
	s = model.step(state)
	check(s.active == "phoenixSteps" and s.hold == 1, "direct switch starts fresh")
	state.player.surface = slots.serviceGate.surface
	s = model.step(state)
	check(s.active == "" and s.hold == 0, "same coordinates on another surface")
	return true


func countdowns():
	var state := ready_state()
	state.gates.append("restore")
	state.contracts.history.token = "complete"
	for row in [["phoenixSteps",300,3],["serviceGate",360,2],["transitExit",420,1]]:
		var model = load("res://extraction.gd").new(recipe)
		var slot: Dictionary = slots[row[0]]
		state.player = slot.duplicate()
		var original := state.duplicate(true)
		var s: Dictionary = model.step(state)
		check(s.routes.size() == 3 and s.routes.has({"kind":row[0],"required":row[1],"pressure":row[2],
			"surface":slot.surface,"x":slot.x,"y":slot.y,"z":slot.z,"radius":512}), "route " + row[0])
		for tick in range(1, row[1]):
			check(s.active == row[0] and s.hold == tick and not s.won, "in progress " + row[0])
			s = model.step(state)
		check(s.active == row[0] and s.hold == row[1] and s.won, "exact finish " + row[0])
		check(state == original, "unchanged encounter state")
	return true
