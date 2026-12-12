extends "res://pulse.gd"
## U-08/U-09. The composition root admits profiles and owns order of resolution.
const BOUNCE_DAMAGE := 5
const LOADOUTS := ["civicPulse", "chorus", "afterimage", "arcLoom"]


# Encounter owns the admitted build in its snapshot.
var _bounce_reach := 0
var _closed_circuit := false
var _counter_feat := ""
var _cadence := CADENCE


var tribunal: RefCounted

func apply_build(build: Dictionary):
	_cadence = 26 if _s.loadout == "afterimage" else CADENCE
	if "kineticCadence" in build.perks:
		_cadence = maxi(18, _cadence - 3)
	_closed_circuit = false
	_bounce_reach = 0
	if build.branch == "ricochetPulse":
		_closed_circuit = build.specialization == "closedCircuit"
		_bounce_reach = 2048 if build.specialization == "longWire" else 1280


static func available(loadout: String, standard_win: bool, practice: bool) -> bool:
	return loadout in LOADOUTS and (loadout != "arcLoom" or standard_win or practice)


func configure(loadout: String) -> bool:
	if loadout not in LOADOUTS:
		return false
	_counter_feat = ""
	_s.enemies.clear()
	_s.loadout = loadout
	apply_build({"branch":"", "specialization":"", "perks":[]})
	_s.primeUntil = 0
	_s.primeReady = 1
	_s.contactTicks = 0
	_s.rawContacts = []
	_s.evaded = false
	_s.contextFeat = ""
	return true


## For cooperating kernel phases only. Presentation receives snapshot().
func live() -> Dictionary:
	return _s


func resolve(tick: int, player: Dictionary, command: Dictionary, events: Array, interacting := false) -> Dictionary:
	_s.tick = tick
	if tick > _s.primeUntil:
		_s.primeUntil = 0
	if tick > _s.syncUntil:
		_s.sync = false
	if tick > _s.focusUntil:
		_clear_focus()
	_select(player, command.targetCycle and not interacting)
	if _s.targetId and _s.targetId != _s.focusId:
		_clear_focus()
	if _s.hp and not interacting and tick >= _s.ready:
		for enemy in _s.enemies:
			if enemy.id == _s.targetId:
				_launch(player, enemy, events)
				break
	var feat := _sweep(events) if _s.hp else false
	return {"dead":not _s.hp, "cleared":_s.enemies.is_empty(), "focusGrant":feat,
		"hurt":_s.lastDamage.get("tick",0) == tick, "ready":_s.ready}


func _candidates(origin: Dictionary, reach: int, secondary: bool) -> Array:
	var candidates := []
	for enemy in _s.enemies:
		if enemy.surface != origin.surface or enemy.id == origin.get("id", ""):
			continue
		if secondary and not enemy.aware:
			continue
		if _distance(origin, enemy) <= reach * reach and not _blocked(origin, enemy, origin.surface):
			candidates.append(enemy)
	candidates.sort_custom(func(a, b):
		var da := _distance(origin, a)
		var db := _distance(origin, b)
		if not secondary:
			var ta := 0 if da <= 768*768 else (1 if a.aware else 2)
			var tb := 0 if db <= 768*768 else (1 if b.aware else 2)
			if ta != tb:
				return ta < tb
		return da < db if da != db else int(a.id) < int(b.id))
	return candidates


func _reach() -> int:
	match _s.loadout:
		"arcLoom":
			return 2048
		"chorus":
			return 2816
	return REACH


func _select(p: Dictionary, cycle: bool):
	var ids := _candidates(p, _reach(), false).map(func(e): return e.id)
	if _s.lockId not in ids:
		_s.lockId = ""
	if ids.is_empty():
		_s.targetId = ""
		return
	if cycle:
		var current := maxi(0, ids.find(_s.lockId))
		_s.lockId = ids[(current + 1) % ids.size()]
	_s.targetId = _s.lockId if _s.lockId else ids[0]


func _marked_bonus(enemy: Dictionary) -> int:
	return 3 if enemy.markedUntil > _s.tick else 0


