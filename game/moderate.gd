extends "res://daemon.gd"
## U-13. Shares the Daemon's ordered impacts, thresholds and 90-tick transitions.
const Roles := preload("res://roles.gd")
const Director := preload("res://director.gd")


@warning_ignore("integer_division")
func reset(difficulty: String) -> void:
	super.reset(difficulty)
	var health: int = {"assist":85,"normal":100,"hard":125}[difficulty]
	var power: int = {"assist":75,"normal":100,"hard":125}[difficulty]
	_state.hp = (1000*health + 50)/100
	_state.maxHp = _state.hp
	_state.damage = (18*power + 50)/100
	_state.merge({"policy":"", "nextPolicy":"", "changeTick":0, "vulnerableFrom":0})


func damage_at(tick: int, attempted: int) -> int:
	if tick < _state.vulnerableFrom:
		return attempted
	return super.damage_at(tick,attempted)


func hit(tick: int, attempted: int, events: Array) -> int:
	var applied := super.hit(tick,attempted,events)
	if not _state.hp:
		_state.vulnerableFrom = 0
	if applied and _state.transitionUntil:
		_state.policy = ""
		_state.nextPolicy = ""
		_state.changeTick = _state.transitionUntil if _state.phase == 1 else 0
	return applied


func begin_tick(tick: int, events: Array) -> void:
	super.begin_tick(tick,events)
	if not _state.changeTick:
		return
	var next_policy := "liberties" if _state.policy == "safety" else "safety"
	if tick == _state.changeTick - 60:
		_state.nextPolicy = next_policy
		events.append({"kind":"policyWarning", "policy":_state.nextPolicy, "changeTick":_state.changeTick})
	if tick == _state.changeTick:
		_state.policy = next_policy
		_state.nextPolicy = ""
		_state.changeTick = tick + 360
		events.append({"kind":"policy", "policy":_state.policy})


func step(tick: int, player: Dictionary, actor: Dictionary, _interrupt: bool, events: Array) -> void:
	if not _state.hp or _state.transitionUntil:
		return
	var f: Dictionary = _state.forecast
	if not f:
		if tick >= _state.ready and player.surface == actor.surface:
			_warn(tick,player,actor,events)
		return
	if tick < f.dueTick:
		return
	var overlaps: bool
	if f.shape == "line":
		var origin := {"x":f.originX, "z":f.originZ, "surface":f.surface}
		overlaps = Director.visible(origin,player,actor.solids) and Roles.in_segment(origin,f,player,f.radius)
		if f.charge:
			events.append({"kind":"charge", "x":f.x, "z":f.z})
	else:
		var dx: int = player.x-f.x
		var dz: int = player.z-f.z
		overlaps = player.surface == f.surface and dx*dx + dz*dz <= f.radius*f.radius
	if overlaps:
		events.append({"kind":"pulse", "amount":f.damage})
	events.append({"kind":"resolved", "hit":overlaps})
	_state.forecast = {}
	_state.ready = tick + 105
	if _state.phase == 3:
		# Node bounces can land after step in the same tick.
		_state.vulnerableFrom = tick + 1
		_state.vulnerableUntil = tick + 151
		events.append({"kind":"vulnerable", "until":_state.vulnerableUntil, "reason":"recovery"})


func _warn(tick: int, player: Dictionary, actor: Dictionary, events: Array) -> void:
	# Do not leave a previous policy's attack pending after a switch.
	if _state.nextPolicy:
		return
	var f := {"shape":"disk", "sourceId":actor.id, "x":player.x, "y":actor.y, "z":player.z,
		"surface":actor.surface, "innerRadius":0, "radius":768, "dueTick":tick+60, "damage":_state.damage}
	if _state.phase == 1 or _state.policy == "liberties":
		f.shape = "line"
		f.charge = _state.phase == 1 and _state.sequence % 3 == 0
		f.radius = 192 if f.charge else 128
		f.originX = actor.x
		f.originZ = actor.z
		_limit_line(f,actor.bounds)
		if not Director.visible(actor,f,actor.solids):
			return
	elif _state.phase == 3:
		f.x += -512 if _state.sequence % 2 == 0 else 512
		if not _state.sequence:
			events.append({"kind":"summon", "count":2})
	_state.sequence += 1
	_state.forecast = f
	events.append({"kind":"warning", "forecast":f.duplicate()})


# Find the longest whole Q8 step on the dominant axis that stays in range.
@warning_ignore("integer_division")
func _limit_line(f: Dictionary, bounds: Dictionary) -> void:
	var reach := 1536 if f.charge else 3072
	var dx: int = clampi(f.x,bounds.x0+128,bounds.x1-128) - f.originX
	var dz: int = clampi(f.z,bounds.z0+128,bounds.z1-128) - f.originZ
	var span := maxi(absi(dx),absi(dz))
	if not span:
		f.x = f.originX
		f.z = f.originZ
		return
	var low := 0
	var high := mini(span,reach)
	while low < high:
		var mid := (low + high + 1) >> 1
		var x := dx*mid/span
		var z := dz*mid/span
		if x*x + z*z <= reach*reach:
			low = mid
		else:
			high = mid-1
	f.x = f.originX + dx*low/span
	f.z = f.originZ + dz*low/span
