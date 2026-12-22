extends Node3D
## Creator Studio supplies the stage, lights and camera. Present from a seekable timeline
## without a kernel, controller, imported scene or independent animation clock.
const Actor := preload("res://sdk_actor.gd")
const Player := preload("res://sdk_player.gd")
const Horde := preload("res://horde_mesh.gd")
const Moderate := preload("res://moderate_view.gd")
const Impact := preload("res://impact.gd")

var _decl := {}
var _model: Node3D
var _impact: Impact

func show_actor(decl: Dictionary, motion: String, phase: float, distant: bool = false):
	if decl != _decl:
		if _model:
			_model.free()
			_model = null
		if _impact:
			_impact.free()
			_impact = null
		_decl = {}
		if not Actor.check(decl).ok:
			return
		_decl = decl.duplicate(true)
		match decl.role:
			"player":
				_model = Player.new(_decl)
				_model.rotation.y = PI
			"enemy":
				_model = Horde.new(_decl)
				_model.reset()
			"boss":
				_model = Moderate.new()
				_model.bind_skin(_decl)
		add_child(_model)
	if not _model:
		return
	var t := clampf(phase, 0.0, 1.0)
	if decl.role == "player":
		_model.scrub(motion, t)
		return
	_model.visible = motion != "defeat"
	if _impact:
		_impact.visible = motion == "defeat"
	if motion == "defeat":
		_defeat(t)
	elif decl.role == "enemy":
		_vendor(motion, t, distant)
	else:
		_court(motion, t)

func _vendor(motion: String, t: float, distant: bool):
	var vendor := {"id": "125", "kind": "victorianVendor", "x": 0, "y": 0, "z": 0, "hp": 46,
		"aware": motion != "spawn" and motion != "idle"}
	var tick := roundi(39*t)
	var forecasts := []
	match motion:
		"warning":
			tick = roundi(47*t)
			forecasts.append({"sourceId": "125", "hitTick": 48})
		"attack", "recovery":
			tick = 48 + (roundi(5*t) if motion == "attack" else 6+roundi(12*t))
			_model.consume([{"eventType":"evaded", "tick":48, "primaryId":"125", "payload":{"kind":"victorianVendor"}}])
	# Only the pre-existing projection distance changes. Inspection framing stays fixed.
	var camera := Vector3(-Horde.DETAIL_HIGH-1, 25, 0) if distant else Vector3.ZERO
	_model.present({"tick":tick, "pulse":{"enemies":[vendor], "forecasts":forecasts}}, {}, false, false, "high", camera)

func _court(motion: String, t: float):
	# Representative phase-three attack followed by its actual exposure window.
	var tick := roundi(59*t)
	var boss := {"phase":3, "policy":"safety", "transitionUntil":0, "vulnerableFrom":61,
		"vulnerableUntil":211, "forecast":{}}
	match motion:
		"spawn", "idle":
			boss.phase = 1
			boss.policy = ""
		"warning":
			boss.forecast = {"dueTick":60}
		"attack":
			tick = 60
		"recovery":
			tick = 61+roundi(149*t)
	_model.present({"tick":tick, "moderate":boss}, false)

func _defeat(t: float):
	# The encounter removes a dead actor immediately, leaving the real grounded gold burst.
	var player := {"id":"124", "x":0, "y":0, "z":512, "dodgeTicks":0}
	var state := {"tick":0, "player":player, "pulse":{"enemies":[]}}
	if not _impact:
		_impact = Impact.new()
		add_child(_impact)
		var before := {"tick":0, "player":player, "pulse":{"enemies":[{"id":"125", "x":0, "y":0, "z":0}]}}
		_impact.consume(before, state, [
			{"eventType":"damage", "secondaryId":"125", "tick":0, "payload":{}},
			{"eventType":"defeated", "secondaryId":"125", "tick":0}])
	state.tick = roundi(29*t)
	_impact.present(state, {}, false, false)
