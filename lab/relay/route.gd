extends RefCounted
## This developer challenge observes movement only. No ranked run or save state.
const Kernel := preload("res://movement.gd")
const Source := preload("res://world_source.gd")
const World := preload("res://world_recipe.gd")
const ORDER := [0,1,3,2,4]
const RADIUS := 320 # 1.25 m on the deck
var kernel := Kernel.new()
var world: Dictionary
var state: Dictionary
var reached := 0
var splits: Array[int] = []
var events := []

func begin(seed: String) -> bool:
	var w := World.compile({"generatorVersion":Source.TUNING.generatorVersion,
		"arenaVersion":Source.TUNING.arenaVersion,"seed":seed,"mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT})
	if not w.ok:
		return false
	var reply := kernel.reset(Kernel.identity_for(w), w.recipe)
	if not reply.ok:
		return false
	world = w
	state = reply.snapshot
	splits.clear()
	events.clear()
	reached = 0
	return true

func clock() -> int:
	return state.tick

func complete() -> bool:
	return reached == ORDER.size()

func target(index: int) -> Dictionary:
	return world.recipe.surfaces[ORDER[index]]

func title(index: int) -> String:
	return world.recipe.districts[ORDER[index]].name

func distance_to_mark(index: int) -> float:
	var mark := target(index)
	return Vector2(state.player.x - mark.x, state.player.z - mark.z).length() / 256.0

func move(axis: Vector2i, dodge: bool) -> bool:
	events = []
	if complete() or (clock() == 0 and axis == Vector2i.ZERO and not dodge):
		return false
	var reply := kernel.step({"tick":state.tick + 1, "moveX":axis.x, "moveZ":axis.y,
		"interact":false,"targetCycle":false,"dodge":dodge,"choiceId":null})
	if not reply.ok:
		push_error("Relay rejected command " + str(reply.error))
		return false
	state = reply.snapshot
	events = reply.events
	var p: Dictionary = state.player
	var goal := target(reached)
	var x: int = p.x - goal.x
	var z: int = p.z - goal.z
	if p.surface == goal.id and x*x + z*z <= RADIUS*RADIUS:
		reached += 1
		splits.append(clock())
		return true
	return false
