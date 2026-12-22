extends RefCounted
## U-11. Resolve hostile forecasts against the shared encounter state.
const Director := preload("res://director.gd")
const PLAYER := "124"
const PROFILES := {
	"autonomousInformant":{"windup":24, "cooldown":90, "damage":7, "shape":"arc", "radius":512, "reach":512},
	"relayWarden":{"windup":48, "cooldown":150, "damage":12, "shape":"disk", "radius":768},
	"sutroSignalWitch":{"windup":36, "cooldown":120, "damage":10, "shape":"line", "radius":64},
	"interceptorDrone":{"windup":30, "cooldown":100, "damage":9, "shape":"line", "radius":64, "reach":2048},
	"cableCarCorrelator":{"windup":42, "cooldown":120, "damage":14, "shape":"line", "radius":128},
	"fogAnalyticsCloud":{"windup":48, "cooldown":150, "damage":8, "shape":"ring", "radius":512},
	"victorianVendor":{"windup":48, "cooldown":150, "damage":10, "shape":"disk", "radius":512},
}
var _strips := []
var _scale: int
var _solids: Array


func reset(recipe: Dictionary, difficulty: String):
	_scale = {"assist":75, "normal":100, "hard":125}[difficulty]
	_solids = recipe.solids.duplicate(true)
	_strips = recipe.get("strips",[]).duplicate(true)


func _emit(events: Array, tick: int, phase: int, kind: String, data: Dictionary):
	var index := events.size()
	events.append({"tick":tick, "phase":phase, "ordinal":index, "insertionSeq":index,
		"eventType":kind, "primaryId":data.sourceId, "secondaryId":PLAYER, "payload":data.duplicate()})


@warning_ignore("integer_division")
func _warn(tick: int, e: Dictionary, p: Dictionary, s: Dictionary, events: Array):
	var profile: Dictionary = PROFILES[e.kind]
	var f := {"id":str(s.nextId), "sourceId":e.id, "kind":e.kind, "shape":profile.shape,
		"x":p.x, "y":p.y, "z":p.z, "surface":p.surface, "radius":profile.radius,
		"hitTick":tick + profile.windup, "damage":(profile.damage*_scale+50)/100,
		"originX":e.x, "originZ":e.z, "innerRadius":0, "projectile":false}
	f.frontX = e.x
	f.frontZ = e.z
	f.endTick = f.hitTick
	if f.shape == "arc" and not _dist(e,p):
		f.x += f.radius
	if f.shape == "line":
		f.projectile = e.kind != "cableCarCorrelator"
		f.spent = false
		# Minimum whole travel duration at up to 128 Q8/tick.
		var travel := 1
		while travel*travel*128*128 < _dist(e,p):
			travel += 1
		f.endTick += travel - 1
	if f.shape == "ring" and f.kind=="fogAnalyticsCloud":
		f.innerRadius = 128
		var span := maxi(256, maxi(absi(p.x-e.x), absi(p.z-e.z)))
		f.x -= (p.x-e.x)*256/span
		f.z -= (p.z-e.z)*256/span
	if e.kind == "relayWarden":
		e.guardedUntil = tick + 180
		f.guardedUntil = e.guardedUntil
	e.stillUntil = f.hitTick + 1
	if e.kind == "cableCarCorrelator":
		e.stillUntil = f.endTick + 31
	s.nextId += 1
	s.forecasts.append(f)
	e.ready = f.endTick + profile.cooldown
	_emit(events,tick,4,"warning",f)


func _hit(tick: int, f: Dictionary, s: Dictionary, events: Array):
	if tick < s.get("protectedUntil",0):
		_emit(events,tick,5,"guarded",f)
		return
	if tick < s.get("guardedUntil",0):
		s.guardedUntil = 0
		_emit(events,tick,5,"guarded",f)
		return
	var amount := mini(s.hp, f.damage)
	s.hp -= amount
	s.lastDamage = {"sourceId":f.sourceId, "tick":tick, "amount":amount,
		"kind":f.kind, "attempted":f.damage, "id":f.id}
	_emit(events,tick,5,"damage",s.lastDamage)
	if f.shape == "ring" and f.kind=="fogAnalyticsCloud":
		s.fogPulse += 20
		_emit(events,tick,5,"fogPulse",{"sourceId":f.sourceId, "id":f.id, "amount":20})


static func _dist(a: Dictionary, b: Dictionary) -> int:
	var x: int = b.x-a.x
	var z: int = b.z-a.z
	return x*x+z*z


func _area(f: Dictionary, p: Dictionary) -> bool:
	if f.shape == "arc":
		var origin := {"x":f.originX, "z":f.originZ, "surface":f.surface}
		var dot: int = (p.x-origin.x)*(f.x-origin.x)+(p.z-origin.z)*(f.z-origin.z)
		return dot >= 0 and _dist(origin,p) <= f.radius*f.radius and Director.visible(origin,p,_solids)
	var d := _dist(f,p)
	return d >= f.innerRadius*f.innerRadius and d <= f.radius*f.radius and Director.visible(f,p,_solids)


