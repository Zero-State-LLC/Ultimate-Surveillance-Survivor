extends RefCounted
## Grid Junction. All authority remains in the encounter clock.
const Model := preload("res://daemon.gd")
const DISRUPT_TICKS := 30
const KIND := "improperSearchDaemon"
const Moderate := preload("res://moderate.gd")
var model: Model = Model.new()
var second := false
var bounds := {}
var solids := []
var kind := KIND
var actor := {}
var warning := {}
var facts := []
var status := "waiting"
var relay: Dictionary
var court: Dictionary
var hold := 0

func _init(recipe: Dictionary,difficulty: String, final := false):
	second = final
	if second:
		kind = "algorithmicModerate"
		model = Moderate.new()
		bounds = recipe.surfaces[5].duplicate()
		solids = recipe.solids.filter(func(wall): return wall.surface == bounds.id and wall.until != "daemon").duplicate(true)
	model.reset(difficulty)
	for slot in recipe.slots:
		if slot.kind == ("moderate" if second else "daemon"):
			relay = slot.duplicate()
		if slot.kind == ("phoenixSteps" if second else "moderate"):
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
		actor = {"kind":kind,"id":str(live.nextId),"role":"boss","mode":"pursuit","surface":relay.surface,
			"x":relay.x,"y":relay.y,"z":relay.z,"hp":hp,"maxHp":hp,"aware":true,
			"disruptedUntil":0,"markedUntil":0,"ready":0,"carry":0,"stillUntil":0}
		live.nextId += 1
		live.enemies.append(actor)
		status = "active"
		director.start_boss(relay.surface,tick,events)
		facts.append({"kind":"engaged"})
	if status == "active":
		model.begin_tick(tick,facts)
		if second:
			actor.fast = model.snapshot().policy == "liberties"
			actor.charging = warning.get("charge",false)

func hit(tick: int,damage: int) -> int:
	return model.hit(tick,damage,facts)

func resolve(tick: int,p: Dictionary,live: Dictionary,command: Dictionary,roles,director,events: Array):
	if status != "active":
		return
	var active := model.snapshot()
	var channel: bool = command.interact and not command.targetCycle and near(p,2) and active.relayOpen
	hold = hold+1 if channel and live.lastDamage.get("tick",0)!=tick else 0
	var source := actor
	if second:
		source = actor.duplicate()
		source.solids = solids
		source.bounds = bounds
	model.step(tick,p,source,hold==DISRUPT_TICKS,facts)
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
				warning.merge({"kind":kind,"hitTick":warning.dueTick,"id":str(live.nextId),"projectile":false})
				live.nextId += 1
				if warning.shape == "line":
					warning.frontX = warning.originX
					warning.frontZ = warning.originZ
					warning.endTick = warning.hitTick
				roles._emit(events,tick,4,"warning",warning)
			"charge":
				actor.x = fact.x
				actor.z = fact.z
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
				roles._emit(events,tick,5,("moderate" if second else "daemon")+fact.kind.left(1).to_upper()+fact.kind.substr(1),{"sourceId":actor.id,"fact":fact})
	facts.clear()
	if not after.forecast or not live.hp:
		warning = {}
	if not after.hp and live.hp:
		status = "defeated"
		live.protectedUntil = tick+121
		director.end_boss(tick,live,events,second)
