extends SceneTree
## U-17 / A06, A09, A10. Only the full objective graph admits other modes.
const Kernel := preload("res://encounter.gd")
const Source := preload("res://world_source.gd")
const World := preload("res://world_recipe.gd")


func world_for(mode: String) -> Dictionary:
	return World.compile({"generatorVersion":Source.TUNING.generatorVersion,
		"arenaVersion":Source.TUNING.arenaVersion,"seed":"20261212","mode":mode,
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT})


func admission(mode: String) -> bool:
	var world := world_for(mode)
	if not world.ok:
		return false
	var kernel := Kernel.new()
	var identity := Kernel.identity_for(world)
	var result := kernel.reset(identity, world.recipe, true,true,true,true,true,true,true)
	if not result.ok:
		push_error("%s extraction rejected %s" % [mode, result.error])
		return false
	var state: Dictionary = result.snapshot
	var gates := ["open","quick"] if mode == "quick" else ["open"]
	if state.gates != gates or state.contracts.core != "cache" or state.extraction.routes != []:
		return false
	if state.identity != identity or state.build.mode != mode:
		return false
	var initial := kernel.digest()
	if mode != "standard":
		for depth in 7:
			var partial := kernel.reset(identity, world.recipe, depth>0,depth>1,depth>2,depth>3,depth>4,depth>5,false)
			var gap := kernel.reset(identity, world.recipe, depth!=0,depth!=1,depth!=2,depth!=3,depth!=4,depth!=5,depth!=6)
			if partial.get("error") != "InvalidIdentity" or gap.get("error") != "InvalidIdentity":
				return false
		if kernel.reset(identity, world_for("standard").recipe, true,true,true,true,true,true,true).ok:
			return false
	if mode == "daily":
		for difficulty in ["assist","hard"]:
			var invalid := Kernel.Movement.identity_for(world,"chorus",difficulty)
			if kernel.reset(invalid,world.recipe,true,true,true,true,true,true,true).get("error") != "InvalidIdentity":
				return false
	return initial == kernel.digest()


func rewards(mode: String, count: int) -> bool:
	var choices := Kernel.Choices.new()
	choices.reset("20261212", mode)
	if not choices.offer("branch") or not choices.pick("signalJammer"):
		return false
	if not choices.offer("specialization") or not choices.pick("deadAir"):
		return false
	for i in count:
		if not choices.has_milestone() or not choices.offer("perk", true, false):
			return false
		if not choices.pick(choices.snapshot().options.front()):
			return false
	return not choices.has_milestone() and not choices.offer("perk", true, false) \
		and choices.offer("optional", true, false) and choices.pick("heal")


func _initialize():
	for mode in ["standard","quick","daily"]:
		if not admission(mode):
			push_error("Mode admission failed for " + mode)
			quit(1)
			return
		if not rewards(mode, 1 if mode == "quick" else 2):
			push_error("Milestone budget failed for " + mode)
			quit(1)
			return
	print("PASS mode kernel")
	quit()
