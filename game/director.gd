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


const Source := preload("res://world_source.gd")
const Geometry := preload("res://world_geometry.gd")
const U := Source.TUNING.unit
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
const WAVES := ["autonomousInformant","interceptorDrone","cableCarCorrelator"]
var _health: int
const INCOME := {"hidden":1,"observed":2,"tracked":3,"hunted":4,"lockdown":5}
const DENSITY_CAPS := {"hidden":160,"observed":200,"tracked":260,"hunted":360,"lockdown":480}
const DENSITY_INCOME_MULT := {"hidden":100,"observed":125,"tracked":150,"hunted":200,"lockdown":250}
const DENSITY_PACK_SIZE := {"hidden":1,"observed":2,"tracked":4,"hunted":6,"lockdown":8}
const DENSITY_READY_CD := {"hidden":120,"observed":80,"tracked":50,"hunted":35,"lockdown":24}
const DENSITY_GLOBAL_CD := {"hidden":90,"observed":60,"tracked":36,"hunted":24,"lockdown":16}
const PACK_OFFSETS := [[-320,0],[320,0],[0,-320],[0,320],[-320,-320],[320,-320],[-320,320],[320,320],[-640,0],[640,0],[0,-640],[0,640]]
var _rng: Stream
var _income: int
var _state: Dictionary
var _pads: Dictionary
var _solids: Array
var density_mode := false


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


func reset(recipe: Dictionary, difficulty: String, s: Dictionary, reserve_wave := false):
	_health = {"assist":85,"normal":100,"hard":125}[difficulty]
	_setup(recipe.duplicate(true),difficulty)
	if reserve_wave:
		_state.reserveWave = true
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
	if density_mode:
		_state.densityDetection = "hidden"
	# Reserve the first eight earned tokens for the crossing. Debit
	# only on actual admission. Quick may never visit this pad.
	if recipe.has("dispatch") and recipe.request.mode != "quick":
		_state.dispatch = recipe.dispatch.duplicate()
	_pads = {}
	_solids = recipe.solids
	# Encounter removes open gates before reset. Re-index this private geometry.
	recipe.chunks = Geometry.chunks(recipe)
	for i in recipe.surfaces.size():
		var pad: Dictionary = recipe.surfaces[i].duplicate()
		# Validate alternate offsets once on the private recipe copy, using
		# the same clearance, access and protected zones as world admission.
		var primary: Dictionary = recipe.spawns[i]
		pad.arrivals = [primary]
		for offset in Source.PLAN.spawns:
			var point := primary.duplicate()
			point.x = pad.x + offset * U
			if point.x == primary.x:
				continue
			recipe.spawns[i] = point
			if Geometry.check(recipe).is_empty():
				pad.arrivals.append(point)
			recipe.spawns[i] = primary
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
@warning_ignore("integer_division")
func _eligible(slot: Dictionary, p: Dictionary, s: Dictionary, wave := false) -> bool:
	# The contract needs one free place even if all existing guards are on other pads.
	var reserve := int(_state.get("reserveWave",false) and not wave)
	if _state.get("bossSlot","") == slot.surface:
		reserve += 1
	var live_cap := 160
	var sector_cap := 40
	if density_mode:
		var det: String = _state.get("densityDetection", "hidden")
		live_cap = DENSITY_CAPS.get(det, 160)
		sector_cap = live_cap / 4
	if s.enemies.size() >= live_cap-reserve-int(_state.has("bossSlot")) or p.surface != slot.surface or _distance(slot,p) < 64*U*U:
		return false
	var count := 0
	for e in s.enemies:
		if e.surface == slot.surface:
			count += 1
			if count >= sector_cap-reserve or _distance(slot,e) < U*U:
				return false
	return true


func _emit(events: Array, tick: int, kind: String, slot: Dictionary, id := ""):
	events.append({"phase":9,"tick":tick,"eventType":kind,"ordinal":events.size(),
		"insertionSeq":events.size(),"primaryId":slot.id,"secondaryId":id,"payload":slot.duplicate()})


func wave_clear(live: Dictionary) -> bool:
	if not _state.has("wave"):
		return true
	var id: String = _state.wave.id
	return id != "" and not live.enemies.any(func(e): return e.id == id)


