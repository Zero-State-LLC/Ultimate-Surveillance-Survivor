extends "res://cues.gd"
## Practice audio. Match the fixed heading of city.gd, independent of camera height.
const STATUS := {"disrupted":"DISRUPTED", "marked":"MARKED", "guardSpent":"GUARD USED",
	"markedSpent":"MARK USED", "interrupted":"INTERRUPTED", "evaded":"EVADED", "guarded":"GUARDED"}
const NETWORK := {"nodeDestroyed":"DESTROYED", "nodeSuppressed":"SUPPRESSED",
	"nodeRestored":"RESTORED", "tamperSpike":"TAMPER", "alertDropped":"ALERT LOST"}
const REWARD := {"traceAcquired":"TRACE", "choiceOffered":"CHOOSE", "choicePicked":"UPGRADED",
	"primed":"PRIMED"}

var _last_beat := -1
var _last_tick := -1
var _last_ordinal := -1
var _heading := Basis.looking_at(Vector3(-7,0,-14),Vector3.UP)
var _captions: Array[Dictionary] = []
var _effects_db := 0.0
var _movement_db := 0.0
var _local_levels: Array[float] = []

func caption() -> String:
	return "  /  ".join(_captions.map(func(entry): return entry.text))

func _point(actor: Dictionary) -> Vector3:
	return Vector3(actor.x,actor.get("y",0),actor.z)/256.0

func _direction(delta: Vector3) -> String:
	var offset := _heading.inverse() * delta
	if is_zero_approx(offset.x) and is_zero_approx(offset.z):
		return ""
	if absf(offset.x) >= absf(offset.z):
		return " LEFT" if offset.x < 0 else " RIGHT"
	return " UP" if offset.z < 0 else " DOWN"

var _listener := AudioListener3D.new()
var _voices: Array[AudioStreamPlayer3D] = []
var _priority: Array[int] = []

func _ready():
	super()
	_local_levels.resize(players.size())
	add_child(_listener)
	_listener.make_current()
	for i in 8:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 12
		voice.max_db = 0
		add_child(voice)
		_voices.append(voice)
		_priority.append(0)
	clips.boarding = _sample(0.12,[587.33,880.0],0,0)
	clips.enter = _sample(0.32,[293.66,440.0,587.33],0,0)
	clips.leave = _sample(0.32,[440.0,293.66,220.0],0,0)
	clips.contact = _sample(0.24,[500.0,750.0],200,0)
	clips.warning = _sample(0.29,[640.0,640.0],100,0.02)
	clips.hit = _sample(0.12,[320.0],-148,0.1)

	clips.alert = _sample(0.27,[740.0,554.37],-45,0)
	clips.escalation = _sample(0.34,[294.0,392.0,588.0],72,0)
	clips.phase = _sample(0.53,[196.0,293.66,392.0],-104,0.04)
	clips.status = _sample(0.17,[368.0,552.0],-54,0.07)
	clips.ricochetPulse = _sample(0.16,[558.0,842.0],235,0.10)
	clips.hurt = _sample(0.29,[162.0,118.0],-43,0.45)
	clips.sync = _sample(0.45,[523.25,659.25,783.99],0,0)
	clips.civicPulse = _sample(0.14,[410.0],-155,0.09)
	clips.chorus = _sample(0.19,[440.0,554.37,659.25],-90,0)
	clips.arcLoom = _sample(0.16,[240.0,720.0],320,0.24)
	clips.afterimage = _sample(0.18,[880.0,440.0],-205,0.12)

func _source(before: Dictionary, state: Dictionary, id: String) -> Vector3:
	for snapshot in [state,before]:
		for group in [snapshot.pulse.enemies,snapshot.get("nodes",{}).get("nodes",[]),
				snapshot.get("contact",{}).get("cameras",[])]:
			for actor in group:
				if actor.id == id:
					return _point(actor)
	return _listener.position

func _play(key: String, point: Vector3, priority: int):
	if muted:
		return
	var slot := 0
	for i in _voices.size():
		if not _voices[i].playing:
			slot = i
			break
		if _priority[i] < _priority[slot]:
			slot = i
	var voice := _voices[slot]
	if voice.playing and _priority[slot] > priority:
		return
	_priority[slot] = priority
	voice.position = point
	voice.stream = clips[key]
	voice.volume_db = _level(priority)
	voice.play()

func _level(priority: int) -> float:
	return _effects_db + (-7 if priority >= 3 else -15)

func set_gains(master: float, effects: float, movement: float):
	master = clampf(master,0,1)
	_effects_db = linear_to_db(maxf(0.00001,master * clampf(effects,0,1)))
	_movement_db = linear_to_db(maxf(0.00001,master * clampf(movement,0,1)))
	for i in players.size():
		players[i].volume_db = _local_levels[i] + _movement_db
	for i in _voices.size():
		_voices[i].volume_db = _level(_priority[i])

func cue(name_key: String, db := -7.0):
	if not muted:
		_local_levels[cursor] = db
		super(name_key,db + _movement_db)

func toggle():
	super()
	if muted:
		for voice in _voices:
			voice.stop()

func reset():
	_last_beat = -1
	_last_tick = -1
	_last_ordinal = -1
	_captions.clear()
	for voice in players + _voices:
		voice.stop()
		voice.stream = null

func shutdown():
	reset()
	_listener.clear_current()

func _announce(tick: int, key: String, label: String, position: Vector3, priority: int, forecast := "", camera := ""):
	_play(key,position,priority)
	var text := label + _direction(position-_listener.position)
	_captions = _captions.filter(func(entry): return entry.text != text and (not camera or entry.camera != camera))
	# Newest wins ties. Never replace a warning with routine feedback.
	var slot := 0
	while slot < _captions.size() and priority < _captions[slot].priority:
		slot += 1
	_captions.insert(slot,{"text":text,"priority":priority,"until":tick+66,
		"label":label,"origin":position,"forecast":forecast,"camera":camera})
	if _captions.size() > 2:
		_captions.pop_back()

