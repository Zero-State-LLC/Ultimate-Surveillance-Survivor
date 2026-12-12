extends RefCounted
## U-11. Civic Seam 001 squads stay on their assigned sector pad.

class Stream extends "res://world_rng.gd":
	@warning_ignore("integer_division")
	func snapshot() -> Array:
		var words := []
		for word in _state:
			var half := (word >> 1) & 9223372036854775807
			words.append(str(word) if word >= 0 else str(half / 5,(half % 5)*2 + (word & 1)))
		return words


const U := 256
# gameplay-v3.json enemy profiles, velocity rounded to Q8 per second.
const PROFILES := {
	"autonomousInformant":{"hp":32,"cost":3,"speed":845,"role":"pursuer"},
	"interceptorDrone":{"hp":34,"cost":5,"speed":973,"role":"scout"},
	"fogAnalyticsCloud":{"hp":48,"cost":6,"speed":563,"role":"artillery"},
	"sutroSignalWitch":{"hp":40,"cost":6,"speed":614,"role":"artillery"},
	"victorianVendor":{"hp":46,"cost":6,"speed":512,"role":"artillery"},
	"cableCarCorrelator":{"hp":60,"cost":8,"speed":794,"role":"interceptor"},
	"relayWarden":{"hp":70,"cost":9,"speed":512,"role":"warden"}
}
var _health: int
const INCOME := {"hidden":1,"observed":2,"tracked":3,"hunted":4,"lockdown":5}
var _rng: Stream
var _income: int
var _state: Dictionary
var _pads: Dictionary
var _solids: Array


# Separating axes for a closed segment and box. Double the center coordinates
# to compare the segment normal projection without fractional endpoints.
static func visible(a: Dictionary, b: Dictionary, solids: Array) -> bool:
	if a.surface != b.surface:
		return false
	var dx: int = b.x - a.x
	var dz: int = b.z - a.z
	for wall in solids:
		if wall.surface != a.surface:
			continue
		if maxi(a.x,b.x) < wall.x0 or mini(a.x,b.x) > wall.x1:
			continue
		if maxi(a.z,b.z) < wall.z0 or mini(a.z,b.z) > wall.z1:
			continue
		var x: int = wall.x0 + wall.x1 - 2 * a.x
		var z: int = wall.z0 + wall.z1 - 2 * a.z
		if absi(dx*z - dz*x) <= absi(dx)*(wall.z1-wall.z0) + absi(dz)*(wall.x1-wall.x0):
			return false
	return true


func reset(recipe: Dictionary, difficulty: String, s: Dictionary):
	_health = {"assist":85,"normal":100,"hard":125}[difficulty]
	_setup(recipe.duplicate(true),difficulty)
	s.enemies = []
	var start: Dictionary = recipe.slots[0].duplicate()
	start.x += 8*U
	_post(s,start,"interceptorDrone",1)
	start.z += 640
	_post(s,start,"victorianVendor",1)
	for e in s.enemies:
		_accept(e,recipe.slots[0],0,0)


@warning_ignore("integer_division")
func _post(s: Dictionary, at: Dictionary, kind: String, tick: int):
	var profile: Dictionary = PROFILES[kind]
	var hp: int = (profile.hp * _health + 50) / 100
	s.enemies.append({"id":str(s.nextId),"kind":kind,"role":profile.role,
		"x":at.x,"y":at.y,"z":at.z,"surface":at.surface,"hp":hp,"maxHp":hp,
		"ready":tick,"aware":false,"disruptedUntil":0,"markedUntil":0,"stillUntil":0})
	var e: Dictionary = s.enemies.back()
	e.merge({"mode":"patrol","goalX":at.x,"goalZ":at.z,"lostAt":0,"carry":0,"observed":-1})
	s.nextId += 1


func _setup(recipe: Dictionary, difficulty: String):
	_income = {"assist":75,"normal":100,"hard":125}[difficulty]
	_rng = Stream.new(recipe.request.seed,1)
	_state = {"reports":{},"districts":{},"pending":{},"ready":120,"respiteUntil":0}
	_pads = {}
	_solids = recipe.solids
	for i in recipe.surfaces.size():
		var pad: Dictionary = recipe.surfaces[i].duplicate()
		pad.spawn = recipe.spawns[i]
		pad.relay = recipe.sockets[3*i+2]
		pad.district = recipe.sectors[i].district
		_pads[pad.id] = pad
		_state.districts[pad.district] = {"tokens":0,"carry":0,"ready":0,"next":_draw()}