func request_wave(tick: int, player: Dictionary, live: Dictionary, events: Array, wave: int):
	if live.get("hp",100) == 0 or not wave_clear(live):
		return
	if _state.pending:
		_emit(events,tick,"arrivalCancelled",_state.pending)
		_state.pending = {}
	_state.wave = {"number":wave,"surface":player.surface,"id":""}
	_warn_wave(tick,player,live,events)


func _warn_wave(tick: int, player: Dictionary, live: Dictionary, events: Array):
	if tick < _state.respiteUntil or player.surface != _state.wave.surface:
		return
	var district: Dictionary = _state.districts[_pads[player.surface].district]
	var earliest := maxi(district.ready,maxi(_state.get("nextArrival",0),_state.get("nextWave",0)))
	var wave: int = _state.wave.number
	for slot in _pads[player.surface].arrivals:
		if _eligible(slot,player,live,true):
			if tick + slot.warningTicks < earliest:
				return
			_state.pending = slot.duplicate()
			_state.pending.merge({"kind":WAVES[wave-1],"dueTick":tick+slot.warningTicks,
				"cost":0,"wave":wave},true)
			_emit(events,tick,"arrivalWarning",_state.pending)
			return
	# Both lanes can be occupied. Designate an already visible guard in
	# allocator order. No new spawn, status reset or attack outside combat.
	if tick < earliest:
		return
	for e in live.enemies:
		if e.surface == player.surface:
			_engage(e,player,tick)
			_emit(events,tick,"waveGuard",{"id":player.surface,"wave":wave,"kind":e.kind},e.id)
			return


func _engage(e: Dictionary, player: Dictionary, tick: int):
	_state.wave.id = e.id
	_state.nextWave = tick + 180
	if _state.wave.number == WAVES.size():
		_state.reserveWave = false
	_accept(e,player,tick,tick)


func step(tick: int, p: Dictionary, contact: Dictionary, s: Dictionary, events: Array):
	coordinate(tick,p,contact,s)
	settle(tick,p,contact,s,events)


