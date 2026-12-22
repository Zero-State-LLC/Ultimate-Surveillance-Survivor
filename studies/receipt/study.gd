extends RefCounted
## Service Seam attack study. One Courier, one stationary Vendor, one shot.
const Movement := preload("res://movement.gd")
const World := preload("res://world_recipe.gd")
const Contact := preload("res://contact.gd")
const Roles := preload("res://roles.gd")
const STUDY := "uss-study-receipt-001"
const START := 1705
const ARMED_LIFE := 480
const FUSE := 30
const LIMIT := 1800
var _movement := Movement.new()
var _contact := Contact.new()
var _roles := Roles.new()
var _state := {}
var _recipe := {}

func recipe() -> Dictionary:
	return _recipe.duplicate(true)

func snapshot() -> Dictionary:
	return _state.duplicate(true)

func digest() -> String:
	return JSON.stringify(_state).sha256_text()

static func command(tick: int, x := 0, z := 0, dodge := false) -> Dictionary:
	return {"tick":tick, "moveX":x, "moveZ":z, "dodge":dodge,
		"interact":false, "targetCycle":false, "choiceId":null}

func reset(attack: String) -> Dictionary:
	if attack not in ["disk","mine"]:
		return {"ok":false, "error":"InvalidAttack"}
	var world := World.compile(World.civic_request("20261212","standard"))
	if not world.ok:
		return world
	var move := _movement.reset(Movement.identity_for(world),world.recipe)
	if not move.ok:
		return move
	# Enter via the two open ramps. Never patch a replay or teleport the Courier.
	for tick in range(1,START+1):
		var east := tick <= 106 or tick >= 960
		move = _movement.step(command(tick,127 if east else 0,0 if east else 127))
		if not move.ok:
			return move
	_recipe = world.recipe
	_state = move.snapshot
	_state.study = STUDY
	_state.attack = attack
	_state.contact = _contact.reset(world.recipe)
	_state.phase = "waiting"
	_state.terminal = ""
	_state.gate = world.recipe.slots.filter(func(slot): return slot.kind == "serviceGate")[0]
	_state.hazard = {}
	var vendor := {"id":"125", "kind":"victorianVendor", "x":512, "y":1024,
		"z":15360, "surface":"24", "ready":0, "aware":true, "disruptedUntil":0, "hp":1}
	_state.pulse = {"hp":100,"nextId":126,"enemies":[vendor],"forecasts":[]}
	_roles.reset(world.recipe,"normal")
	return {"ok":true,"snapshot":snapshot(),"events":[]}

func _phase(events: Array, phase: String, kind: String, order: int):
	_state.phase = phase
	var f: Dictionary = _state.hazard
	var index := events.size()
	events.append({"tick":_state.tick,"phase":order,"ordinal":index,"insertionSeq":index,
		"eventType":kind,"primaryId":f.sourceId,"secondaryId":_state.player.id,
		"payload":f.duplicate()})

func _place(events: Array):
	# Divert the one real, eligible lob before publishing its warning. The stock
	# attack is never left in the damage queue alongside its replacement.
	var f: Dictionary = _state.pulse.forecasts.pop_back()
	events.pop_back()
	f.x = -256
	f.z = 16384
	f.armTick = f.hitTick
	f.expiresTick = f.armTick + ARMED_LIFE
	f.erase("hitTick")
	f.erase("endTick")
	_state.hazard = f
	_phase(events,"arming","placement",4)

func _trigger(events: Array):
	var f: Dictionary = _state.hazard
	var p: Dictionary = _state.player
	if p.surface != f.surface or not Roles.in_segment(f,f,p,f.radius):
		return
	f.hitTick = _state.tick + FUSE
	f.endTick = f.hitTick
	_state.pulse.forecasts.append(f)
	_phase(events,"triggered","warning",4)

func _finish(events: Array):
	var p: Dictionary = _state.player
	var gate: Dictionary = _state.gate
	if p.surface != gate.surface:
		_state.terminal = "left"
	elif Roles.in_segment(gate,gate,p,gate.radius):
		_state.terminal = "arrived"
	elif _state.tick >= START + LIMIT:
		_state.terminal = "timeout"
	else:
		return
	if _state.hazard:
		_phase(events,"bypassed","bypassed",10)
		_state.hazard = {}
		_state.pulse.forecasts.clear()
	var index := events.size()
	events.append({"tick":_state.tick,"phase":10,"ordinal":index,"insertionSeq":index,
		"eventType":_state.terminal,"primaryId":p.id,"secondaryId":gate.id,
		"payload":{"hp":_state.pulse.hp}})

func step(input: Variant) -> Dictionary:
	if _state.is_empty() or _state.terminal:
		return {"ok":false,"error":"Terminal"}
	var move := _movement.step(input)
	if not move.ok:
		return move
	_state.merge(move.snapshot,true)
	var events: Array = move.events
	var tick: int = _state.tick
	if _state.phase == "arming" and tick == _state.hazard.armTick:
		_phase(events,"armed","armed",4)
	if _state.phase == "armed" and tick == _state.hazard.expiresTick:
		_phase(events,"expired","expired",4)
		_state.hazard = {}
	if _state.phase == "armed":
		_trigger(events)
	_roles.step(tick,_state.player,_state.pulse,events)
	if _state.phase == "waiting" and _state.pulse.forecasts:
		if _state.attack == "mine":
			_place(events)
		else:
			_state.phase = "triggered"
			_state.hazard = _state.pulse.forecasts[0]
	elif _state.phase == "triggered" and _state.pulse.forecasts.is_empty():
		_state.outcome = events.back().eventType
		_phase(events,"spent","spent",5)
		_state.hazard = {}
	_state.pulse.enemies[0].aware = false
	var reading := _contact.step(tick,_state.player,{},0,{"branch":"ghostStep","syncEligible":false},events)
	_state.contact = reading.snapshot
	for fact in reading.events:
		fact.ordinal = events.size()
		fact.insertionSeq = events.size()
		events.append(fact)
	_finish(events)
	return {"ok":true,"snapshot":snapshot(),"events":events}
