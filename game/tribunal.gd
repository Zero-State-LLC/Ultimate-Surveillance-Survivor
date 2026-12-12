extends RefCounted
## Grid Junction. All authority remains in the encounter clock.
const Model := preload("res://daemon.gd")
const KIND := "improperSearchDaemon"
var model := Model.new()
var actor := {}
var warning := {}
var facts := []
var status := "waiting"
var relay: Dictionary
var court: Dictionary
var hold := 0

func _init(recipe: Dictionary,difficulty: String):
	model.reset(difficulty)
	for slot in recipe.slots:
		if slot.kind == "daemon":
			relay = slot.duplicate()
		if slot.kind == "moderate":
			court = slot.duplicate()

func snapshot() -> Dictionary:
	var s := model.snapshot()
	s.merge({"status":status,"target":court if status=="defeated" else relay,"relay":relay,"hold":hold})
	return s

func near(p: Dictionary,meters: int) -> bool:
	var x: int = p.x-relay.x
	var z: int = p.z-relay.z
	return p.surface == relay.surface and x*x+z*z <= meters*meters*65536

func begin(tick: int,p: Dictionary,live: Dictionary,director,events: Array):
	facts.clear()
	if status == "waiting" and near(p,5):
		var hp: int = model.snapshot().hp
		actor = {"kind":KIND,"id":str(live.nextId),"role":"boss","mode":"pursuit","surface":relay.surface,
			"x":relay.x,"y":relay.y,"z":relay.z,"hp":hp,"maxHp":hp,"aware":true,
			"disruptedUntil":0,"markedUntil":0,"ready":0,"carry":0,"stillUntil":0}
		live.nextId += 1
		live.enemies.append(actor)
		status = "active"
		director.start_boss(relay.surface,tick,events)
		facts.append({"kind":"engaged"})
	if status == "active":
		model.begin_tick(tick,facts)

func hit(tick: int,damage: int) -> int:
	return model.hit(tick,damage,facts)

func resolve(tick: int,p: Dictionary,live: Dictionary,command: Dictionary,roles,director,events: Array):
	if status != "active":
		return
	var active := model.snapshot()
	var channel: bool = command.interact and not command.targetCycle and near(p,2) and active.relayOpen
	hold = hold+1 if channel and live.lastDamage.get("tick",0)!=tick else 0
	model.step(tick,p,actor,hold==30,facts)
	flush(tick,p,live,roles,director,events)

# Node impacts can add a phase transition after the hostile pulse resolves.
func flush(tick: int,p: Dictionary,live: Dictionary,roles,director,events: Array):
	var after := model.snapshot()
	if not after.relayOpen:
		hold = 0
	for fact in facts:
		match fact.kind:
			"warning":
				warning = fact.forecast.duplicate()
				warning.merge({"kind":KIND,"hitTick":warning.dueTick,"id":str(live.nextId),"projectile":false})
				live.nextId += 1
				roles._emit(events,tick,4,"warning",warning)
			"pulse":
				if live.hp:
					if p.invulnerableTicks:
						roles._emit(events,tick,5,"evaded",warning)
					else:
						roles._hit(tick,warning,live,events)
						if not live.hp:
							live.forecasts.clear()
							roles._emit(events,tick,7,"death",live.lastDamage)
			"summon":
				director.summon(fact.count)
			"hit","defeat":
				continue
			_:
				roles._emit(events,tick,5,"daemon"+fact.kind.capitalize(),{"sourceId":actor.id,"fact":fact})
	facts.clear()
	if not after.forecast or not live.hp:
		warning = {}
	if not after.hp and live.hp:
		status = "defeated"
		live.protectedUntil = tick+121
		director.end_boss(tick,live,events)