func _hit_enemy(shot: Dictionary, enemy: Dictionary, damage: int, events: Array,
		focus := false, origin := {}) -> bool:
	if enemy.get("guardedUntil", 0) > _s.tick:
		enemy.guardedUntil = 0
		_emit(events,5,"guardSpent",PLAYER,enemy.id,{"id":shot.id})
		return false
	var bonus := _marked_bonus(enemy)
	if bonus:
		enemy.markedUntil = 0
		damage += bonus
		_emit(events,5,"markedSpent",PLAYER,enemy.id,{"id":shot.id})
	var amount := mini(enemy.hp, damage)
	if enemy.get("role","")=="boss" or enemy.kind=="improperSearchDaemon":
		var base := damage
		damage = tribunal.model.damage_at(_s.tick,base)
		amount = tribunal.hit(_s.tick,base)
	enemy.hp -= amount
	var payload := {"amount":amount, "attempted":damage, "kind":_s.loadout, "focus":focus,
		"id":shot.id, "sync":shot.sync, "secondary":shot.targetId != enemy.id}
	if origin:
		payload.kind = "ricochetPulse"
		payload.originId = origin.id
		payload.originX = origin.x
		payload.originZ = origin.z
	_emit(events,5,"damage",PLAYER,enemy.id,payload)
	if enemy.hp and amount and payload.kind == "arcLoom":
		enemy.disruptedUntil = maxi(enemy.disruptedUntil, _s.tick + 60)
		_emit(events,5,"disrupted",PLAYER,enemy.id,{"id":shot.id, "until":enemy.disruptedUntil})
		if shot.sync and enemy.id != shot.targetId:
			enemy.markedUntil = _s.tick + 180
			_emit(events,5,"marked",PLAYER,enemy.id,{"id":shot.id, "until":enemy.markedUntil})
	if not amount:
		return false
	if not enemy.hp:
		_emit(events,5,"defeated",PLAYER,enemy.id)
		_s.enemies.erase(enemy)
		if _s.targetId == enemy.id:
			_s.targetId = ""
		if _s.lockId == enemy.id:
			_s.lockId = ""
	return true


func _bounce(origin: Dictionary) -> Dictionary:
	if not _bounce_reach:
		return {}
	var targets := _candidates(origin, _bounce_reach, true)
	return targets[0] if targets else {}


func _continue_hit(shot: Dictionary, origin: Dictionary, events: Array):
	if not origin.hp or _closed_circuit:
		var bounce := _bounce(origin)
		if bounce:
			_hit_enemy(shot, bounce, BOUNCE_DAMAGE, events, false, origin)


func _impact(shot: Dictionary, e: Dictionary, events: Array) -> bool:
	if _s.loadout == "civicPulse":
		if _s.focusId != e.id:
			_clear_focus()
		var focus: bool = _s.focus == 2
		var damage := 10 + (5 if focus else 0) + (5 if shot.sync else 0)
		if not _hit_enemy(shot, e, damage, events, focus):
			_clear_focus()
			return false
		_continue_hit(shot, e, events)
		if focus or not e.hp:
			_clear_focus()
		else:
			_s.focusId = e.id
			_s.focusUntil = _s.tick + 180
			_s.focus += 1
		return focus and not shot.sync
	if _s.loadout == "afterimage":
		if _hit_enemy(shot, e, 10 + (4 if shot.sync else 0) + (4 if shot.prime else 0), events):
			_continue_hit(shot, e, events)
		return false
	var chorus: bool = _s.loadout == "chorus"
	var limit := 1 if chorus and not shot.sync else 2
	var recipients := _candidates(e, 1024 if chorus else 768, true)
	var damage := 11 if shot.sync else 7
	if chorus:
		damage = 8 + 4 * maxi(0, limit - recipients.size())
	# Determine lethality before reservation. A missing echo cannot cause
	# the very kill that would have reserved its recipient.
	var bounce := {}
	var projected := damage + _marked_bonus(e)
	if e.get("role","")=="boss" or e.kind=="improperSearchDaemon":
		projected = tribunal.model.damage_at(_s.tick,projected)
	if _closed_circuit or projected >= e.hp:
		bounce = _bounce(e)
		if bounce:
			recipients.erase(bounce)
			if chorus:
				damage = 8 + 4 * maxi(0, limit - recipients.size())
	if not _hit_enemy(shot, e, damage, events):
		return false
	var confirmed := 1
	if bounce and _hit_enemy(shot, bounce, BOUNCE_DAMAGE, events, false, e):
		confirmed += 1
	for other in recipients.slice(0, limit):
		if _hit_enemy(shot, other, 4 if chorus else 3, events):
			confirmed += 1
	return not shot.sync and confirmed >= 3


func _launch(p: Dictionary, e: Dictionary, events: Array):
	var index := events.size()
	super._launch(p, e, events)
	_s.projectiles.back().surface = p.surface
	_s.ready = _s.tick + _cadence
	if _s.loadout == "afterimage":
		var prime: bool = _s.primeUntil > 0
		_s.projectiles.back().prime = prime
		events[index].payload.prime = prime
		if prime:
			_s.primeUntil = 0
			_emit(events,4,"primeSpent",PLAYER,e.id,{"id":events[index].payload.id})