# Exact distance to this tick's swept segment including both end caps.
@warning_ignore("integer_division")
func _line(tick: int, f: Dictionary, p: Dictionary) -> bool:
	var duration: int = f.endTick-f.hitTick+1
	var elapsed: int = tick-f.hitTick+1
	var a := {"x":f.frontX, "z":f.frontZ, "surface":f.surface}
	f.frontX = f.originX + (f.x-f.originX)*elapsed/duration
	f.frontZ = f.originZ + (f.z-f.originZ)*elapsed/duration
	var b := {"x":f.frontX, "z":f.frontZ, "surface":f.surface}
	if not Director.visible(a,p,_solids):
		return false
	return in_segment(a,b,p,f.radius)


static func in_segment(a: Dictionary,b: Dictionary,p: Dictionary,radius: int) -> bool:
	var dx: int = b.x-a.x
	var dz: int = b.z-a.z
	var dot: int = dx*(p.x-a.x)+dz*(p.z-a.z)
	var square: int = radius*radius
	if dot <= 0:
		return _dist(a,p) <= square
	if dot >= _dist(a,b):
		return _dist(b,p) <= square
	var cross: int = dx*(p.z-a.z)-dz*(p.x-a.x)
	return cross*cross <= square*_dist(a,b)


# Open at the old front, closed at the new front. Compare rational
# intersection with the strip using integers. Moving along it is inert.
static func crossed(a: Dictionary, b: Dictionary, line: Dictionary) -> bool:
	if a.surface != line.surface or b.surface != line.surface or a.z == b.z:
		return false
	if not ((a.z < line.z and b.z >= line.z) or (a.z > line.z and b.z <= line.z)):
		return false
	var depth := absi(b.z-a.z)
	var cross_x: int = a.x*depth + (b.x-a.x)*absi(line.z-a.z)
	return line.x0*depth <= cross_x and cross_x <= line.x1*depth


func step(tick: int, p: Dictionary, s: Dictionary, events: Array, crossings := []) -> void:
	if not s.hp:
		return
	s.fogPulse = 0
	if not s.has("nextWarning"):
		s.nextWarning = {}
	var eligible := []
	var live := {}
	for e in s.enemies:
		live[e.id] = e
		if e.get("role","") == "boss":
			continue
		if not e.aware or tick < e.ready or tick < e.disruptedUntil:
			continue
		var reach: int = PROFILES[e.kind].get("reach",4096)
		if _dist(e,p) <= reach*reach and Director.visible(e,p,_solids):
			eligible.append(e)
	# Leave recovery windows between matching tells. Prefer the actor that
	# has been waiting longest and postpone only warnings that have yet to start.
	eligible.sort_custom(func(a,b):
		return a.ready < b.ready if a.ready != b.ready else int(a.id) < int(b.id))
	for e in eligible:
		if s.forecasts.size() >= 3:
			break
		if tick >= s.nextWarning.get(e.kind,0):
			_warn(tick,e,p,s,events)
			s.nextWarning[e.kind] = tick + 20
	for f in s.forecasts.duplicate():
		var source: Dictionary = live.get(f.sourceId,{})
		if not (f.projectile and tick > f.hitTick) and (not source or tick < source.disruptedUntil):
			s.forecasts.erase(f)
			_emit(events,tick,5,"interrupted",f)
			continue
		if tick < f.hitTick:
			continue
		var hit := _line(tick,f,p) if f.shape == "line" else _area(f,p)
		var charging: bool = f.kind == "cableCarCorrelator"
		if charging:
			if not Director.visible(source,{"x":f.frontX,"z":f.frontZ,"surface":f.surface},_solids):
				s.forecasts.erase(f)
				_emit(events,tick,5,"interrupted",f)
				continue
			if not f.spent and not f.get("tripped",false):
				for strip in _strips:
					if crossed(source,{"x":f.frontX,"z":f.frontZ,"surface":f.surface},strip):
						f.tripped = true
						crossings.append({"charger":source.id,"strip":strip})
						break
			source.x = f.frontX
			source.z = f.frontZ
			if f.spent:
				if tick == f.endTick:
					s.forecasts.erase(f)
				continue
		if not hit and tick < f.endTick:
			continue
		if charging and tick < f.endTick:
			f.spent = true
		else:
			s.forecasts.erase(f)
		if not hit:
			_emit(events,tick,5,"miss",f)
		elif p.invulnerableTicks:
			_emit(events,tick,5,"evaded",f)
		else:
			_hit(tick,f,s,events)
			if not s.hp:
				s.forecasts.clear()
				_emit(events,tick,7,"death",s.lastDamage)
				return
