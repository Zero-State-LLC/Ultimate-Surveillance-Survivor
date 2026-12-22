extends RefCounted
## Fixed Camera contact for admitted Civic Seam recipes.
const Source := preload("res://world_source.gd")
const U := Source.TUNING.unit
const CONFIDENCE_GAIN := 12
const SPIKE := 150
const FLOOR_STEP := 50
const FLOOR_LIMIT := 500
const HUNTED := 700
const LOCKDOWN := 900
const Alerts := preload("res://alerts.gd")
var _alerts: Alerts
var _state := {}
var _fields := {}


# Clip a fixed tile pattern to the registered pad. The socket's mount
# casts a stepped shadow across the two outward bands.
static func _field(socket: Dictionary, pad: Dictionary, mount: Dictionary) -> Array:
	var lo := maxi(pad.z0, socket.z - 11 * U)
	var hi := mini(pad.z1, socket.z + 11 * U)
	var direction := signi(mount.x0 - socket.x)
	var near: int = mount.x0 if direction > 0 else mount.x1
	var inward: int = socket.x - direction * 8 * U
	var field := [{"x0":mini(near,inward), "x1":maxi(near,inward), "z0":lo, "z1":hi}]
	for width in [4, 8]:
		var far_edge: int = socket.x + direction * width * U
		var depth: int = width * U / 2
		field.append({"x0":mini(near,far_edge), "x1":maxi(near,far_edge), "z0":lo, "z1":socket.z-depth})
		field.append({"x0":mini(near,far_edge), "x1":maxi(near,far_edge), "z0":socket.z+depth, "z1":hi})
		near = far_edge
	return field


static func floor_after_loss(current: int) -> int:
	return mini(FLOOR_LIMIT,current+FLOOR_STEP)


static func _bounds(box: Dictionary) -> Rect2i:
	return Rect2i(box.x0, box.z0, box.x1 - box.x0, box.z1 - box.z0)


# Remove the shadow interior. Adjacent tiles share closed edges so the
# projected perimeter has no gaps and a graze of the lit rim still counts.
static func _subtract(spans: Array[Rect2i], shadow: Rect2i) -> Array[Rect2i]:
	var result: Array[Rect2i] = []
	for span in spans:
		var cut := span.intersection(shadow)
		if not cut.has_area():
			result.append(span)
			continue
		var lo := span.position
		var hi := span.end
		if cut.position.y > lo.y:
			result.append(Rect2i(lo.x, lo.y, span.size.x, cut.position.y - lo.y))
		if cut.end.y < hi.y:
			result.append(Rect2i(lo.x, cut.end.y, span.size.x, hi.y - cut.end.y))
		if cut.position.x > lo.x:
			result.append(Rect2i(lo.x, cut.position.y, cut.position.x - lo.x, cut.size.y))
		if cut.end.x < hi.x:
			result.append(Rect2i(cut.end.x, cut.position.y, hi.x - cut.end.x, cut.size.y))
	return result


# Authored cardinal optics. Each blocker masks its full width from the
# near face to the far rim. Outward edges flare by 1 m per depth step.
static func _civic_field(socket: Dictionary, pad: Dictionary, mount: Dictionary, blockers: Array) -> Array:
	var a: Array = socket.aperture
	var window := Rect2i(a[0], a[1], a[2]-a[0], a[3]-a[1]).intersection(_bounds(pad))
	var spans: Array[Rect2i] = [window]
	var lens := _bounds(mount).get_center()
	var axis := 1 if socket.x == lens.x else 0
	var across := 1 - axis
	var forward: bool = Vector2i(socket.x,socket.z)[axis] > lens[axis]
	for box in blockers:
		if box.surface != pad.id or not (box.coverMask & Source.CIVIC_TUNING.sightMask):
			continue
		var mask := _bounds(box)
		if not window.intersects(mask):
			continue
		var lo := mask.position
		var hi := mask.end
		if forward:
			hi[axis] = window.end[axis]
		else:
			lo[axis] = window.position[axis]
		while lo[axis] < hi[axis]:
			spans = _subtract(spans, Rect2i(lo, hi-lo))
			if lo[across] < lens[across]:
				lo[across] -= U
			if hi[across] > lens[across]:
				hi[across] += U
			if forward:
				lo[axis] += Source.CIVIC_TUNING.shadowStep * U
			else:
				hi[axis] -= Source.CIVIC_TUNING.shadowStep * U
	var field := []
	for span in spans:
		field.append({"x0":span.position.x, "z0":span.position.y, "x1":span.end.x, "z1":span.end.y})
	return field


