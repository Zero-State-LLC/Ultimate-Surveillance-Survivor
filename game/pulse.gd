extends RefCounted
## Residential encounter for an admitted Normal Civic Pulse run.
const CADENCE := 24
const REACH := 12 * 256
const PLAYER := "124"
const VENDOR := "victorianVendor"
var _s: Dictionary
var _solids: Array


func reset(recipe: Dictionary):
	var start: Dictionary = recipe.slots[0]
	_solids = recipe.solids.duplicate(true)
	_s = {"tick":0, "targetId":"", "lockId":"", "enemies":[], "hp":100, "lastDamage":{},
		"projectiles":[], "forecasts":[], "nextId":127, "ready":1,
		"focus":0, "focusId":"", "focusUntil":0, "sync":false, "syncUntil":0, "grantReady":1}
	for direction in [-1, 1]:
		_s.enemies.append({"id":str(125 + _s.enemies.size()), "kind":VENDOR,
			"x":start.x + 2048, "z":start.z + direction * 1536, "y":start.y,
			"surface":start.surface, "hp":46, "maxHp":46, "ready":1})


func snapshot() -> Dictionary:
	return _s.duplicate(true)


func _distance(a: Dictionary, b: Dictionary) -> int:
	var x: int = a.x - b.x
	var z: int = a.z - b.z
	return x*x + z*z


func _blocked(a: Dictionary, b: Dictionary, surface: String, hit := []) -> bool:
	for wall in _solids:
		if wall.surface != surface:
			continue
		var entry := _entry(a,b,wall.x0,wall.z0,wall.x1,wall.z1)
		if entry and (not hit or entry[0]*hit[1] <= hit[0]*entry[1]):
			return true
	return false


func _select(p: Dictionary, cycle: bool):
	var candidates := []
	for e in _s.enemies:
		if e.surface == p.surface and _distance(e,p) <= REACH * REACH and not _blocked(p,e,p.surface):
			candidates.append(e.id)
	# Enemy order is numeric ID. Both posted Vendors are aware.
	if candidates.size() == 2 and _distance(_s.enemies[1],p) < _distance(_s.enemies[0],p):
		candidates.reverse()
	if _s.lockId not in candidates:
		_s.lockId = ""
	if candidates.is_empty():
		_s.targetId = ""
		return
	var current: int = candidates.find(_s.lockId) if _s.lockId else 0
	if cycle:
		_s.lockId = candidates[(current + 1) % candidates.size()]
	_s.targetId = _s.lockId if _s.lockId else candidates[0]


func _emit(events: Array, phase: int, kind: String, source: String, target: String, data := {}):
	var index := events.size()
	events.append({"tick":_s.tick, "phase":phase, "ordinal":index, "insertionSeq":index,
		"eventType":kind, "primaryId":source, "secondaryId":target, "payload":data.duplicate(true)})


func _allocate() -> String:
	_s.nextId += 1
	return str(_s.nextId - 1)


func _velocity(axis: int, squared: int) -> int:
	if not squared:
		return 0
	var low := 0
	var high := 9216 # 36 m/s
	var twice := 2 * axis * high
	while low < high:
		var mid := (low + high) >> 1
		var half := 2 * mid + 1
		if twice * twice >= squared * half * half:
			low = mid + 1
		else:
			high = mid
	return signi(axis) * low


func _launch(p: Dictionary, e: Dictionary, events: Array):
	var squared := _distance(p,e)
	var shot := {"id":_allocate(), "targetId":e.id, "sync":_s.sync, "x":p.x, "z":p.z,
		"y":p.y + 256, "vx":_velocity(e.x-p.x,squared), "vz":_velocity(e.z-p.z,squared),
		"carryX":0, "carryZ":0, "launched":_s.tick}
	_s.projectiles.append(shot)
	_s.ready = _s.tick + CADENCE
	_emit(events,4,"launch",PLAYER,e.id,shot)
	if _s.sync:
		_s.sync = false
		_emit(events,4,"syncSpent",PLAYER,e.id,{"id":shot.id})


func _clear_focus():
	_s.focus = 0
	_s.focusId = ""
	_s.focusUntil = 0


func _impact(shot: Dictionary, e: Dictionary, events: Array) -> bool:
	if _s.focusId != e.id:
		_clear_focus()
	_s.focusId = e.id
	_s.focusUntil = _s.tick + 180
	_s.focus += 1
	var feat: bool = _s.focus == 3
	var damage := 10 + (5 if feat else 0) + (5 if shot.sync else 0)
	var amount := mini(e.hp, damage)
	e.hp -= amount
	_emit(events,5,"damage",PLAYER,e.id,{"amount":amount, "attempted":damage,
		"kind":"civicPulse", "id":shot.id, "focus":feat, "sync":shot.sync})
	if not e.hp:
		_emit(events,5,"defeated",PLAYER,e.id)
		_s.enemies.erase(e)
		if _s.targetId == e.id:
			_s.targetId = ""
		if _s.lockId == e.id:
			_s.lockId = ""
	if feat or not e.hp:
		_clear_focus()
	return feat and not shot.sync