@warning_ignore("integer_division")
func settle(tick: int, p: Dictionary, contact: Dictionary, s: Dictionary, events: Array):
	if s.get("hp",100) == 0:
		return
	var pad: Dictionary = _pads.get(p.surface,{})
	var budget: Dictionary = {}
	if density_mode:
		_state.densityDetection = contact.detection
	if pad:
		budget = _state.districts[pad.district]
		if tick % 60 == 0:
			var mult: int = DENSITY_INCOME_MULT.get(contact.detection, 100) if density_mode else 100
			var gain: int = budget.carry + INCOME[contact.detection]*_income*mult/100
			var token_cap := 240 if density_mode else 120
			budget.tokens = mini(token_cap,budget.tokens + gain/100)
			budget.carry = gain % 100
			if _state.has("dispatch") and pad.district == "1":
				var crossing: Dictionary = _state.districts["2"]
				var transfer := mini(budget.tokens,maxi(0,PROFILES.cableCarCorrelator.cost-crossing.tokens))
				budget.tokens -= transfer
				crossing.tokens += transfer
	var pending: Dictionary = _state.pending
	if pending and tick >= pending.dueTick:
		_state.pending = {}
		if _eligible(pending,p,s,pending.has("wave")):
			_post(s,pending,pending.kind,tick)
			if pending.has("wave"):
				_engage(s.enemies.back(),p,tick)
			elif pending.has("summoned"):
				if pending.cost:
					_response_cost(pending.cost,true)
				_state.summons -= 1
				s.enemies.back().summoned = true
				_accept(s.enemies.back(),p,tick,tick)
			else:
				if pending.has("priority"):
					_state.erase("dispatch")
				budget.tokens -= pending.cost
				budget.next = _draw()
				if density_mode and contact.detection != "hidden":
					_accept(s.enemies.back(),p,tick,tick)
			var ready_cd: int = DENSITY_READY_CD.get(contact.detection, 120) if density_mode else 120
			budget.ready = tick + ready_cd
			if _state.has("reserveWave"):
				_state.nextArrival = tick + 90
				_state.ready = maxi(_state.ready,tick+30)
			_emit(events,tick,"reinforcement",pending,s.enemies.back().id)
			# uss-rules-002 density packs: spawn Exposure-scaled squadmates on validated local offsets.
			if density_mode and not pending.has("wave") and not pending.has("summoned") and pad:
				var extra: int = DENSITY_PACK_SIZE.get(contact.detection, 1) - 1
				if extra > 0:
					_spawn_density_pack(pending, pad, p, s, extra, tick, events)
		else:
			_emit(events,tick,"arrivalCancelled",pending)
	if _state.has("wave") and _state.wave.id == "":
		if not _state.pending:
			_warn_wave(tick,p,s,events)
		return
	if not pad or _state.pending or tick < maxi(_state.ready,_state.respiteUntil):
		return
	if _state.has("arena") and p.surface == _state.arena:
		var zone: String = _state.get("exitZone","")
		var response: String = {"phoenixSteps":"sutroSignalWitch","serviceGate":"fogAnalyticsCloud","transitExit":"interceptorDrone"}.get(zone,"autonomousInformant")
		var price: int = PROFILES[response].cost if zone else 0
		if price and (tick+60 >= _state.exitEnd or not _response_cost(price,false)):
			return
		if not _state.summons or tick < budget.ready - (60 if zone else 0) or s.enemies.filter(func(e): return e.get("summoned",false)).size() >= 6:
			return
		for slot in pad.arrivals:
			if _eligible(slot,p,s):
				_state.pending = slot.duplicate()
				_state.pending.merge({"kind":response,"dueTick":tick+slot.warningTicks,
					"cost":price,"summoned":true},true)
				_emit(events,tick,"arrivalWarning",_state.pending)
				return
		return
	if _state.has("dispatch") and p.surface == _state.dispatch.surface:
		var bay: Dictionary = _state.dispatch
		var fare: int = PROFILES.cableCarCorrelator.cost
		if tick >= budget.ready and budget.tokens >= fare and _eligible(bay,p,s):
			_state.pending = bay.duplicate()
			_state.pending.merge({"kind":"cableCarCorrelator","dueTick":tick+bay.warningTicks,
				"cost":fare,"priority":true})
			_state.ready = tick + 90
			_emit(events,tick,"arrivalWarning",_state.pending)
		return
	var cost: int = PROFILES[budget.next].cost
	if tick < budget.ready or cost > budget.tokens:
		return
	var global_cd: int = DENSITY_GLOBAL_CD.get(contact.detection, 90) if density_mode else 90
	_state.ready = tick + global_cd
	for slot in pad.arrivals:
		if not _eligible(slot,p,s):
			continue
		_state.pending = slot.duplicate()
		_state.pending.merge({"kind":budget.next,"dueTick":tick+slot.warningTicks,"cost":cost},true)
		_emit(events,tick,"arrivalWarning",_state.pending)
		break


func _spawn_density_pack(origin: Dictionary, pad: Dictionary, p: Dictionary, s: Dictionary,
		extra: int, tick: int, events: Array):
	var spawned := 0
	for off in PACK_OFFSETS:
		if spawned >= extra:
			break
		var cand := origin.duplicate()
		cand.x = int(origin.x) + int(off[0])
		cand.z = int(origin.z) + int(off[1])
		if cand.x < int(pad.x0) + U or cand.x > int(pad.x1) - U or cand.z < int(pad.z0) + U or cand.z > int(pad.z1) - U:
			continue
		if not visible(origin, cand, _solids):
			continue
		if not _eligible(cand, p, s):
			continue
		var kind := _draw()
		_post(s, cand, kind, tick)
		_accept(s.enemies.back(), p, tick, tick)
		cand.kind = kind
		_emit(events, tick, "reinforcement", cand, s.enemies.back().id)
		spawned += 1