func reset(recipe: Dictionary, network := false) -> Dictionary:
	_state = {"cameras":[], "exposure":0, "detection":"hidden", "clearTicks":0, "recoveryFloor":0}
	_alerts = Alerts.new(recipe) if network else null
	if network:
		_state.alerts = _alerts.state
	_fields.clear()
	var by_id := {}
	for row in recipe.surfaces + recipe.solids:
		by_id[row.id] = row
	var civic: bool = recipe.request.generatorVersion == Source.CIVIC_TUNING.generatorVersion
	var blockers: Array = recipe.solids + recipe.screens if civic else []
	for socket in recipe.sockets:
		if socket.kind != "camera":
			continue
		var pad: Dictionary = by_id[socket.surface]
		var mount: Dictionary = by_id[socket.mount]
		var field := _civic_field(socket, pad, mount, blockers) if civic else _field(socket, pad, mount)
		_fields[socket.id] = field
		var camera := {"id":socket.id, "surface":socket.surface,
			"x":socket.x, "y":socket.y, "z":socket.z, "field":field,
			"status":"active", "mode":"fixed", "alive":true, "integrity":3,
			"contact":false, "confidence":0}
		if civic:
			camera.sensor = socket.sensor
			camera.mount = socket.mount
		_state.cameras.append(camera)
	return snapshot()


func snapshot() -> Dictionary:
	return _state.duplicate(true)


static func _contains(camera: Dictionary, player: Dictionary) -> bool:
	if camera.surface != player.surface:
		return false
	for rect in camera.field:
		if player.x >= rect.x0 and player.x <= rect.x1 and player.z >= rect.z0 and player.z <= rect.z1:
			return true
	return false


static func _detection(score: int) -> String:
	if score >= LOCKDOWN:
		return "lockdown"
	if score >= HUNTED:
		return "hunted"
	if score >= 400:
		return "tracked"
	return "observed" if score >= 200 else "hidden"


static func _fact(events: Array, tick: int, id: String, kind: String, data: Dictionary):
	events.append({"phase":8,"tick":tick,"ordinal":events.size(),"eventType":kind,
		"primaryId":id,"secondaryId":id,"insertionSeq":events.size(),"payload":data})


# The combat phase sums Fog pulses. Dead Air consumes only the first
# eligible pulse in event order, including on the dodge start tick.
@warning_ignore("integer_division")
func _jam_pulse(tick: int, pulse: int, facts: Array, dead_air: bool) -> int:
	var jammer: Dictionary = _state.jammer
	if dead_air:
		for event in facts:
			if event.eventType == "dodgeStarted":
				jammer.cancelUntil = tick + 36
	if pulse <= 0:
		return pulse
	if tick < jammer.cancelUntil:
		var cancel := pulse
		for event in facts:
			if event.eventType in ["fogPulse","observationPulse"] and event.payload.amount > 0:
				cancel = mini(pulse,event.payload.amount)
				break
		pulse -= cancel
		jammer.cancelUntil = 0
	return (pulse*75+50)/100


func _ghost_step(tick: int, player: Dictionary, facts: Array, long_fade: bool) -> Dictionary:
	if not _state.has("ghost"):
		_state.ghost = {"concealedUntil":0,"decoy":{},"dodge":{}}
	var ghost: Dictionary = _state.ghost
	if ghost.decoy and tick >= ghost.decoy.expiresTick:
		ghost.decoy = {}
	for event in facts:
		if event.eventType == "dodgeStarted":
			ghost.concealedUntil = tick + (48 if long_fade else 30)
			if long_fade:
				ghost.decoy = {"startedTick":tick,"expiresTick":tick+60,
					"x":event.payload.x,"z":event.payload.z,"surface":event.payload.get("surface",player.surface)}
			ghost.dodge = {"startedTick":tick,"fields":[],"evaded":false,"hurt":false,"ended":false}
		elif ghost.dodge:
			match event.eventType:
				"dodgeEnded":
					ghost.dodge.ended = true
				"damage":
					if event.secondaryId == player.id and event.payload.amount > 0:
						ghost.dodge.hurt = true
				"evaded":
					if event.payload.get("projectile",false):
						ghost.dodge.evaded = true
	return ghost


# Only a geometric exit from a still-live field counts. Disabling the
# last Camera alone cannot manufacture a clean crossing.
func _finish_dodge(tick: int, id: String, build: Dictionary, events: Array):
	var dodge: Dictionary = _state.ghost.dodge
	var inside := false
	for camera in _state.cameras:
		if camera.rawContact:
			inside = true
			if camera.id not in dodge.fields:
				dodge.fields.append(camera.id)
		elif camera.status != "active":
			dodge.fields.erase(camera.id)
	if not dodge.ended:
		return
	var crossing: bool = not inside and not dodge.fields.is_empty() and not dodge.hurt
	if build.get("syncEligible",true) and (crossing or (dodge.evaded and not dodge.hurt)):
		_fact(events,tick,id,"countermeasureFeat",{"kind":"ghostStep"})
	if crossing and build.get("specialization") == "slipstream":
		_fact(events,tick,id,"slipstream",{"startedTick":dodge.startedTick})
	_state.ghost.dodge = {}


