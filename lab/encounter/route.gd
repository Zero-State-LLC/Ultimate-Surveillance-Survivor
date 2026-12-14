extends RefCounted
## This developer challenge is an isolated encounter. No ranked run or save state.
const Kernel := preload("res://encounter.gd")
const Source := preload("res://world_source.gd")
const World := preload("res://world_recipe.gd")
var kernel := Kernel.new()
var world: Dictionary
var state: Dictionary
var events := []
signal accepted(command: Dictionary, decision: String)

func begin(seed: String, network := false) -> bool:
	return _start(seed, network, false, "civicPulse", "normal")

func patrol(seed: String, kit: String, difficulty: String, density := false) -> bool:
	return _start(seed, true, true, kit, difficulty, false, false, false, false, false, "standard", density)

func workshop(seed: String, kit: String, difficulty: String, density := false) -> bool:
	return _start(seed,true,true,kit,difficulty,true,false,false,false,false,"standard",density)

func contracts(seed: String, kit: String, difficulty: String, density := false) -> bool:
	return _start(seed,true,true,kit,difficulty,true,true,false,false,false,"standard",density)

func daemon(seed: String, kit: String, difficulty: String, density := false) -> bool:
	return _start(seed,true,true,kit,difficulty,true,true,true,false,false,"standard",density)

func moderate(seed: String, kit: String, difficulty: String, density := false) -> bool:
	return _start(seed,true,true,kit,difficulty,true,true,true,true,false,"standard",density)

func extraction(seed: String, kit: String, difficulty: String, density := false) -> bool:
	return _start(seed,true,true,kit,difficulty,true,true,true,true,true,"standard",density)

func operation(mode: String, seed: String, kit: String, difficulty: String, density := false) -> bool:
	return _start(seed,true,true,kit,difficulty,true,true,true,true,true,mode,density)

func _start(seed: String, network: bool, squads: bool, kit: String, difficulty: String, upgrades := false, objectives := false, boss := false, court := false, exits := false, mode := "standard", density := false) -> bool:
	var w := World.compile({"generatorVersion":Source.TUNING.generatorVersion,
		"arenaVersion":Source.TUNING.arenaVersion,"seed":seed,"mode":mode,
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT})
	if not w.ok:
		return false
	var reply := kernel.reset(Kernel.Movement.identity_for(w,kit,difficulty,density), w.recipe, network,squads,upgrades,objectives,boss,court,exits)
	if not reply.ok:
		return false
	world = w
	state = reply.snapshot
	events.clear()
	return true

func clock() -> int:
	return state.tick

func complete() -> bool:
	return state.terminal != ""

func move(command: Dictionary, decision := "") -> bool:
	events = []
	if complete() or (clock() == 0 and not decision and not (command.moveX or command.moveZ or command.dodge or command.interact or command.targetCycle)):
		return false
	var input := command.duplicate()
	input["tick"] = clock()+1
	var reply := kernel.step(input,decision)
	if not reply.ok:
		if state.has("build"):
			return false
		push_error("Encounter rejected input " + str(reply.error))
		return false
	state = reply.snapshot
	events = reply.events
	accepted.emit(input,decision)
	return true