func present(before: Dictionary, state: Dictionary, events: Array):
	_listener.transform = Transform3D(_heading,_point(state.player))
	var hold: Dictionary = state.get("extraction",{})
	if hold.get("active","") and state.tick!=_last_beat and state.get("terminal","")=="":
		for zone in hold.routes:
			var left: int = zone.required-hold.hold
			if zone.kind==hold.active and left in [60,120,180]:
				_last_beat = state.tick
				_play("boarding",_listener.position,1)
	var active := {}
	for forecast in state.pulse.get("forecasts",[]):
		if not forecast.get("spent",false):
			active[forecast.id] = true
	for ps in state.pulse.get("patternProjectiles",[]):
		if state.tick < int(ps.get("hitTick",0)):
			active[ps.get("volleyId","")] = true
	_captions = _captions.filter(func(entry):
		# Checkpoint respite can clear the sole pending arrival without a cancellation event.
		if entry.label == "ARRIVAL" and state.has("director") and not state.director.pending:
			return false
		return state.tick < entry.until and (not entry.forecast or active.has(entry.forecast)))
	# Active warnings follow the listener. Past impacts retain the bearing at hit time.
	for entry in _captions:
		if entry.forecast or entry.camera or entry.label == "ARRIVAL":
			entry.text = entry.label + _direction(entry.origin-_listener.position)
	for event in events:
		# Accepted batches are ordered. A choice may append to the same tick.
		if event.has("ordinal"):
			if event.tick < _last_tick or (event.tick == _last_tick and event.ordinal <= _last_ordinal):
				continue
			_last_tick = event.tick
			_last_ordinal = event.ordinal
		match event.eventType:
			"daemonPhase","moderatePhase":
				_announce(state.tick,"phase","PHASE "+str(event.payload.fact.phase),_listener.position,3)
			"warning":
				if event.payload.has("id") and not active.has(event.payload.id):
					continue
				var origin := _source(before,state,event.primaryId)
				if event.payload.get("kind") in ["improperSearchDaemon","algorithmicModerate"] and event.payload.shape in ["disk","ring"]:
					origin = _point(event.payload)
				var warn_label: String = event.payload.get("pattern", event.payload.get("shape","disk")).to_upper()
				_announce(state.tick,"warning",warn_label,origin,4,event.payload.get("id",""))
			"cameraContact":
				_announce(state.tick,"contact","CONTACT" if event.payload.contact else "LOST",_source(before,state,event.primaryId),3,"",event.primaryId)
			"damage":
				if event.secondaryId == state.player.id:
					var source := _source(before,state,event.primaryId)
					_announce(state.tick,"hurt","HURT %d" % event.payload.amount,source,4)
				else:
					var sound: String = event.payload.kind if event.payload.get("secondary",false) else "hit"
					_play(sound,_source(before,state,event.secondaryId),1)
			"syncGranted":
				_announce(state.tick,"sync","SYNC READY",_listener.position,2)
			"launch":
				_play(state.pulse.get("loadout","civicPulse"),_listener.position,1)

			"extractionArmed":
				_announce(state.tick,"tag","EXITS OPEN",_listener.position,2)
			"exitEntered","exitReset":
				_captions = _captions.filter(func(entry): return entry.label not in ["HOLD STARTED","HOLD RESET"])
				var entered: bool = event.eventType=="exitEntered"
				_announce(state.tick,"enter" if entered else "leave","HOLD STARTED" if entered else "HOLD RESET",_listener.position,2)
			"studyEnded":
				if event.payload.result == "extracted":
					_announce(state.tick,"finish","EXTRACTED",_listener.position,4)
				if event.payload.result == "clear":
					_announce(state.tick,"finish","CLEAR",_listener.position,4)
			"syncSpent":
				_captions = _captions.filter(func(entry): return entry.text != "SYNC READY")
				_announce(state.tick,"status","SYNC USED",_listener.position,2)
			"arrivalCancelled","reinforcement":
				_captions = _captions.filter(func(entry): return entry.label != "ARRIVAL")
			"arrivalWarning":
				_announce(state.tick,"warning","ARRIVAL",_point(event.payload),3)
			"alertDelivered":
				_announce(state.tick,"alert","ALERT",_source(before,state,event.secondaryId),2)
			"detectionChanged":
				_captions = _captions.filter(func(entry): return entry.text not in ["HIDDEN","OBSERVED","TRACKED","HUNTED","LOCKDOWN"])
				_announce(state.tick,"escalation",event.payload.to.to_upper(),_listener.position,3)
			"nodeHit":
				_play("hit",_source(before,state,event.primaryId),1)
			"networkBlackout":
				_announce(state.tick,"finish","BLACKOUT",_listener.position,3)
			_:
				var kind: String = event.eventType
				if kind == "interrupted":
					_announce(state.tick,"status",STATUS[kind],_source(before,state,event.primaryId),2)
				elif STATUS.has(kind):
					_announce(state.tick,"status",STATUS[kind],_source(before,state,event.secondaryId),1)
				elif NETWORK.has(kind):
					_announce(state.tick,"alert",NETWORK[kind],_source(before,state,event.primaryId),2)
				elif REWARD.has(kind):
					if kind == "choicePicked":
						_captions = _captions.filter(func(entry): return entry.text != "CHOOSE")
					_announce(state.tick,"tag",REWARD[kind],_listener.position,2)