@warning_ignore("integer_division")
func step(tick: int, player: Dictionary, disabled: Dictionary, pulse := 0,
		build: Dictionary = {}, facts: Array = [], release := false) -> Dictionary:
	var events := []
	var gain := 0
	var lost := []
	var ghost := {}
	if build.get("branch") == "ghostStep":
		ghost = _ghost_step(tick,player,facts,build.get("specialization") == "longFade")
	for camera in _state.cameras:
		if camera.alive:
			camera.status = disabled.get(camera.id, "active")
			camera.field = _fields[camera.id] if camera.status == "active" else []
			if camera.status == "destroyed":
				camera.alive = false
				camera.integrity = 0
				camera.confidence = 0
				lost.append(camera.id)
		var seen := _contains(camera, player)
		if ghost:
			camera.rawContact = seen
			seen = seen and tick >= ghost.concealedUntil
		if seen != camera.contact:
			camera.contact = seen
			events.append({"phase":5, "tick":tick, "ordinal":events.size(), "eventType":"cameraContact",
				"primaryId":camera.id, "secondaryId":player.id, "insertionSeq":events.size(),
				"payload":{"contact":seen}})
		if not camera.alive:
			continue
		if seen:
			camera.confidence = mini(1000, camera.confidence + CONFIDENCE_GAIN)
			gain += 1 if build.get("liberties",false) else 2
		else:
			camera.confidence = maxi(0, camera.confidence - 6)
	var direct := gain
	if _alerts:
		gain += _alerts.advance(tick, disabled, events)
		for camera in _state.cameras:
			if camera.contact:
				_alerts.emit(tick, camera, player, CONFIDENCE_GAIN, events)
	if ghost and ghost.dodge:
		_finish_dodge(tick,player.id,build,events)
	var exposure: int = _state.exposure
	for id in lost:
		exposure += SPIKE
		_state.recoveryFloor = floor_after_loss(_state.recoveryFloor)
		events.append({"phase":8, "tick":tick, "ordinal":events.size(), "eventType":"tamperSpike",
			"primaryId":id, "secondaryId":player.id, "insertionSeq":events.size(),
			"payload":{"amount":SPIKE}})
	if build.get("branch") == "signalJammer":
		if not _state.has("jammer"):
			_state.jammer = {"attenuated":0,"progress":0,"cancelUntil":0,"carry":50}
		var jammer: Dictionary = _state.jammer
		var scaled: int = direct*65 + jammer.carry
		jammer.carry = scaled % 100
		var reduced := mini(24, gain - direct + scaled/100)
		# Compare the two final scores with identical Relay and Tamper
		# effects so saturation at either cap cannot generate progress.
		var before := mini(1000,exposure + mini(24,gain) + pulse)
		pulse = _jam_pulse(tick,pulse,facts,build.get("specialization") == "deadAir")
		exposure += reduced + pulse
		var saved := before - mini(1000,exposure)
		jammer.attenuated += saved
		jammer.progress = jammer.progress + saved if build.get("syncEligible",true) else 0
		if jammer.progress >= 12:
			jammer.progress = 0
			_fact(events,tick,player.id,"countermeasureFeat",{"kind":"signalJammer"})
	else:
		exposure += mini(24,gain) + pulse
	_state.clearTicks = 0 if gain or lost or pulse else _state.clearTicks + 1
	var short_memory: bool = build.get("specialization") == "shortMemory"
	var delay := 30 if short_memory else 60
	if "fieldDiscipline" in build.get("perks",[]):
		delay = maxi(18,delay-12)
	if _state.clearTicks > delay and exposure > _state.recoveryFloor:
		exposure = maxi(_state.recoveryFloor, exposure - (4 if short_memory else 3))
	if release:
		exposure = 700
		_state.clearTicks = 0
	_state.exposure = mini(1000, exposure)
	var next := _detection(_state.exposure)
	if (release or _state.detection != "lockdown") and next != _state.detection:
		events.append({"phase":8, "tick":tick, "ordinal":events.size(), "eventType":"detectionChanged",
			"primaryId":player.id, "secondaryId":player.id, "insertionSeq":events.size(),
			"payload":{"from":_state.detection, "to":next, "exposure":_state.exposure}})
		_state.detection = next
	return {"snapshot":snapshot(), "events":events}