func _accept(e: Dictionary, point: Dictionary, tick: int, observed: int):
	if e.has("yieldLeft"):
		e.yieldLeft = 0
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
	var decoy: Dictionary = contact.get("ghost",{}).get("decoy",{})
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
	# Two-metre cells only for large crowds. Keep the outer loop in simulation
	# order and update membership immediately after each actor's accepted step.
	var cells := {}
	if s.enemies.size()>32:
		for actor in s.enemies:
			var cell := _cell(actor)
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(actor)
	for e in s.enemies:
		var pad: Dictionary = _pads[e.surface]
		if e.role == "boss":
			if p.surface == e.surface and tick >= e.disruptedUntil and not e.get("charging",false):
				e.goalX = p.x
				e.goalZ = p.z
				_advance_actor(e,pad,false,s.enemies,cells)
			continue
		if not e.lostAt or tick >= e.lostAt + 180:
			if e.mode != "patrol":
				e.goalX = e.x
				e.goalZ = e.z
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
			# The observation timestamp also prevents investigating the
			# same origin twice or superseding fresher pursuit evidence.
			if decoy and tick < decoy.expiresTick and decoy.startedTick > e.observed \
					and _distance(e,decoy) <= radius*radius and visible(e,decoy,_solids):
				_accept(e,decoy,tick,decoy.startedTick)
				e.lostAt = tick
				e.mode = "investigation"
				e.aware = false
			elif _distance(e,p) <= radius*radius and visible(e,p,_solids):
				_accept(e,p,tick,tick)
				if e.role == "scout" and not blocked.has(pad.relay.id):
					_report(pad.id,{"to":pad.relay.id,"source":e.id,"sector":pad.sector,
						"emittedTick":tick,"expiresTick":tick+6,"x":p.x,"z":p.z})
			else:
				var report: Dictionary = _state.reports.get(pad.id,{})
				if report and report.emittedTick > e.observed:
					_accept(e,report,tick,report.emittedTick)
		if tick >= e.stillUntil:
			_advance_actor(e,pad,not blocked.has(pad.relay.id),s.enemies,cells)


static func _cell(actor: Dictionary) -> Vector2i:
	return Vector2i(actor.x >> 9,actor.z >> 9)


func _advance_actor(e: Dictionary, pad: Dictionary, relay_live: bool, squad: Array, cells: Dictionary):
	if cells.is_empty():
		_move(e,pad,relay_live,squad)
		return
	var old := _cell(e)
	var local := []
	# A step is shorter than 1 m. The extra metre includes the separation
	# test on the destination, including turns and committed sidesteps.
	for z in range(old.y-1,old.y+2):
		for x in range(old.x-1,old.x+2):
			var key := Vector2i(x,z)
			if cells.has(key):
				local.append_array(cells[key])
	_move(e,pad,relay_live,local)
	var now := _cell(e)
	if now!=old:
		cells[old].erase(e)
		if not cells.has(now):
			cells[now] = []
		cells[now].append(e)


# Alternate inner and outer circuits. The first leg crosses the pad.
# Subsequent goals only depend on the last waypoint and stable guard ID.
func _patrol(e: Dictionary, pad: Dictionary):
	var id := int(e.id)
	var width := (5 + id%3 if id%2 else 14 + id%4)*U
	var depth := (5 + id%4 if id%2 else 15 + id%6)*U
	if absi(e.goalX-pad.x) != width or absi(e.goalZ-pad.z) != depth:
		e.goalX = pad.x + (width if e.x < pad.x else -width)
		e.goalZ = pad.z - depth
	elif (e.goalX < pad.x) == (e.goalZ < pad.z):
		e.goalX = 2*pad.x-e.goalX
	else:
		e.goalZ = 2*pad.z-e.goalZ


