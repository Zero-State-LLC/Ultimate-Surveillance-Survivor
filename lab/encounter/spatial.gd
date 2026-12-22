extends "res://cues.gd"
## Practice audio. Match the fixed heading of city.gd, independent of camera height.
## U-16 sound design: soundscape.gd names the cue for each fact (surveillance, enemy identity,
## terminal result); its recipes render once on a worker and replace the generic tones when ready.
## Urgent voices (priority 3+) use the Alerts bus; routine ones use Effects, which ducks under
## critical facts. Every new sound keeps the caption the fact already had, or adds one.
const Soundscape := preload("res://soundscape.gd")
const Synth := preload("res://synth.gd")
const Mix := preload("res://mix.gd")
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
var _render := Thread.new()
var _cancel := Semaphore.new()
var _duck := 0.0
var _last_defeat := -1000
# Set while one fact is handled: a critical fact's cue always sounds above the duck it causes.
var _critical := false
# Routine notices keep their own bounded lifetimes while live attacks take both rows.
var _notices: Array[Dictionary] = []

func caption() -> String:
	return "  /  ".join(_captions.map(func(entry): return entry.text))

func _point(actor: Dictionary) -> Vector3:
	return Vector3(actor.x,actor.get("y",0),actor.z)/256.0

const Info := preload("res://overlay.gd")
const Bearings := preload("res://bearings.gd")

func _direction(delta: Vector3, attack := false) -> String:
	var word := Bearings.direction(delta,_heading,attack)
	return "" if word.is_empty() else " "+word

var _listener := AudioListener3D.new()
var _voices: Array[AudioStreamPlayer3D] = []
var _priority: Array[int] = []

func _ready():
	super()
	Mix.ensure()
	for voice in players:
		voice.bus = Mix.EFFECTS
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
	_render.start(_compose,Thread.PRIORITY_LOW)

## True once the designed cues have replaced the generic fallbacks.
func prepared() -> bool:
	return clips.has("acquire")

func _compose() -> Dictionary:
	var designed := {}
	var table := Soundscape.cues()
	for key in table:
		if _cancel.try_wait():
			return {}
		designed[key] = Synth.render(table[key])
	return designed

func _process(delta: float):
	if _render.is_started() and not _render.is_alive():
		clips.merge(_render.wait_to_finish())
	_duck = maxf(0.0,_duck-delta)
	Mix.duck(Mix.EFFECTS,Mix.depth(_duck))

func _exit_tree():
	_stop_render()

func _stop_render():
	if _render.is_started():
		_cancel.post()
		_render.wait_to_finish()

# Designed cue when rendered, else the generic tone.
func _clip(key: String, fallback: String) -> String:
	return key if key and clips.has(key) else fallback

func _source(before: Dictionary, state: Dictionary, id: String) -> Vector3:
	for snapshot in [state,before]:
		for group in [snapshot.pulse.enemies,snapshot.get("nodes",{}).get("nodes",[]),
				snapshot.get("contact",{}).get("cameras",[])]:
			for actor in group:
				if actor.id == id:
					return _point(actor)
	return _listener.position

func _kind(before: Dictionary, state: Dictionary, id: String) -> String:
	for snapshot in [state,before]:
		for actor in snapshot.get("pulse",{}).get("enemies",[]):
			if actor.id == id:
				return actor.get("kind","")
	return ""

func _play(key: String, point: Vector3, priority: int):
	if muted or _effects_db <= -80:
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
	voice.bus = Mix.ALERTS if priority >= 3 or _critical else Mix.EFFECTS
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
		if _effects_db <= -80:
			_voices[i].stop()
	if _movement_db <= -80:
		for voice in players:
			voice.stop()

func cue(name_key: String, db := -7.0):
	if not muted and _movement_db > -80:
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
	_last_defeat = -1000
	_duck = 0.0
	Mix.duck(Mix.EFFECTS,0.0)
	_captions.clear()
	_notices.clear()
	for voice in players + _voices:
		voice.stop()
		voice.stream = null

func shutdown():
	_stop_render()
	reset()
	_listener.clear_current()