func _draw() -> String:
	return PROFILES.keys()[_rng.bounded(PROFILES.size())]


func snapshot() -> Dictionary:
	var view := _state.duplicate(true)
	view.rng = _rng.snapshot()
	return view


func respite(tick: int):
	_state.pending = {}
	_state.respiteUntil = tick + 120


static func _distance(a: Dictionary, b: Dictionary) -> int:
	var dx: int = a.x-b.x
	var dz: int = a.z-b.z
	return dx*dx + dz*dz


# An admitted arrival slot already excludes walls and protected zones.
func _eligible(slot: Dictionary, p: Dictionary, s: Dictionary) -> bool:
	if s.enemies.size() >= 160 or p.surface != slot.surface or _distance(slot,p) < 64*U*U:
		return false
	var count := 0
	for e in s.enemies:
		if e.surface == slot.surface:
			count += 1
			if count >= 40 or _distance(slot,e) < U*U:
				return false
	return true


func _emit(events: Array, tick: int, kind: String, slot: Dictionary, id := ""):
	events.append({"phase":9,"tick":tick,"eventType":kind,"ordinal":events.size(),
		"insertionSeq":events.size(),"primaryId":slot.id,"secondaryId":id,"payload":slot.duplicate()})


func step(tick: int, p: Dictionary, contact: Dictionary, s: Dictionary, events: Array):
	coordinate(tick,p,contact,s)
	settle(tick,p,contact,s,events)


@warning_ignore("integer_division")
func settle(tick: int, p: Dictionary, contact: Dictionary, s: Dictionary, events: Array):
	if s.get("hp",100) == 0:
		return
	var pad: Dictionary = _pads.get(p.surface,{})
	var budget: Dictionary = {}
	if pad:
		budget = _state.districts[pad.district]
		if tick % 60 == 0:
			var gain: int = budget.carry + INCOME[contact.detection]*_income
			budget.tokens = mini(120,budget.tokens + gain/100)
			budget.carry = gain % 100
	var pending: Dictionary = _state.pending
	if pending and tick >= pending.dueTick:
		_state.pending = {}
		if _eligible(pending,p,s):
			_post(s,pending,pending.kind,tick)
			budget.tokens -= pending.cost
			budget.next = _draw()
			budget.ready = tick + 120
			_emit(events,tick,"reinforcement",pending,s.enemies.back().id)
		else:
			_emit(events,tick,"arrivalCancelled",pending)
	if not pad or _state.pending or tick < maxi(_state.ready,_state.respiteUntil):
		return
	var cost: int = PROFILES[budget.next].cost
	if tick < budget.ready or cost > budget.tokens:
		return
	_state.ready = tick + 90
	if _eligible(pad.spawn,p,s):
		_state.pending = pad.spawn.duplicate()
		_state.pending.merge({"kind":budget.next,"dueTick":tick+pad.spawn.warningTicks,"cost":cost},true)
		_emit(events,tick,"arrivalWarning",_state.pending)


func _accept(e: Dictionary, point: Dictionary, tick: int, observed: int):
	e.goalX = point.x
	e.goalZ = point.z
	e.observed = observed
	e.lostAt = tick + 300
	e.aware = true
	e.mode = "pursuit"


# One report per sector. An offset decision can consume a one-tick delivery
# later in its six-tick cycle. Never renew memory from the same observation.
func _report(key: String, packet: Dictionary):
	var prior: Dictionary = _state.reports.get(key,{})
	if prior:
		if packet.emittedTick < prior.emittedTick:
			return
		if packet.emittedTick == prior.emittedTick:
			if int(packet.sector) > int(prior.sector):
				return
			if packet.sector == prior.sector and int(packet.source) >= int(prior.source):
				return
	_state.reports[key] = packet.duplicate()


