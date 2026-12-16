extends SceneTree
## U-10 / A09. Exercise objective progression against admitted world slots.
const Contracts := preload("res://contracts.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
var failed := false
var recipe: Dictionary
var slots := {}


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func _initialize():
	var world := World.compile({"mode":"standard", "seed":"0", "sourceDigest":Source.SOURCE,
		"contentDigest":Source.CONTENT, "arenaVersion":Source.TUNING.arenaVersion,
		"generatorVersion":Source.TUNING.generatorVersion})
	recipe = world.recipe
	for slot in recipe.slots:
		slots[slot.kind] = slot
	for test in [cache, pulse, disrupt, sides, rescue]:
		check(test.call() == true, "incomplete " + str(test.get_method()))
	print("U-10 model ", "FAIL" if failed else "PASS")
	quit(int(failed))


func cache():
	var model := Contracts.new()
	var input := recipe.duplicate(true)
	check(model.reset(input), "admitted world")
	input.slots[1].x += 1
	model.snapshot().target.x += 1
	check(model.snapshot().target == slots.cache, "detached slot")
	check(not model.reset(input) and model.snapshot().target == slots.cache, "reject substituted slot")
	var player: Dictionary = slots.cache.duplicate()
	player.x += 512
	for tick in range(1, 240):
		model.step(tick, player, [], false, "")
	check(model.snapshot().hold == 239, "cache boundary inclusive")
	player.z += 1
	model.step(240, player, [], false, "")
	check(model.snapshot().hold == 0, "leaving resets cache")
	player = slots.cache.duplicate()
	player.surface = slots.pulse.surface
	model.step(241, player, [], false, "")
	check(model.snapshot().hold == 0, "wrong surface")
	for tick in range(242, 481):
		model.step(tick, slots.cache, [], false, "")
	check(model.step(481, slots.cache, [], false, "") == [
		{"kind":"coreComplete", "objective":"cache"}], "240 consecutive ticks")
	check(model.snapshot().target == slots.pulse and model.snapshot().hold == 0, "pulse follows cache")
	return true


func through_pulse(model):
	check(model.reset(recipe), "fresh contract")
	for tick in range(1, 241):
		model.step(tick, slots.cache, [], false, "")
	check(model.step(241, slots.cache, [], true, "") == [], "travel before wave one")
	for pair in [[242,1], [423,2], [604,3]]:
		var tick: int = pair[0]
		var location: Dictionary = slots.pulse if tick == 242 else slots.rescue
		check(model.step(tick, location, [], tick != 423, "") == [
			{"kind":"waveRequested", "objective":"pulse", "wave":pair[1]}], "wave " + str(pair[1]))
		var end := 423 if tick == 242 else 604
		for wait in range(tick + 1, end):
			var here: Dictionary = slots.cache if wait == 422 else slots.pulse
			check(model.step(wait, here, [], wait == 243, "") == [], "wait for spacing, clearance and return")
	check(model.step(605, slots.cache, [], false, "") == [], "third wave pending")
	check(model.step(606, slots.cache, [], true, "") == [
		{"kind":"coreComplete", "objective":"pulse"}], "last wave defeated")


func pulse():
	var model := Contracts.new()
	through_pulse(model)
	check(model.snapshot().target == slots.disrupt, "relay follows pulse")
	return true


func disrupt():
	var model := Contracts.new()
	var network := preload("res://nodes.gd").new()
	var player: Dictionary = slots.disrupt.duplicate()
	player.id = "124"
	var complete := [{"kind":"coreComplete", "objective":"disrupt"}]
	for destroy in [false, true]:
		through_pulse(model)
		var nodes: Array = network.reset(recipe).nodes
		nodes[2].status = "destroyed"
		check(model.step(607, player, nodes, false, "") == [], "wrong relay")
		for tick in range(608, 786):
			nodes = network.step(tick, player, {"interact":true, "targetCycle":false}, false).snapshot.nodes
			check(model.step(tick, player, nodes, false, "") == [], "suppression incomplete")
		check(model.snapshot().hold == 119, "119 suppressed ticks")
		if destroy:
			for node in nodes:
				if node.id == slots.disrupt.target:
					node.status = "active"
			model.step(786, player, nodes, false, "")
			check(model.snapshot().hold == 0, "reactivation interrupts")
			for node in nodes:
				if node.id == slots.disrupt.target:
					node.status = "destroyed"
			check(model.step(787, player, nodes, false, "") == complete, "destroyed relay")
		else:
			check(model.step(786, player, nodes, false, "") == complete, "120 suppressed ticks")
		check(model.snapshot().cleared == ["cache", "pulse", "disrupt"], "ordered core history")
		check(model.snapshot().core == "done" and model.step(788, player, nodes, false, "") == [], "once")
	return true


func sides():
	var model := Contracts.new()
	check(model.reset(recipe), "side reset")
	check(model.step(1, slots.cache, [], false, "accept") == [
		{"kind":"sideAccepted", "objective":"token"}], "accept token")
	for tick in range(2, 1200):
		model.step(tick, slots.cache, [], false, "")
	check(model.snapshot().remaining == 1, "one tick left")
	check(model.step(1200, slots.cache, [], false, "") == [
		{"kind":"sideFailed", "objective":"token"}], "timeout")
	check(model.snapshot().sideState == "failed" and model.snapshot().core == "pulse", "independent core")
	model.step(1201, slots.cache, [], false, "")
	check(model.snapshot().side == "rescue", "next side")
	check(model.step(1202, slots.rescue, [], false, "decline") == [
		{"kind":"sideDeclined", "objective":"rescue"}], "decline")
	model.step(1203, slots.restore, [], false, "")
	model.step(1204, slots.cache, [], false, "accept")
	for tick in range(1205, 2403):
		model.step(tick, slots.cache, [], false, "")
	check(model.step(2403, slots.restore, [], false, "") == [
		{"kind":"sideComplete", "objective":"restore"}], "success on last tick")
	check(model.snapshot().sideState == "complete", "visible completion")
	check(model.step(2404, slots.restore, [], false, "") == [], "no repeated reward")
	check(model.snapshot().side == "" and model.snapshot().history == {
		"token":"failed", "rescue":"declined", "restore":"complete"}, "all decisions retained")
	return true


func rescue():
	var model := Contracts.new()
	check(model.reset(recipe), "rescue reset")
	check(model.step(1, slots.token, [], false, "accept") == [
		{"kind":"sideAccepted", "objective":"token"},
		{"kind":"sideComplete", "objective":"token"}], "pickup on acceptance")
	model.step(2, slots.token, [], false, "")
	var player: Dictionary = slots.rescue.duplicate()
	check(model.step(3, player, [], false, "accept") == [
		{"kind":"sideAccepted", "objective":"rescue"},
		{"kind":"rescueStarted", "objective":"rescue"}], "escorting is not completion")
	check(model.snapshot().sideTarget == slots.refuge, "retarget to refuge")
	# Walk 80 m via the open ramp at a conservative 19 Q8 units per tick.
	var ground := preload("res://traversal.gd").new(recipe, ["open"])
	var tick := 3
	var facts := []
	for leg in [[108,19,0], [862,0,19], [108,-19,0]]:
		for i in leg[0]:
			tick += 1
			check(ground.sweep(player, leg[1], leg[2]).is_empty(), "open route")
			facts.append_array(model.step(tick, player, [], false, ""))
	check(facts == [{"kind":"sideComplete", "objective":"rescue"}], "refuge reached within timer")
	return true