func _announce(tick: int, key: String, label: String, position: Vector3, priority: int, forecast := "", camera := ""):
	_play(key,position,priority)
	var text := label + _direction(position-_listener.position,not forecast.is_empty())
	_captions = _captions.filter(func(entry): return entry.text != text and (not camera or entry.camera != camera))
	# Newest wins ties. Never replace a warning with routine feedback.
	var slot := 0
	while slot < _captions.size() and priority < _captions[slot].priority:
		slot += 1
	var entry := {"text":text,"priority":priority,"until":tick+66,
		"label":label,"origin":position,"forecast":forecast,"camera":camera}
	_captions.insert(slot,entry)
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
	var civic: bool = state.get("identity",{}).get("rulesetVersion")=="uss-rules-003"
	if civic:
		_captions = _notices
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
			entry.text = entry.label + _direction(entry.origin-_listener.position,not entry.forecast.is_empty())
	for event in events:
		# Accepted batches are ordered. A choice may append to the same tick.
		if event.has("ordinal"):
			if event.tick < _last_tick or (event.tick == _last_tick and event.ordinal <= _last_ordinal):
				continue
			_last_tick = event.tick
			_last_ordinal = event.ordinal
		_critical = Soundscape.critical(event,state.player.get("id"))
		if not muted and _critical:
			# Duck on the same frame as the cue, then release from _process.
			_duck = Mix.HOLD
			Mix.duck(Mix.EFFECTS,1.0)
		var designed := Soundscape.cue_key(event)
		match event.eventType:
			"daemonPhase","moderatePhase":
				_announce(state.tick,"phase","PHASE "+str(event.payload.fact.phase),_listener.position,3)
			"warning":
				if event.payload.has("id") and not active.has(event.payload.id):
					continue
				var origin := _source(before,state,event.primaryId)
				origin = Bearings.target(event.payload,origin)
				if civic and event.payload.has("id"):
					_play(_clip(designed,"warning"),origin,4)
					continue
				var warn_label: String = event.payload.get("pattern", event.payload.get("shape","disk")).to_upper()
				_announce(state.tick,_clip(designed,"warning"),warn_label,origin,4,event.payload.get("id",""))
			"cameraContact":
				_announce(state.tick,_clip(designed,"contact"),"CONTACT" if event.payload.contact else "LOST",_source(before,state,event.primaryId),3,"",event.primaryId)
			"alertEmitted":
				# Confidence crossed 400, 700 or 900 and the camera sent an alert: first, second or third of three.
				var sent := Soundscape.lock_level(int(event.payload.get("threshold",400)))
				_announce(state.tick,_clip(designed,"alert"),"ALERT SENT %d/3" % sent,_source(before,state,event.primaryId),3,"",event.primaryId)
			"defeated":
				var boss: bool = _kind(before,state,event.secondaryId) in ["improperSearchDaemon","algorithmicModerate"]
				# Mass defeats share one voice every six ticks so they never crowd a warning.
				if boss or state.tick >= _last_defeat+6:
					_last_defeat = state.tick
					_play(_clip("defeat","hit"),_source(before,state,event.secondaryId),2 if boss else 0)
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
				if event.payload.result == "death":
					_announce(state.tick,_clip(designed,"finish"),"COURIER DOWN",_listener.position,4)
				if event.payload.result == "lockdown":
					_announce(state.tick,_clip(designed,"finish"),"LOCKDOWN",_listener.position,4)
			"syncSpent":
				_captions = _captions.filter(func(entry): return entry.text != "SYNC READY")
				_announce(state.tick,"status","SYNC USED",_listener.position,2)
			"arrivalCancelled","reinforcement":
				_captions = _captions.filter(func(entry): return entry.label != "ARRIVAL")
			"arrivalWarning":
				_announce(state.tick,_clip(designed,"warning"),"ARRIVAL",_point(event.payload),3)
			"alertDelivered":
				_announce(state.tick,_clip(designed,"alert"),"ALERT",_source(before,state,event.secondaryId),2)
			"detectionChanged":
				_captions = _captions.filter(func(entry): return entry.text not in ["HIDDEN","OBSERVED","TRACKED","HUNTED","LOCKDOWN"])
				_announce(state.tick,_clip(designed,"escalation"),event.payload.to.to_upper(),_listener.position,3)
			"nodeHit":
				_play(_clip(designed,"hit"),_source(before,state,event.primaryId),1)
			"networkBlackout":
				_announce(state.tick,_clip(designed,"finish"),"BLACKOUT",_listener.position,3)
			"transitPriority":
				_announce(state.tick,_clip(designed,"status"),"PRIORITY",_source(before,state,event.secondaryId),2)
			_:
				var kind: String = event.eventType
				if kind == "interrupted":
					_announce(state.tick,"status",STATUS[kind],_source(before,state,event.primaryId),2)
				elif STATUS.has(kind):
					_announce(state.tick,"status",STATUS[kind],_source(before,state,event.secondaryId),1)
				elif NETWORK.has(kind):
					_announce(state.tick,_clip(designed,"alert"),NETWORK[kind],_source(before,state,event.primaryId),2)
				elif REWARD.has(kind):
					if kind == "choicePicked":
						_captions = _captions.filter(func(entry): return entry.text != "CHOOSE")
					_announce(state.tick,"tag",REWARD[kind],_listener.position,2)
	_critical = false
	if civic:
		_notices = _captions
		_order_warnings(state)

# An attack's lifetime is the forecast's, even when a shot outlives its
# source or a practice restore starts after launch. Never replay audio here.
func _order_warnings(state: Dictionary):
	var warnings := Info.active_warnings(state)
	if warnings.is_empty(): return
	var ordered: Array[Dictionary] = []
	for attack in warnings:
		var origin := Bearings.target(attack,_listener.position)
		var label := str(attack.get("shape","disk")).to_upper()
		var text := label+_direction(origin-_listener.position,true)+" · "+Info.warning_role(attack)
		if ordered and ordered[0].text==text:
			ordered[0].text += " "+str(ordered[0].forecast)
			text += " "+str(attack.id)
		ordered.append({"forecast":attack.id,"origin":origin,"text":text,"label":label,"camera":"","priority":4})
		if ordered.size()==2: break
	for note in _notices:
		if ordered.size()==2: break
		ordered.append(note)
	_captions = ordered
