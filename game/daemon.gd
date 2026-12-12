extends RefCounted
## U-12. Encounter calls begin_tick, then hit for each admitted impact, then step.
var _state: Dictionary


@warning_ignore("integer_division")
func reset(difficulty: String) -> void:
	var health: int = {"assist":85,"normal":100,"hard":125}[difficulty]
	var power: int = {"assist":75,"normal":100,"hard":125}[difficulty]
	var hp := (650*health + 50)/100
	_state = {"hp":hp, "maxHp":hp, "phase":1, "transitionUntil":0, "ready":0,
		"damage":(16*power + 50)/100, "relayOpen":false, "forecast":{},
		"sequence":0, "relaySpent":false, "vulnerableUntil":0}


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func begin_tick(tick: int, events: Array) -> void:
	if _state.transitionUntil and tick >= _state.transitionUntil:
		_state.phase += 1
		_state.transitionUntil = 0
		events.append({"kind":"phase", "phase":_state.phase})


@warning_ignore("integer_division")
func damage_at(tick: int, attempted: int) -> int:
	return attempted + ((attempted+1)/2 if tick < _state.vulnerableUntil else 0)


@warning_ignore("integer_division")
func hit(tick: int, attempted: int, events: Array) -> int:
	if not _state.hp or attempted <= 0:
		return 0
	var boundary: int = _state.maxHp * [70,35,0][_state.phase-1] / 100
	var damage := damage_at(tick,attempted)
	var applied := mini(damage, _state.hp - boundary)
	_state.hp -= applied
	events.append({"kind":"hit", "attempted":attempted, "applied":applied, "hp":_state.hp})
	if _state.hp != boundary or _state.transitionUntil:
		return applied
	_state.forecast = {}
	_state.relayOpen = false
	_state.relaySpent = false
	_state.sequence = 0
	_state.vulnerableUntil = 0
	if not _state.hp:
		events.append({"kind":"defeat"})
	else:
		_state.transitionUntil = tick + 90
		events.append({"kind":"transition", "phase":_state.phase+1, "until":_state.transitionUntil})
	return applied


func step(tick: int, player: Dictionary, actor: Dictionary, interrupt: bool, events: Array) -> void:
	if not _state.hp or _state.transitionUntil:
		return
	if _state.forecast.is_empty():
		if tick >= _state.ready:
			_warn(tick,player,actor,events)
		return
	if interrupt and _state.relayOpen:
		_state.relaySpent = _state.phase == 2
		_recover(tick,true,events)
		return
	var f: Dictionary = _state.forecast
	if tick < f.dueTick:
		return
	var dx: int = player.x - f.x
	var dz: int = player.z - f.z
	var d := dx*dx + dz*dz
	var overlaps: bool = player.surface == f.surface and d >= f.innerRadius*f.innerRadius and d <= f.radius*f.radius
	if overlaps:
		events.append({"kind":"pulse", "amount":_state.damage})
	events.append({"kind":"resolved", "hit":overlaps})
	_recover(tick,false,events)


func _recover(tick: int, interrupted: bool, events: Array) -> void:
	_state.forecast = {}
	_state.relayOpen = false
	_state.ready = tick + 120
	if interrupted or _state.phase == 3:
		# Shots precede recovery. The next 120 hit ticks get the bonus.
		_state.vulnerableUntil = tick + 121
		events.append({"kind":"vulnerable", "until":_state.vulnerableUntil, "reason":"interrupt" if interrupted else "recovery"})


func _warn(tick: int, player: Dictionary, actor: Dictionary, events: Array) -> void:
	_state.forecast = {"shape":"ring", "sourceId":actor.id, "x":actor.x, "y":actor.y, "z":actor.z,
		"surface":actor.surface, "innerRadius":256, "radius":1536, "dueTick":tick+60, "damage":_state.damage}
	_state.relayOpen = _state.phase >= 2 and not _state.relaySpent
	var index: int = _state.sequence
	if _state.phase == 3 and index % 2 == 0:
		events.append({"kind":"summon", "count":2})
	elif _state.phase >= 2:
		# Phase three interleaves wide rings between the alternating sectors.
		var sector := index if _state.phase == 2 else index >> 1
		var target := player if player.surface == actor.surface else actor
		_state.forecast.radius = 1024
		_state.forecast.x = target.x + (-512 if sector % 2 == 0 else 512)
		_state.forecast.z = target.z
	_state.sequence += 1
	events.append({"kind":"warning", "forecast":_state.forecast.duplicate()})