@warning_ignore("integer_division")
func _move(e: Dictionary, pad: Dictionary, relay_live: bool, squad: Array):
	var goal := {"surface":e.surface,"x":e.goalX,"z":e.goalZ}
	var stop := 0
	if e.mode == "patrol":
		if _distance(e,goal) <= U*U:
			_patrol(e,pad)
			goal.x = e.goalX
			goal.z = e.goalZ
	elif e.aware:
		stop = 9*U
		if e.role == "boss":
			stop = 3*U
		if e.role in ["pursuer","interceptor"]:
			stop = U
		elif e.role == "scout":
			stop = 6*U
	if e.role == "warden" and relay_live:
		if e.aware:
			goal.x = clampi(goal.x,pad.relay.x-2*U,pad.relay.x+2*U)
			goal.z = clampi(goal.z,pad.relay.z-2*U,pad.relay.z+2*U)
		else:
			goal.x = pad.relay.x + (int(e.id)%3-1)*2*U
			goal.z = pad.relay.z + (int(e.id)/3%3-1)*2*U
		stop = 0
	if _distance(e,goal) <= stop*stop and visible(e,goal,_solids):
		return
	if not visible(e,goal,_solids):
		goal = _detour(e,goal)
	var carry: int = e.carry + ((800 if e.get("fast",false) else 460) if e.role=="boss" else PROFILES[e.kind].speed)
	e.carry = carry % 60
	var stride: int = carry / 60
	if e.get("yieldLeft",0)>0:
		if _sidestep(e,pad,squad,stride):
			return
		e.yieldLeft = 0
	var axes := ["x","z"]
	if absi(goal.z-e.z) > absi(goal.x-e.x):
		axes.reverse()
	for axis in axes:
		var delta: int = clampi(goal[axis]-e[axis],-stride,stride)
		if not delta:
			continue
		var next := {"surface":e.surface,"x":e.x,"z":e.z}
		next[axis] += delta
		if visible(e,next,_solids) and _free(next,e,squad):
			e[axis] = next[axis]
			return
	if e.mode != "patrol" or e.role == "warden":
		return
	# Pass on the right when two patrols meet. Commit for a body width
	# so the original waypoint does not pull both back into the same lane.
	e.yieldAxis = axes[1]
	e.yieldSign = signi(goal[axes[0]]-e[axes[0]]) * (1 if axes[0]=="x" else -1)
	for direction in [1,-1]:
		e.yieldSign *= direction
		e.yieldLeft = 320
		if _sidestep(e,pad,squad,stride):
			return
	e.yieldLeft = 0
	_patrol(e,pad)


func _sidestep(e: Dictionary, pad: Dictionary, squad: Array, stride: int) -> bool:
	var point := {"x":e.x,"z":e.z,"surface":e.surface}
	var delta := mini(stride,e.yieldLeft)
	point[e.yieldAxis] += delta*e.yieldSign
	if point.x < pad.x0+128 or point.x > pad.x1-128 or point.z < pad.z0+128 or point.z > pad.z1-128:
		return false
	if not visible(e,point,_solids) or not _free(point,e,squad):
		return false
	e[e.yieldAxis] = point[e.yieldAxis]
	e.yieldLeft -= delta
	return true


func _free(point: Dictionary, e: Dictionary, squad: Array) -> bool:
	for other in squad:
		if other.surface == e.surface and other.id != e.id and _distance(point,other) < U*U:
			return false
	return true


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


# One finite response per zone. A lost hold recalls pending arrivals, while
# guards already on the ground remain. Re-entry cannot farm fresh squads.
func _response_cost(amount: int, debit: bool) -> bool:
	# Cross-district dispatch draws only from existing sector balances.
	for bank in _state.districts.values():
		var used := mini(amount,bank.tokens)
		if debit:
			bank.tokens -= used
		amount -= used
		if not amount:
			return true
	return false


func exit_pressure(route: Dictionary, tick: int, events: Array):
	if _state.pending:
		_emit(events,tick,"arrivalCancelled",_state.pending)
		_state.pending = {}
	if _state.has("exitZone"):
		_state.remaining[_state.exitZone] = _state.summons
		_state.erase("arena")
		_state.erase("summons")
		_state.erase("exitZone")
		_state.erase("exitEnd")
	if route:
		if not _state.has("remaining"):
			_state.remaining = {}
		_state.exitZone = route.kind
		_state.exitEnd = tick+route.required-1
		_state.arena = route.surface
		_state.summons = _state.remaining.get(route.kind,route.pressure)


func reserve_boss(surface: String):
	_state.bossSlot = surface

func start_boss(surface: String,tick: int,events: Array):
	_state.erase("bossSlot")
	_state.arena = surface
	_state.summons = 0
	if _state.pending:
		_emit(events,tick,"arrivalCancelled",_state.pending)
		_state.pending = {}

func summon(count: int):
	_state.summons = mini(6,_state.summons+count)

func end_boss(tick: int,live: Dictionary,events: Array,second := false):
	if _state.pending:
		_emit(events,tick,"arrivalCancelled",_state.pending)
	_state.erase("arena")
	_state.erase("summons")
	var ids := []
	for e in live.enemies.duplicate():
		if e.get("summoned",false):
			ids.append(e.id)
			_emit(events,tick,"withdrawn",e,e.id)
			live.enemies.erase(e)
	live.forecasts = live.forecasts.filter(func(f): return f.sourceId not in ids)
	_solids = _solids.filter(func(wall): return wall.until != ("moderate" if second else "daemon"))
	respite(tick)