# 12 m at 36 m/s reaches a stationary Vendor within 20 ticks. Cadence 24
# means the ordered launch ledger can only contain one unresolved shot.
@warning_ignore("integer_division")
func _sweep(events: Array) -> bool:
	if _s.projectiles.is_empty():
		return false
	var shot: Dictionary = _s.projectiles[0]
	var before := shot.duplicate()
	for axis in ["x","z"]:
		var carry: String = "carry" + axis.to_upper()
		var total: int = shot[carry] + shot["v"+axis]
		shot[axis] += total / 60
		shot[carry] = total % 60
	var recipient := _recipient(before,shot)
	for e in _s.enemies:
		if e.id != recipient:
			continue
		var hit := _entry(before,shot,e.x-32,e.z-32,e.x+32,e.z+32)
		if _blocked(before,shot,e.surface,hit):
			break
		if hit:
			_s.projectiles.clear()
			shot.targetId = recipient
			return _impact(shot,e,events)
		if _s.tick - shot.launched < 19:
			return false
	_s.projectiles.clear()
	_clear_focus()
	_emit(events,5,"miss",PLAYER,shot.targetId,{"id":shot.id})
	return false


# The posted two-Vendor study preserves its historical target-only ledger.
func _recipient(_before: Dictionary, shot: Dictionary) -> String:
	return shot.targetId


# Clip closed segment to box slabs. Return the first time as a fraction.
func _entry(a: Dictionary,b: Dictionary,x0: int,z0: int,x1: int,z1: int) -> Array:
	var enter := [0,1]
	var leave := [1,1]
	for slab in [[a.x,b.x,x0,x1],[a.z,b.z,z0,z1]]:
		var delta: int = slab[1] - slab[0]
		if not delta:
			if slab[0] < slab[2] or slab[0] > slab[3]:
				return []
			continue
		var near: int = slab[2]-slab[0] if delta > 0 else slab[0]-slab[3]
		var far: int = slab[3]-slab[0] if delta > 0 else slab[0]-slab[2]
		var span := absi(delta)
		if near * enter[1] > enter[0] * span:
			enter = [near,span]
		if far * leave[1] < leave[0] * span:
			leave = [far,span]
		if enter[0]*leave[1] > leave[0]*enter[1]:
			return []
	return enter


func _warn(e: Dictionary, p: Dictionary, events: Array):
	if _s.tick < e.ready or e.surface != p.surface or _distance(e,p) > 4096*4096:
		return
	var disk := {"id":_allocate(), "sourceId":e.id, "x":p.x, "y":p.y, "z":p.z,
		"radius":512, "hitTick":_s.tick + 48, "damage":10}
	_s.forecasts.append(disk)
	e.ready = disk.hitTick + 150
	_emit(events,4,"warning",e.id,PLAYER,disk)


func _resolve_disks(p: Dictionary, events: Array):
	for disk in _s.forecasts.duplicate():
		if disk.hitTick != _s.tick:
			continue
		_s.forecasts.erase(disk)
		if p.invulnerableTicks or _distance(disk,p) > disk.radius * disk.radius:
			_emit(events,5,"evaded",disk.sourceId,PLAYER,disk)
			continue
		var amount := mini(_s.hp, disk.damage)
		_s.hp -= amount
		_s.lastDamage = {"sourceId":disk.sourceId, "tick":_s.tick, "amount":amount,
			"kind":VENDOR, "attempted":disk.damage, "id":disk.id}
		_emit(events,5,"damage",disk.sourceId,PLAYER,_s.lastDamage)
		if not _s.hp:
			_s.forecasts.clear()
			_emit(events,7,"death",disk.sourceId,PLAYER,_s.lastDamage)
			return


func step(tick: int, player: Dictionary, command: Dictionary) -> Dictionary:
	var events := []
	var outcome := resolve(tick, player, command, events)
	settle(outcome.focusGrant, outcome.dead, events)
	return {"snapshot":snapshot(), "events":events}


func resolve(tick: int, player: Dictionary, command: Dictionary, events: Array, interacting := false) -> Dictionary:
	if not _s.hp:
		return {"dead":true, "cleared":false, "focusGrant":false}
	_s.tick = tick
	if tick > _s.syncUntil:
		_s.sync = false
	if tick > _s.focusUntil:
		_clear_focus()
	_select(player, command.targetCycle and not interacting)
	if _s.targetId and _s.targetId != _s.focusId:
		_clear_focus()
	for enemy in _s.enemies:
		_warn(enemy,player,events)
		if not interacting and enemy.id == _s.targetId and tick >= _s.ready:
			_launch(player,enemy,events)
	var feat := _sweep(events)
	_resolve_disks(player,events)
	return {"dead":not _s.hp, "cleared":_s.enemies.is_empty(), "focusGrant":feat,
		"hurt":_s.lastDamage.get("tick",0) == tick, "ready":_s.ready}


func commit_node_shot():
	_clear_focus()
	_s.ready = _s.tick + CADENCE


func settle(focus_grant: bool, terminal: bool, events: Array):
	if terminal:
		_s.sync = false
	elif focus_grant and not _s.enemies.is_empty() and not _s.sync and _s.tick >= _s.grantReady:
		_s.sync = true
		_s.syncUntil = _s.tick + 180
		_s.grantReady = _s.tick + 120
		_emit(events,10,"syncGranted",PLAYER,PLAYER,{"kind":"focus"})