func commit_node_shot():
	super.commit_node_shot()
	_s.ready = _s.tick + _cadence


# A committed nodeHit has already removed one integrity. Only Camera
# impacts can originate a continuation. Node shots never spend Sync.
func node_hook(node: Dictionary, events: Array):
	if not _bounce_reach:
		return
	counter_feat("ricochetPulse")
	if node.kind == "camera":
		var bounce := _bounce(node)
		if bounce:
			var shot := {"id":_allocate(), "targetId":node.id, "sync":false}
			_hit_enemy(shot, bounce, BOUNCE_DAMAGE, events, false, node)


func sense(_player: Dictionary, contact: Dictionary, events: Array):
	if _s.loadout == "arcLoom":
		for event in events:
			if event.eventType == "nodeSuppressed" and event.payload.kind == "relay":
				_s.contextFeat = "relayDisable"
		return
	if _s.loadout != "afterimage":
		return
	var contacts := []
	var departed := false
	for camera in contact.cameras:
		if camera.status != "active":
			continue
		if camera.get("rawContact", camera.contact):
			contacts.append(camera.id)
		elif camera.id in _s.rawContacts:
			departed = true
	var escaped: bool = departed and contacts.is_empty() and _s.contactTicks >= 12
	_s.rawContacts = contacts
	_s.contactTicks = 0 if contacts.is_empty() else _s.contactTicks + 1
	var dodge := false
	for event in events:
		if event.eventType == "dodgeStarted":
			_s.evaded = false
		if event.eventType == "dodgeEnded":
			dodge = event.payload.netSquared >= 768*768
		if event.eventType == "evaded" and event.payload.get("projectile", false):
			_s.evaded = true
	if _s.tick >= _s.primeReady and (escaped or dodge):
		_s.primeUntil = _s.tick + 90
		_s.primeReady = _s.tick + 120
		_emit(events,10,"primed",PLAYER,PLAYER,{"until":_s.primeUntil,
			"kind":"contactBreak" if escaped else "dodge"})
		if escaped or _s.evaded:
			_s.contextFeat = "contactBreak" if escaped else "evasion"


# The composition root submits qualifying countermeasure events in order.
func counter_feat(kind: String):
	if not _counter_feat:
		_counter_feat = kind


func settle(focus_grant: bool, terminal: bool, events: Array):
	var feat: String = _counter_feat if _counter_feat else _s.contextFeat
	_counter_feat = ""
	_s.contextFeat = ""
	if terminal:
		_s.primeUntil = 0
		_s.sync = false
		return
	if focus_grant and not feat:
		feat = "focus" if _s.loadout == "civicPulse" else "distinctHits"
	if feat and not _s.sync and _s.tick >= _s.grantReady:
		_s.sync = true
		_s.syncUntil = _s.tick + 180
		_s.grantReady = _s.tick + 120
		_emit(events,10,"syncGranted",PLAYER,PLAYER,{"kind":feat})


# Pulse owns integer integration, wall ties and contact with the locked target.
# Trim the final step of shorter roots to the remaining Q8 travel budget.
@warning_ignore("integer_division")
func _sweep(events: Array) -> bool:
	if _s.projectiles.is_empty():
		return false
	var shot: Dictionary = _s.projectiles[0]
	var remaining: int = _reach() * 60 - (_s.tick - shot.launched) * 9216
	for enemy in _s.enemies:
		if enemy.id == shot.targetId and enemy.surface != shot.surface:
			remaining = 0
			break
	if remaining > 0:
		if remaining < 9216:
			shot.vx = shot.vx * remaining / 9216
			shot.vz = shot.vz * remaining / 9216
		var feat := super._sweep(events)
		if _s.projectiles.is_empty() or remaining > 9216:
			return feat
	_s.projectiles.clear()
	_clear_focus()
	_emit(events,5,"miss",PLAYER,shot.targetId,{"id":shot.id})
	return false


# Preserve the launch vector and lock. A nearer body can intercept the root.
# Pulse compares this entry against walls, which win an exact tie.
func _recipient(before: Dictionary, shot: Dictionary) -> String:
	var best := []
	var recipient: String = shot.targetId
	for enemy in _s.enemies:
		if enemy.surface != shot.surface:
			continue
		var hit := _entry(before,shot,enemy.x-32,enemy.z-32,enemy.x+32,enemy.z+32)
		if not hit:
			continue
		if best:
			var diff: int = hit[0]*best[1] - best[0]*hit[1]
			if diff > 0 or (diff == 0 and int(enemy.id) >= int(recipient)):
				continue
		best = hit
		recipient = enemy.id
	return recipient