func coordinate(tick: int, p: Dictionary, contact: Dictionary, s: Dictionary):
	if s.get("hp",100) == 0:
		return
	var graph: Dictionary = contact.get("alerts",{})
	var blocked: Dictionary = graph.get("blocked",{})
	for key in _state.reports.keys():
		var report: Dictionary = _state.reports[key]
		if tick >= report.expiresTick or blocked.has(report.to):
			_state.reports.erase(key)
	for packet in graph.get("delivered",[]):
		if tick >= packet.expiresTick or blocked.has(packet.to):
			continue
		for pad in _pads.values():
			if packet.to == pad.relay.id and packet.sector == pad.sector:
				_report(pad.id,packet)
	for e in s.enemies:
		var pad: Dictionary = _pads[e.surface]
		if not e.lostAt or tick >= e.lostAt + 180:
			e.mode = "patrol"
		elif tick >= e.lostAt:
			e.mode = "investigation"
		e.aware = e.mode == "pursuit"
		if tick < e.disruptedUntil:
			continue
		if tick % 6 == int(e.id) % 6:
			var radius := 16*U
			if e.role == "scout" and tick % 120 < 60:
				radius = 12*U
			if _distance(e,p) <= radius*radius and visible(e,p,_solids):
				_accept(e,p,tick,tick)
				if e.role == "scout" and not blocked.has(pad.relay.id):
					_report(pad.id,{"to":pad.relay.id,"source":e.id,"sector":pad.sector,
						"emittedTick":tick,"expiresTick":tick+6,"x":p.x,"z":p.z})
			else:
				var report: Dictionary = _state.reports.get(pad.id,{})
				if report and report.emittedTick > e.observed:
					_accept(e,report,tick,report.emittedTick)
		if tick >= e.stillUntil:
			_move(e,pad,not blocked.has(pad.relay.id))


@warning_ignore("integer_division")
func _move(e: Dictionary, pad: Dictionary, relay_live: bool):
	var goal := {"surface":e.surface,"x":e.goalX,"z":e.goalZ}
	var stop := 0
	if e.mode == "patrol":
		goal.x = pad.x + (4 if int(e.id)%2 else -4)*U
		goal.z = pad.z
	elif e.aware:
		stop = 9*U
		if e.role in ["pursuer","interceptor"]:
			stop = U
		elif e.role == "scout":
			stop = 6*U
	if e.role == "warden" and relay_live:
		goal.x = clampi(goal.x,pad.relay.x-2*U,pad.relay.x+2*U) if e.aware else pad.relay.x
		goal.z = clampi(goal.z,pad.relay.z-2*U,pad.relay.z+2*U) if e.aware else pad.relay.z
		stop = 0
	if _distance(e,goal) <= stop*stop and visible(e,goal,_solids):
		return
	if not visible(e,goal,_solids):
		goal = _detour(e,goal)
	var carry: int = e.carry + PROFILES[e.kind].speed
	e.carry = carry % 60
	var stride: int = carry / 60
	var axes := ["x","z"]
	if absi(goal.z-e.z) > absi(goal.x-e.x):
		axes.reverse()
	for axis in axes:
		var delta: int = clampi(goal[axis]-e[axis],-stride,stride)
		if not delta:
			continue
		var next := {"surface":e.surface,"x":e.x,"z":e.z}
		next[axis] += delta
		if visible(e,next,_solids):
			e[axis] = next[axis]
			break


# Local rectilinear route graph on a single sector pad. Each lane has
# at most two bends. Wall order is entity ID, then X before Z and low
# edge before high. Keep the first shortest lane for deterministic ties.
func _detour(e: Dictionary, goal: Dictionary) -> Dictionary:
	var best := goal
	var shortest := 2147483647
	for wall in _solids:
		if wall.surface != e.surface:
			continue
		for axis in ["x","z"]:
			var across := "z" if axis == "x" else "x"
			for lane in [wall[axis+"0"]-32,wall[axis+"1"]+32]:
				var length := absi(e[axis]-lane) + absi(goal[axis]-lane) + absi(goal[across]-e[across])
				if length >= shortest:
					continue
				var first := {"x":e.x,"z":e.z,"surface":e.surface}
				first[axis] = lane
				var second := goal.duplicate()
				second[axis] = lane
				if visible(e,first,_solids) and visible(first,second,_solids) and visible(second,goal,_solids):
					shortest = length
					best = first if e[axis] != lane else second
	return best
