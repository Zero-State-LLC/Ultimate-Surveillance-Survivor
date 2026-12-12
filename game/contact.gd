extends RefCounted
## Fixed Camera contact for admitted Civic Seam 001 recipes.
const U := preload("res://world_source.gd").TUNING.unit
const CONFIDENCE_GAIN := 12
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


func reset(recipe: Dictionary, network := false) -> Dictionary:
	_state = {"cameras":[], "exposure":0, "detection":"hidden", "clearTicks":0, "recoveryFloor":0}
	_alerts = Alerts.new(recipe) if network else null
	if network:
		_state.alerts = _alerts.state
	_fields.clear()
	var by_id := {}
	for row in recipe.surfaces + recipe.solids:
		by_id[row.id] = row
	for socket in recipe.sockets:
		if socket.kind != "camera":
			continue
		var field := _field(socket, by_id[socket.surface], by_id[socket.mount])
		_fields[socket.id] = field
		_state.cameras.append({"id":socket.id, "surface":socket.surface,
			"x":socket.x, "y":socket.y, "z":socket.z, "field":field,
			"status":"active", "mode":"fixed", "alive":true, "integrity":3,
			"contact":false, "confidence":0})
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


func step(tick: int, player: Dictionary, disabled: Dictionary, pulse := 0) -> Dictionary:
	var events := []
	var gain := 0
	var lost := []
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
		if seen != camera.contact:
			camera.contact = seen
			events.append({"phase":5, "tick":tick, "ordinal":events.size(), "eventType":"cameraContact",
				"primaryId":camera.id, "secondaryId":player.id, "insertionSeq":events.size(),
				"payload":{"contact":seen}})
		if not camera.alive:
			continue
		if seen:
			camera.confidence = mini(1000, camera.confidence + CONFIDENCE_GAIN)
			gain += 2
		else:
			camera.confidence = maxi(0, camera.confidence - 6)
	if _alerts:
		gain += _alerts.advance(tick, disabled, events)
		for camera in _state.cameras:
			if camera.contact:
				_alerts.emit(tick, camera, player, CONFIDENCE_GAIN, events)
	var exposure: int = _state.exposure + mini(24, gain) + pulse
	for id in lost:
		exposure += 150
		_state.recoveryFloor = mini(500, _state.recoveryFloor + 50)
		events.append({"phase":8, "tick":tick, "ordinal":events.size(), "eventType":"tamperSpike",
			"primaryId":id, "secondaryId":player.id, "insertionSeq":events.size(),
			"payload":{"amount":150}})
	_state.clearTicks = 0 if gain or lost or pulse else _state.clearTicks + 1
	if _state.clearTicks > 60 and exposure > _state.recoveryFloor:
		exposure = maxi(_state.recoveryFloor, exposure - 3)
	_state.exposure = mini(1000, exposure)
	var next := _detection(_state.exposure)
	if _state.detection != "lockdown" and next != _state.detection:
		events.append({"phase":8, "tick":tick, "ordinal":events.size(), "eventType":"detectionChanged",
			"primaryId":player.id, "secondaryId":player.id, "insertionSeq":events.size(),
			"payload":{"from":_state.detection, "to":next, "exposure":_state.exposure}})
		_state.detection = next
	return {"snapshot":snapshot(), "events":events}
