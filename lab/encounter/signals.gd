extends Control
var replay := false
## U06. Read-only captions and Q8 world marks for the network study.
const Choices := preload("res://choices.gd")
const Contact := preload("res://contact.gd")
const Nodes := preload("res://nodes.gd")
var bindings := preload("res://bindings.gd").new()
var operation := ""
var district_names := []:
	set(names):
		district_names = names
		_summary_names.clear()
		for i in names.size():
			_summary_names.append(Info.district_label(names,i,"",170))
var _summary_names := []
var exit_cursor := 0
var enlarged := false
var contrast := false
var controller := false
var packet := ""
var last_delivery := ""
var delivery_end := 0
var cut_end := 0
var next_job_ack := 0
var job_notice := ""
var bolt := {}
var compact := false
var packet_expiry := 0
var disruption := ""
var disruption_expiry := 0
var state := {}
var selected := {}
var book := preload("res://report_book.gd").new()
var first_dodge := false

func report_page(index: int) -> Array:
	return book.page(index)

func listen(tick: int, events: Array, snapshot := {}):
	book.observe(tick,events)
	if tick!=_notice_tick:
		_notice_tick=tick
		_notice_seen.clear()
	if _slot_until>=0 and tick>_slot_until:
		_sync_notice="Sync expired"
		_sync_until=_slot_until+72
		book.note(tick,_sync_source+" → Sync expired")
		_queue_result(_sync_notice,tick)
		_slot_until=-1
		_sync_source=""
		_sync_shot=""
	for event in events:
		if event.eventType=="dodgeStarted": first_dodge = true
		if event.eventType not in ["syncGranted","syncSpent","miss","damage","exitReset"]:continue
		if event.eventType in ["miss","damage"] and not _sync_shot:continue
		var key:=[event.eventType,event.get("ordinal",0),event.get("payload",{}).get("id","")]
		if _notice_seen.has(key):continue
		_notice_seen[key]=true
		_payoff(event)
		if event.eventType=="syncGranted":
			_slot_until=snapshot.pulse.syncUntil if snapshot.get("pulse",{}).get("sync",false) else -1
	# A spent guard can stop a whole shot. A second recipient may
	# still have been hit in this batch. Prefer that accepted damage.
	if _sync_shot:
		for event in events:
			if event.eventType=="guardSpent" and str(event.payload.get("id",""))==_sync_shot:
				book.note(tick,"Shot %s blocked by %s" % [_sync_shot,event.secondaryId])
				_queue_result("Sync blocked by "+event.secondaryId,tick)
				_sync_shot=""
				_sync_until=mini(_sync_until,tick+1)
				break
	if snapshot and _pending_ack and not snapshot.pulse.sync and Info.active_warnings(snapshot).size()<2:
		_ack=_pending_ack
		_pending_ack=""
		_ack_until=tick+72

# Single non-urgent slot. Full event chronology remains in pause.
var _notice_tick:=-1
var _notice_seen:={}
var _slot_until:=-1
var _pending_ack:=""
var _ack:=""
var _ack_until:=-1

func _queue_result(message:String, tick:int):
	_pending_ack=message
	_ack_until=tick


var _remote_job := ""
var _last_remote := -1
var _remote_read := 0
var preview_tick := -1
var preview_job := ""
var _sync_source := ""
var _sync_notice := ""
var _sync_until := -1
var _sync_shot := ""
var _reset_until := -1
const EARN := {"focus":"3 hits, 1 foe","distinctHits":"3 foes, 1 shot","relayDisable":"Relay",
	"contactBreak":"Sight break","evasion":"Shot evaded","signalJammer":"12 Exposure saved",
	"ghostStep":"Ghost dodge","ricochetPulse":"Node hit"}

# Keep the reason through the next automatic shot, even if it fires one tick later.
# Only the matching projectile can turn its spend into a miss.
func kit_record(snapshot: Dictionary) -> String:
	var use: String = {
		"civicPulse":"Keep the same target for three hits.",
		"chorus":"Line up alerted foes for an echo.",
		"afterimage":"Break sight to prime your next shot.",
		"arcLoom":"Leave the Relay to spend Sync in range."
	}.get(snapshot.get("identity",{}).get("loadout",""),"")
	var delay:int=snapshot.pulse.get("grantReady",0)-snapshot.tick
	if snapshot.pulse.sync:use="Charged · Next eligible shot"
	elif delay>0 and snapshot.tick>0:use="Recharge %.1f s" % (ceilf(delay/6.0)/10.0)
	return "Sync  %d earned · %d spent     /     %s" % [book.earned,book.spent,use]

func _payoff(event: Dictionary):
	match event.eventType:
		"syncGranted":
			_sync_source = EARN.get(event.payload.kind,"Skill")
			_sync_notice = _sync_source+" → Sync"
			_ack_until=-1
			_pending_ack=""
			book.note(event.tick,_sync_notice)
			_sync_until = event.tick + 108
			_sync_shot = ""
		"syncSpent":
			_sync_shot = str(event.payload.id)
			_sync_notice = (_sync_source+" → " if _sync_source else "")+"Sync spent"
			_sync_until = event.tick + 80
			_slot_until=-1
			book.note(event.tick,_sync_notice+" · shot "+_sync_shot)
		"damage":
			if _sync_shot and event.payload.get("sync",false) and str(event.payload.get("id",""))==_sync_shot:
				_sync_until=mini(_sync_until,event.tick+1)
				var outcome:="Sync hit · %d" % event.payload.amount
				book.note(event.tick,"Shot %s → %s · %s HP" % [_sync_shot,event.secondaryId,event.payload.amount])
				_queue_result((_sync_source+" → " if _sync_source else "")+outcome,event.tick)
				_sync_shot=""
		"miss":
			if _sync_shot and str(event.payload.get("id",""))==_sync_shot:
				_sync_notice = (_sync_source+" → " if _sync_source else "")+"Sync missed"
				_sync_until = event.tick + 72
				book.note(event.tick,_sync_notice+" · shot "+_sync_shot)
				_queue_result(_sync_notice,event.tick)
				_sync_shot=""
		"exitReset":
			_reset_until = event.tick + 96

# A grant can wait longer than the initial notice. Keep the reason visible
# through that wait. Spending exactly at syncUntil is still a valid spend.
func _sync_caption() -> String:
	if state.pulse.sync:
		var left: int = state.pulse.syncUntil-state.tick
		var seconds := "%.1f s" % (ceilf(10.0*left/Info.Notes.Motion.HZ)/10.0) if left>0 else "<0.1 s"
		return (_sync_source+" → " if _sync_source else "")+"Sync "+seconds
	if state.tick<_sync_until:return _sync_notice
	var wait: int=state.pulse.get("grantReady",0)-state.tick
	return "Sync recharge %.1f s" % (ceilf(wait/6.0)/10.0) if wait>0 and state.tick>0 and state.has("strips") else ""

func present(snapshot: Dictionary, events: Array, pad: bool, paused: bool):
	if paused or snapshot.tick <= 0 or snapshot.tick < state.get("tick",0) or snapshot.get("contracts",{}).get("side","")!=preview_job:
		preview_tick = -1
		preview_job = ""
	if snapshot.tick == 0 or snapshot.tick < state.get("tick",0):
		book.clear()
		_remote_job = ""
		_remote_read = 0
		_last_remote = -1
		first_dodge = false
		packet_expiry = 0
		delivery_end = 0
		cut_end = 0
		next_job_ack = 0
		job_notice = ""
		bolt.clear()
		disruption_expiry = 0
		_sync_source = ""
		_sync_shot = ""
		_sync_until = -1
		_reset_until = -1
		_pending_ack=""
		_ack=""
		_ack_until=-1
		_slot_until=-1
		_notice_tick=-1
		_notice_seen.clear()
	controller = pad
	listen(snapshot.tick,events,snapshot)
	for event in events:
		if event.eventType == "alertEmitted" and event.tick >= delivery_end:
			packet = "Sent by " + event.primaryId
			packet_expiry = event.tick + 60
		if event.eventType == "nodeHit":
			bolt = {"tick":event.tick,"id":event.primaryId,"from":_point(snapshot.player)}
		if event.eventType in ["alertDelivered","alertDropped"]:
			var verb := "Delivered" if event.eventType == "alertDelivered" else "Dropped"
			packet = "%s  %s → %s" % [verb,event.primaryId,event.secondaryId]
			packet_expiry = event.tick + 90
			if event.eventType == "alertDelivered":
				last_delivery = event.secondaryId
				delivery_end = packet_expiry
			else:
				cut_end = packet_expiry
			if event.tick < mini(cut_end,delivery_end):
				packet = "Delivered %s • cut" % last_delivery
				packet_expiry = mini(cut_end,delivery_end)
		match event.eventType:
			"tamperSpike":
				disruption = "%s   Tamper  +%d Exposure" % [event.primaryId,event.payload.amount]
			"nodeHit":
				disruption = "%s   Hit   /   %d left" % [event.primaryId,event.payload.integrity]
			"nodeSuppressed","nodeDestroyed","nodeRestored":
				disruption = event.primaryId + "   " + event.eventType.trim_prefix("node")
			"transitPriority":
				disruption = "%s   Priority" % event.secondaryId
			_:
				continue
		disruption_expiry = event.tick + 90
	if snapshot.has("contracts") and snapshot.contracts.history != state.get("contracts",{}).get("history",{}):
		next_job_ack = snapshot.tick + 108
		job_notice = ""
		for kind in Contracts.SIDES:
			if snapshot.contracts.history.has(kind):
				job_notice = kind.capitalize()+" "+str(snapshot.contracts.history[kind])
	state = snapshot
	if compact and state.has("strips") and state.has("contracts") and not paused:
		var job:Dictionary=state.contracts
		if job.get("sideState")=="available" and job.side and Info.out_of_reach(state):
			if job.side!=_remote_job:
				_remote_job=job.side
				_remote_read=0
			if _last_remote!=state.tick and not deferred(state) and not _urgent(state) and not state.pulse.forecasts:
				_remote_read+=1
				_last_remote=state.tick
		else:
			_remote_job=""
	selected = {}
	for node in state.nodes.nodes:
		if node.id == state.nodes.targetId:
			selected = node
	visible = not paused and state.terminal == ""
	queue_redraw()

func _name_of(node: Dictionary) -> String:
	return ("CAM " if node.kind == "camera" else "RELAY ") + node.id

func _timer(node: Dictionary) -> String:
	return "%.1f s" % (ceilf((node.until-state.tick)/6.0)/10.0)

const Contracts := preload("res://contracts.gd")
const Info := preload("res://overlay.gd")
# Route previews describe possible dispatches. Only arrivalWarning announces a spawn.
const EXIT_THREAT := {"phoenixSteps":"Witch line","serviceGate":"Fog ring","transitExit":"Drone line"}

func _core(c: Dictionary) -> String:
	var held := floorf(c.hold/6.0)/10.0
	match c.core:
		"cache":
			return "Cache   •   Hold zone   %.1f / %.1f s" % [held,Contracts.CACHE_TICKS/60.0]
		"pulse":
			if not c.waves:
				return "Pulse   •   Enter zone to start %d waves" % Contracts.WAVE_COUNT
			if state.player.surface != c.target.surface:
				return "Pulse   •   Return to "+Info.district_label(district_names,2,"Civic Plaza")
			if not c.waveActive:
				return "Pulse   •   Next wave in %.1f s" % (ceilf((c.nextWaveTick-state.tick)/6.0)/10.0)
			var guard := Info.wave_guard(state)
			var instruction: String = "Defeat "+Info.TYPES[guard.kind] if guard else "Watch for arrival"
			return "Pulse   •   Wave %d/%d   •   %s" % [c.waves,Contracts.WAVE_COUNT,instruction]
		"disrupt":
			return "Relay %s   •   Destroy or suppress   %.1f / %.1f s" % [c.target.target,held,Contracts.RELAY_TICKS/60.0]
	return "Core complete"

static func deferred(snapshot: Dictionary) -> bool:
	for key in ["daemon","moderate"]:
		var boss: Dictionary = snapshot.get(key,{})
		if boss.get("status")=="active" or (boss.get("status")=="waiting" and boss.target.surface==snapshot.player.surface):
			return true
	return true if snapshot.get("extraction",{}).get("active",false) else false

func previewing(snapshot: Dictionary) -> bool:
	return preview_tick>=0 and snapshot.contracts.side==preview_job and snapshot.tick>=preview_tick and snapshot.tick<preview_tick+240

# A hidden offer must be seen before it can cost a job. Never queue a decision
# on the first key, its key repeat, or a second button during the same tick.
func training_pitch(snapshot: Dictionary) -> bool:
	return operation=="tutorial" and snapshot.identity.rulesetVersion=="uss-rules-003" and not first_dodge and snapshot.contracts.core=="cache"

func _urgent(snapshot: Dictionary) -> bool:
	if snapshot.get("identity",{}).get("rulesetVersion")!="uss-rules-003": return false
	if snapshot.get("extraction",{}).get("routes",[]): return false
	if (snapshot.player.surface=="22" or operation in ["tutorial","quick"]) and Info.nearby_reader(snapshot):
		for strip in Info.visible_strips(snapshot):
			if Info.car_path(snapshot,strip):return true
	return snapshot.pulse.forecasts.any(func(f):return not f.get("spent",false)) or not str(snapshot.nodes.targetId).is_empty()

func confirm_offer(snapshot: Dictionary, accept := true) -> bool:
	var hidden:bool=compact and snapshot.has("strips") and Info.out_of_reach(snapshot) and (_remote_read>120 or not snapshot.pulse.forecasts.is_empty())
	if not deferred(snapshot) and not training_pitch(snapshot) and not _urgent(snapshot) and not hidden and not (accept and Info.out_of_reach(snapshot)):
		return true
	if previewing(snapshot):
		return state.get("tick",-1)>preview_tick
	preview_job = snapshot.contracts.side
	preview_tick = snapshot.tick
	return false

func _side(c: Dictionary) -> String:
	var results := PackedStringArray()
	for kind in Contracts.SIDES:
		if c.history.has(kind):
			results.append(kind.capitalize()+" "+c.history[kind])
	if not c.side:
		if compact:
			return ""
		return "   •   ".join(results)
	var title: String = c.side.capitalize()
	if c.sideState == "available":
		# Only an accepted job is on the clock. Leave the next decision
		# until after a boss, or until the Courier leaves the exit ring.
		if (deferred(state) or training_pitch(state) or _urgent(state)) and not previewing(state):
			return ""
		var previous: String = results[-1] if results and not compact else "Optional"
		var keys := "%s   Accept    %s   Decline" % [_button("accept"), _button("decline")]
		var meters := ceili(_point(state.player).distance_to(_point(c.sideTarget)))
		if Info.out_of_reach(state):
			if compact and state.has("strips") and not previewing(state):
				if state.pulse.forecasts or _remote_read>120:return ""
			var warning := "Too far now" if not previewing(state) else "Too far · Confirm"
			return "%s · %s %d m · %d s on accept   %s" % [warning,title,meters,Contracts.SIDE_TICKS/60,keys]
		var offer := "%s  %d m · %d s on accept   %s" % [title,meters,Contracts.SIDE_TICKS/60,keys]
		# Long remaps take the space normally used by the previous outcome.
		return offer if keys.length()>28 or (state.has("strips") and previous=="Optional") else previous+" · "+offer
	if c.sideState == "active":
		var action: String = {"token":"Collect data","rescue":"Meet group",
			"refuge":"Escort to refuge","restore":"Reach link"}[c.sideTarget.kind]
		return "%s   •   %s   •   %.1f s left" % [title,action,ceilf(c.remaining/6.0)/10.0]
	return title+" "+c.sideState

func _button(action: String) -> String:
	return bindings.label(action,controller).to_upper()

func _movement() -> String:
	var keys := PackedStringArray()
	var compact := true
	for action in ["up","left","down","right"]:
		var key := _button(action)
		if controller:
			key = {"D-UP":"↑", "D-LEFT":"←", "D-DOWN":"↓", "D-RIGHT":"→"}.get(key,key)
		compact = compact and key.length()==1
		keys.append(key)
	var layout := "".join(keys) if compact else " ".join(keys)
	if controller:
		return "STICK" if layout=="↑←↓→" else "STICK / "+layout
	return layout

func captions() -> Dictionary:
	var net: Dictionary = state.nodes
	var summary := "NETWORK BLACKOUT" if net.blackout else "CAMERAS    %d/%d LIVE    •    %d DESTROYED" % [
		net.activeCameras,net.totalCameras,net.destroyedCameras]
	var target := "Move within 2 m of a marked node"
	if not selected and net.nodes.all(func(node): return node.status == "destroyed"):
		target = "All nodes destroyed   •   Free exploration"
	if selected:
		target = "%s    /    %d/%d" % [_name_of(selected),selected.integrity,selected.maxIntegrity]
		if selected.status == "suppressed":
			target += "    /    Suppressed " + _timer(selected)
		elif net.holdTicks:
			target += "    /    Suppressing %d%%" % floori(100.0*net.holdTicks/Nodes.HOLD_TICKS)
	var interact := _button("interact")
	var cycle := _button("target") + ("" if controller else " / LMB")
	var action := "Hold %s  1 s   Suppress      %s + %s   Fire at node" % [interact,interact,cycle]
	var hints := "%s   Move      %s   Cycle      %s   Pause      %s   Retry" % [
		_movement(),cycle,"START" if controller else "ESC","Y" if controller else "R"]
	if state.has("director"):
		var incoming: Dictionary = state.director.pending
		var count: int = state.pulse.enemies.size()
		var enemies := "%d hostile%s" % [count, "" if count == 1 else "s"]
		var cameras := "%d live camera%s" % [net.activeCameras, "" if net.activeCameras == 1 else "s"]
		summary = "%s    •    %s    •    %s" % [
			state.identity.difficulty.to_upper(),enemies.to_upper(),cameras.to_upper()]
		if district_names:
			var i := int(state.player.surface)-21
			var here: String = _summary_names[i] if i >= 0 and i < _summary_names.size() else "Ramp"
			summary = "%s • %s • %s • %s" % [
				here,state.identity.difficulty.capitalize(),enemies,cameras]
		if not selected:
			target = "Auto-fire   /   Leave the marked zones" if state.pulse.forecasts else "Auto-fire   /   Cycle to lock a target"
			if state.pulse.enemies.is_empty():
				target = "Area clear" if state.has("contracts") else "Area clear   /   Disrupt the network"
			if incoming:
				var arrival := ceilf((incoming.dueTick-state.tick)/6.0)/10.0
				target = "%s inbound    /    %.1f s" % [
					Info.TYPES[incoming.kind],arrival]
				if teaches_strip() and incoming.kind == "cableCarCorrelator" and incoming.surface == state.player.surface:
					var reader := Info.nearby_reader(state)
					if reader:
						target = "Cable Car %.1f s · Aim across strip to shut CAM %s" % [arrival,reader]
			elif teaches_strip():
				for f in state.pulse.forecasts:
					if f.get("kind") == "cableCarCorrelator" and not f.get("spent",false) and f.get("surface") == state.player.surface:
						var reader := Info.nearby_reader(state)
						if reader:
							target = "Sidestep · A charge across the strip can shut CAM %s" % reader
						break
		if not selected and teaches_strip() and (not incoming or incoming.kind=="cableCarCorrelator") and Info.nearby_reader(state):
			for strip in Info.visible_strips(state):
				var cue:=Info.car_path(state,strip)
				if not cue:continue
				if incoming and not cue.locked:
					var until:=ceilf((incoming.dueTick-state.tick)/6.0)/10.0
					target="Car %.1f s · %s strip %s to shut CAM %s" % [until,"Likely over" if cue.aligned else "Aim "+cue.correction+" across" if cue.correction!="across" else "Aim across",strip.id,strip.reader]
				elif cue.locked:
					target=("On line · Sidestep · strip %s can shut CAM %s" if cue.aligned else "Wide of strip %s · Sidestep · CAM %s live") % [strip.id,strip.reader]
				else:
					target="Car · %s strip %s to shut CAM %s" % ["Likely over" if cue.aligned else "Wide · Aim "+cue.correction+" across" if cue.correction!="across" else "Wide · Aim across",strip.id,strip.reader]
				break
	var pending: Array = state.contact.alerts.pending
	var traffic := "Alerts in transit    %d" % pending.size()
	if state.tick < packet_expiry:
		traffic = packet
	elif state.tick < delivery_end:
		traffic = "Delivered to " + last_delivery
	elif state.tick < cut_end:
		traffic = "Report cut"
	if state.get("identity",{}).get("rulesetVersion")=="uss-rules-003":
		# Raw last-hop strings belong only to the legacy HUD. An expired
		# first receipt must not make an old forward look live again.
		traffic = "Alerts in transit    %d" % pending.size()
		if state.tick<book.deadline:
			traffic = book.headline+(" • cut" if state.tick<cut_end else "")
		elif state.tick<cut_end:traffic = "Report cut"
		elif state.tick<book.sent_until:traffic = book.sent_line
	var minimum: int = state.contact.get("recoveryFloor",0)
	var feedback := "Exposure Floor %d" % minimum if minimum else "Suppression avoids spikes"
	# Spend the low-priority hint slot on a short job result, including on the exit approach.
	# The cost of breaking a camera and timed disruptions still take precedence.
	if compact and state.tick<next_job_ack and job_notice:
		feedback = job_notice
	if selected and selected.kind=="camera" and selected.status!="destroyed":
		feedback = "Destroy +%d Exposure • Floor %d" % [Contact.SPIKE,Contact.floor_after_loss(minimum)]
	if state.tick < disruption_expiry and not (selected and selected.kind == "camera" and selected.integrity == 1):
		feedback = disruption
	if replay:
		hints="REPLAY     Start   Pause      B   Title" if controller else "REPLAY     Space   Pause      Home   Title"
	var text := {"replay":replay,"hints":hints,"summary":summary,"target":target,"packet":traffic,"action":action,"feedback":feedback}
	if state.has("checkpoint"):
		if state.has("contracts"):
			text.checkpoint = _core(state.contracts)
			text.side = _side(state.contracts)
		else:
			var c: Dictionary = state.checkpoint
			text.checkpoint = "CHECKPOINT %02d    %d/%d    •    Defeat +1    •    First disable +2 per node" % [
				c.clears+1,c.progress,c.goal]
		var build: Dictionary = state.build
		text.path = Choices.title(build.branch) if build.branch else (operation.to_upper() if operation else ("CONTRACTS" if state.has("contracts") else "WORKSHOP"))
		if operation == "tutorial" and not build.branch:
			text.path = "FIELD TRAINING"
		if build.specialization:
			text.path += "   /   " + Choices.title(build.specialization)
		var names: Array = build.perks.map(Choices.title)
		text.perks = "   •   ".join(names)
		text.perkRows = []
		for start in range(0,names.size(),2):
			text.perkRows.append(" • ".join(names.slice(start,start+2)))
		var effects := PackedStringArray()
		if state.contact.has("jammer") and (not state.has("strips") or state.contact.jammer.attenuated>0):
			effects.append("%d Exposure blocked" % state.contact.jammer.attenuated)
		var ghost: Dictionary = state.contact.get("ghost",{})
		if state.tick < ghost.get("concealedUntil",0):
			effects.append("Concealed")
		if state.tick < ghost.get("decoy",{}).get("expiresTick",0):
			effects.append("Decoy")
		if state.tick < state.pulse.get("guardedUntil",0):
			effects.append("Guard")
		if state.has("strips") and state.player.get("invulnerableTicks",0)>0:
			if effects and "blocked" in effects[0]:effects.remove_at(0)
			effects.insert(0,"Protected")
		text.effect = "  •  ".join(effects)
		if effects.is_empty():
			text.effect = ("R3" if controller else "P")+("   Setup" if operation else "   Practice setup")
		var duration: int = net.get("suppressionTicks",Nodes.BASE_TICKS)
		text.action = action.replace("Suppress","Suppress %d s" % (duration/60))
	if state.get("moderate",{}):
		_moderate(text,state.moderate)
	elif state.get("daemon",{}):
		_daemon(text,state.daemon)
	if state.get("extraction",{}).get("routes",[]):
		var e: Dictionary = state.extraction
		var route: Dictionary = e.routes[exit_cursor]
		var name := Info.exit_label(district_names,route.kind)
		text.exit_name = name
		if e.active:
			text.checkpoint = "%s   •   Hold %.1f s longer" % [name,ceilf((route.required-e.hold)/6.0)/10.0]
			text.side = "Stay inside the ring   •   Leaving resets the clock"
		else:
			text.checkpoint = "%s · Hold %d s · %s pressure" % [name,route.required/60,["","Light","Medium","Heavy"][route.pressure]]
			if EXIT_THREAT.has(route.kind):
				text.checkpoint += " · "+EXIT_THREAT[route.kind]
			text.side = "Enter the ring to begin"
			if e.routes.size()>1:
				text.side += "   •   %s   Switch guide %d/%d" % [_button("exit"),exit_cursor+1,e.routes.size()]
		var jobs: Dictionary = state.contracts
		var job_text: String = _side(jobs) if jobs.side and jobs.sideState in ["available","active"] else ""
		if job_text:
			if jobs.sideState=="active" and not e.active:
				if Info.out_of_reach(state):
					text.checkpoint = name+" · Exit open   /   Job too far"
				else:
					var location := _point(route)-_point(state.player)
					var bearing := Info.Bearings.direction(location,Basis.looking_at(Vector3(-1,0,-2),Vector3.UP),true)
					text.checkpoint = "Job marker   /   "+name+" "+Info.Bearings.DIRECTIONS[bearing]+" %d m" % ceili(location.length())
			else:
				text.policy = text.side
			text.side = job_text
	if state.has("strips") and state.get("daemon",{}).get("status")=="active":
		text.checkpoint = text.checkpoint.replace("Relay open","Bell switch open")
		text.action = text.action.replace("the marked Relay","the Bell switch").replace("Disrupt   ","Silence Bell   ")
		if "clear center" in text.action or "past the rim" in text.action or "Outside the pulse" in text.action: text.action += " · Bell ring only"
	if (compact or operation=="tutorial") and state.has("contracts") and state.identity.rulesetVersion=="uss-rules-003":
		text.street = true
		text.guided = operation=="tutorial"
		text.payoff = _sync_caption()
		text.ack = _ack if state.tick<_ack_until and not state.pulse.sync and Info.active_warnings(state).size()<2 else ""
		if state.pulse.sync and _sync_source=="Relay" and state.identity.loadout=="arcLoom":
			text.payoff=text.payoff.replace("Relay → Sync","Relay Sync · Get close")
		text.nodeFocus = not selected.is_empty()
		if state.contracts.core=="disrupt" and selected and selected.kind=="relay" and selected.id!=state.contracts.target.target:
			text.checkpoint="Job · "+text.checkpoint
			text.target="Here · "+text.target
		text.livePacket = state.tick<maxi(book.deadline,maxi(book.sent_until,cut_end)) or not pending.is_empty()
		text.liveFeedback = not selected.is_empty() or state.tick<disruption_expiry or (state.tick<next_job_ack and not state.pulse.forecasts)
		text.threat = state.pulse.forecasts.any(func(f):return not f.get("spent",false))
		text.bossLive = state.get("daemon",{}).get("status","")=="active" or state.get("moderate",{}).get("status","")=="active"
		text.track = text.nodeFocus or text.bossLive or "strip" in text.target or not state.director.pending.is_empty()
		if "strip" in text.target:
			for strip in state.strips:
				if strip.surface==state.player.surface and "CAM "+strip.reader in text.target:
					text.target = text.target.replace("the strip","strip "+strip.id).replace("across strip to","across strip "+strip.id+" to")
					break
		if "inbound" in text.target and text.threat:
			text.target = "Arrival  /  "+text.target.replace(" inbound","")
		if state.tick<_reset_until and not state.get("extraction",{}).get("active",""):
			text.checkpoint = "Hold reset   •   Return inside the ring"
	return text

func teaches_strip() -> bool:
	# Standard and Daily teach in Transit. Plaza is the transfer test.
	# Quick and Field training can reach the Plaza by the short route.
	return Info.coached(state,operation)

const POLICIES := {
	"safety":"Safety · 3 m zones",
	"liberties":"Liberties · half contact Exposure, faster pursuit"
}

func _moderate(text: Dictionary, boss: Dictionary):
	match boss.status:
		"waiting":
			text.checkpoint = "Approach the Algorithmic Moderate within %d m" % Info.ENTRY_METRES
		"active":
			var exposed: bool = state.tick >= boss.vulnerableFrom and state.tick < boss.vulnerableUntil
			text.target = "Moderate   •   Phase %d/3   •   %d/%d HP" % [boss.phase,boss.hp,boss.maxHp]
			if state.tick < boss.transitionUntil:
				text.checkpoint = "Phase %d in %.1f s   •   Damage blocked" % [
					boss.phase+1,ceilf((boss.transitionUntil-state.tick)/6.0)/10.0]
			elif exposed:
				text.checkpoint = "Vulnerable   •   +50%% damage for %.1f s" % (ceilf((boss.vulnerableUntil-state.tick)/6.0)/10.0)
			else:
				text.checkpoint = "Leave the marked circles" if boss.phase > 1 and boss.policy != "liberties" else "Sidestep the marked lines"
			var f: Dictionary = boss.forecast
			if f:
				var move: String = f.shape.capitalize()
				if f.shape == "line":
					move = "Charge" if f.charge else "Volley"
				var warning := "%s   −%d HP   %.2f s" % [move,f.damage,(f.dueTick-state.tick)/60.0]
				text.checkpoint = warning+"   •   "+text.checkpoint if exposed else warning
			if boss.policy:
				text.policy = POLICIES[boss.policy]
			if boss.nextPolicy and state.tick < boss.changeTick:
				var lead := ceilf((boss.changeTick-state.tick)/6.0)/10.0
				var prefix: String = text.policy+"  →  " if boss.policy else ""
				text.policy = "%s%s in %.1f s" % [prefix,POLICIES[boss.nextPolicy],lead]
		"defeated":
			text.checkpoint = "Moderate defeated   •   "+Info.district_label(district_names,6,"Phoenix Steps")+" unlocked"

const DISRUPT_TICKS := Info.DISRUPT_TICKS

func _ring_action(f: Dictionary) -> String:
	var p: Dictionary = state.player
	if p.surface != f.surface:
		return "Pulse on another level"
	var dx: int = p.x-f.x
	var dz: int = p.z-f.z
	var squared := dx*dx+dz*dz
	if squared < f.innerRadius*f.innerRadius:
		return "Inside the clear center"
	if squared > f.radius*f.radius:
		return "Outside the pulse ring"
	if state.has("strips") and f.has("dueTick"):
		var left:int=maxi(0,f.dueTick-state.tick)
		# Dodge protection counts down before the impact. A consumable
		# guard could be used by another attacker, so don't promise it.
		if p.get("invulnerableTicks",0)>left or state.pulse.get("protectedUntil",0)>f.dueTick:
			return "Protected through this Bell"
		# Each tick has one normalized velocity, plus less than one
		# carry unit on either axis. Count only available burst ticks.
		var walk:=ceili(float(Info.Study.Movement.SPEED)/Info.Study.Movement.HZ+sqrt(2.0)+1.0/Info.Study.Movement.HZ)
		var burst:=ceili(float(Info.Study.Movement.BURST_SPEED)/Info.Study.Movement.HZ+sqrt(2.0)+1.0/Info.Study.Movement.HZ)
		var sprint:=clampi(p.get("dodgeTicks",0)-1,0,left)
		var available:=clampi(left-maxi(0,p.get("cooldownTicks",0)-1),0,Info.Study.Movement.DODGE)
		var running:=mini(left,sprint+available)
		var reach:=walk*(left-running)+burst*running
		var distance:=sqrt(float(squared))
		if minf(distance-f.innerRadius,f.radius-distance)>=reach:
			return "Impact in %.2f s · Bell ring" % (left/60.0)
	var span: int = f.radius+f.innerRadius
	return "Move to the clear center" if 4*squared <= span*span else "Move outward past the rim"


func _daemon(text: Dictionary, boss: Dictionary):
	match boss.status:
		"waiting":
			text.checkpoint = "Approach the Improper Search Daemon within %d m" % Info.ENTRY_METRES
		"defeated":
			if state.tick < state.pulse.get("protectedUntil",0):
				text.checkpoint = "%s unlocked   •   Protected %.1f s" % [
					Info.district_label(district_names,5,"Court"),ceilf((state.pulse.protectedUntil-state.tick)/6.0)/10.0]
				return
			text.checkpoint = "Daemon defeated   •   "+Info.district_label(district_names,5,"Authority Court")+" unlocked"
		"active":
			text.target = "Daemon   •   Phase %d/3   •   %d/%d HP" % [boss.phase,boss.hp,boss.maxHp]
			var timely := Info.relay_in_time(boss,state.tick)
			if state.tick < boss.transitionUntil:
				text.checkpoint = "Phase %d in %.1f s   •   Damage blocked" % [
					boss.phase+1,ceilf((boss.transitionUntil-state.tick)/6.0)/10.0]
			elif state.tick < boss.vulnerableUntil:
				text.checkpoint = "Vulnerable   •   %.1f s left" % (ceilf((boss.vulnerableUntil-state.tick)/6.0)/10.0)
			elif timely:
				text.checkpoint = "Relay open   •   Disrupt to expose the Daemon"
			else:
				text.checkpoint = "Auto-fire   •   Avoid the pulse rings"
			var ring: Dictionary = boss.get("forecast",{})
			if ring and not timely:
				var remaining: int = ring.dueTick-state.tick
				text.action = _ring_action(ring)
				text.relay = true
				text.checkpoint = ("Too late to disrupt" if boss.relayOpen else "Pulse ring")+"   •   %.2f s" % (remaining/60.0)
			elif timely:
				var offset := _point(state.player) - _point(boss.relay)
				if state.player.surface == boss.relay.surface and Vector2(offset.x,offset.z).length() <= Contracts.RADIUS/256.0:
					text.action = "Hold %s   •   Disrupt   %.2f s left   •   %d%%" % [
						_button("interact"),(DISRUPT_TICKS-boss.hold)/60.0,floori(100.0*boss.hold/DISRUPT_TICKS)]
					text.relay = true
				elif not selected:
					text.action = "Move within %d m of the marked Relay" % (Contracts.RADIUS/256)
					text.relay = true
				if ring:
					var slack: int = ring.dueTick-state.tick-DISRUPT_TICKS+boss.hold
					if boss.hold:
						text.checkpoint = "Keep holding   •   Damage resets progress"
					else:
						text.checkpoint = "Relay open   •   Start now" if slack==0 else "Relay open   •   Start within %.2f s" % (slack/60.0)

func _point(node: Dictionary) -> Vector3:
	return Vector3(node.x,node.y,node.z)/256.0

func marker(cam: Camera3D, node: Dictionary, layout: Variant = null) -> Dictionary:
	var caption := _name_of(node)
	match node.status:
		"destroyed": caption += "   DOWN"
		"suppressed": caption += "   " + _timer(node)
	var anchor := cam.unproject_position(_point(node))
	var mark := {"anchor":anchor,"caption":caption}
	if state.has("nodes") and _in_view(anchor) and (not compact or node.id==state.nodes.targetId or node.status!="active"):
		if layout==null: layout = Info.device_panels(cam,state,enlarged,compact)
		mark.bounds = layout.get(node.id,Rect2())
	return mark

const INK := Color("07131d")
const PANEL := Color("07131df2")
const MINT := Color("72ffdc")
const BLUE := Color("89dfff")
const WHITE := Color("f0f6f5")
const GOLD := Color("ffca51")
const MUTED := Color("a0bcca")
var bold := FontVariation.new()

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7

func _label(center: Vector2, value: String, px: int, tint: Color):
	var width := bold.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if contrast:
		draw_string_outline(bold,center-Vector2(width/2,0),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color.BLACK)
	draw_string(bold,center-Vector2(width/2,0),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _in_view(at: Vector2) -> bool:
	return (Info.LARGE_FIELD if enlarged else Info.STANDARD_FIELD).has_point(at)

func _mark(cam: Camera3D, node: Dictionary, layout: Dictionary):
	var mark := marker(cam,node,layout)
	var at: Vector2 = mark.anchor
	if not _in_view(at):
		return
	var tint := MINT if node.kind == "relay" else BLUE
	if node.status == "destroyed":
		tint = MUTED
	elif node.status == "suppressed":
		tint = GOLD
	var locked: bool = state.nodes.targetId == node.id
	if bolt and node.id == bolt.id and state.tick - bolt.tick < 7:
		var start := cam.unproject_position(bolt.from+Vector3.UP*1.05)
		var finish := cam.unproject_position(_point(node)+Vector3.UP*0.75)
		draw_line(start,finish,Color("e3994266"),10,true)
		draw_line(start,finish,Color("fffae0"),3,true)
	if compact and not locked and node.status == "active":
		var badge := at+Vector2(0,22)
		draw_circle(at,10,INK)
		draw_circle(at,7,tint,false,2,true)
		for i in node.maxIntegrity:
			draw_rect(Rect2(badge+Vector2(i*12-node.maxIntegrity*6,-5),Vector2(11,7)),INK)
			if i < node.integrity:
				draw_rect(Rect2(badge+Vector2(i*12-node.maxIntegrity*6+1,-4),Vector2(9,5)),tint)
		return
	if not mark.bounds.has_area():
		draw_arc(at,14,0.25,PI-0.25,12,tint,4,true)
		draw_arc(at,14,PI+0.25,TAU-0.25,12,tint,4,true)
		draw_line(at-Vector2(12,12),at+Vector2(12,12),tint,3,true)
		return
	var center: Vector2 = mark.bounds.get_center()
	var end := at.clamp(mark.bounds.position,mark.bounds.end)
	# Do not draw a long line across the player or attack. A dead lens
	# retains its matching ID and a broken square on its ground anchor.
	var tail := end
	if node.status=="destroyed" and at.distance_to(end)>260:
		tail = at.move_toward(end,48)
		_label(at+Vector2(0,-25),str(node.id),32 if enlarged else 17,MUTED)
	draw_line(at,tail,INK,5,true)
	draw_line(at,tail,tint,2,true)
	if node.kind == "relay" or node.status != "active":
		draw_circle(at,18,INK)
		draw_rect(Rect2(at-Vector2(8,8),Vector2(16,16)),tint,false,4)
	if enlarged:
		draw_rect(mark.bounds,PANEL)
		_label(center+Vector2(0,8),mark.caption,38,tint)
	else:
		draw_rect(Rect2(center-Vector2(103,24),Vector2(206,49)),PANEL)
		_label(center+Vector2(0,3),mark.caption,19,tint)
	var step: float = 174.0/node.maxIntegrity
	for i in node.maxIntegrity:
		draw_rect(Rect2(center.x-85+i*step,center.y+(20 if enlarged else 11),step-4,6),tint if i<node.integrity else Color("395163"))
	if locked:
		var extent := Vector2(190,35) if enlarged else Vector2(103,24)
		draw_rect(Rect2(center-extent,extent*2),WHITE,false,2)
		var arc: PackedVector2Array = []
		for i in 49:
			var theta := TAU*i/48.0
			arc.append(cam.unproject_position(_point(node)+Vector3(cos(theta),0,sin(theta))*Nodes.RADIUS/256.0))
		draw_polyline(arc,INK,5,true)
		draw_polyline(arc,tint,2,true)

func nearest_guide(cam: Camera3D) -> Dictionary:
	if state.has("contracts") or selected:
		return {}
	var best := INF
	var goal := {}
	var origin := _point(state.player)
	for node in state.nodes.nodes:
		var point := _point(node)
		if node.status != "active":
			continue
		var distance := origin.distance_to(point)
		if distance < best:
			best = distance
			goal = node
	if not goal:
		return {}
	if not cam.is_position_behind(_point(goal)) and goal.surface == state.player.surface:
		if _in_view(cam.unproject_position(_point(goal))):
			return {}
	if enlarged:
		return Info.large_guide(cam,state,_point(goal),_name_of(goal))
	return Info.standard_guide(cam,state,_point(goal),_name_of(goal))

func _world(cam: Camera3D):
	var layout := Info.device_panels(cam,state,enlarged,compact)
	for node in state.nodes.nodes:
		if node.surface == state.player.surface and not cam.is_position_behind(_point(node)):
			_mark(cam,node,layout)
	var guide := nearest_guide(cam)
	if not guide:
		return
	Info.draw_guide(self,guide,bold,MINT)

func _draw():
	if state.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		_world(cam)
	if enlarged:
		return
	var text := captions()
	if text.get("street",false):
		_street_hud(text)
		return
	var show_bar: bool = not (compact and not selected and not text.has("relay") and state.tick > 150)
	draw_rect(Rect2(617,16,686,86),PANEL)
	_label(Vector2(960,39),text.summary,17,MINT)
	_label(Vector2(960,68),text.target,22,WHITE)
	_label(Vector2(790,91),text.packet,17,GOLD if state.tick<packet_expiry else MUTED)
	_label(Vector2(1130,91),text.feedback,17,GOLD if state.tick<disruption_expiry else MUTED)
	if text.has("checkpoint"):
		draw_rect(Rect2(617,102,686,26),PANEL)
		_label(Vector2(960,121),text.checkpoint,17,BLUE)
		if text.get("side",""):
			draw_rect(Rect2(617,128,686,26),PANEL)
			_label(Vector2(960,147),text.side,17,GOLD)
		if text.has("policy"):
			var policy_y := 960 if show_bar else 1030
			draw_rect(Rect2(510,policy_y,900,34),PANEL)
			_label(Vector2(960,policy_y+24),text.policy,19,GOLD)
		var rows: int = text.perkRows.size()
		var box_h: int = 66 if rows == 0 else (84 if rows == 1 else 106)
		var top_y: int = 1064 - box_h
		draw_rect(Rect2(1554,top_y,350,box_h),PANEL)
		_label(Vector2(1729,top_y+25),text.path,18,MINT)
		for row in rows:
			_label(Vector2(1729,top_y+47+row*22),text.perkRows[row],17,WHITE)
		_label(Vector2(1729,1052),text.effect,17,BLUE)
	var net: Dictionary = state.nodes
	if net.holdTicks:
		draw_rect(Rect2(617,98,686.0*net.holdTicks/Nodes.HOLD_TICKS,4),MINT)
	if not show_bar:
		return
	draw_rect(Rect2(510,998,900,66),PANEL)
	var wait_ticks: int = net.ready-state.tick
	var cooldown := "     •     %.1f s" % (ceilf(wait_ticks/6.0)/10.0) if wait_ticks > 1 and not text.has("relay") else ""
	_label(Vector2(960,1025),text.action+cooldown,19,MINT)
	_label(Vector2(960,1052),text.hints if not compact or state.tick <= 150 else "Pause for details",17,WHITE)

# Keep activation and expiry text visible even when a new job is far away.
# Move offers below combat, away from the projection of the attacker.
func _street_hud(text: Dictionary):
	var y := 16
	for row in [[text.checkpoint,BLUE,19],[text.target if text.track else "",WHITE,20],
			[text.packet if text.livePacket else "",GOLD,17],
			[text.feedback if text.liveFeedback else "",GOLD,17]]:
		if not row[0]:
			continue
		draw_rect(Rect2(617,y,686,31),PANEL)
		draw_rect(Rect2(617,y,4,31),row[1])
		_label(Vector2(960,y+22),row[0],row[2],row[1])
		y += 31
	if state.nodes.holdTicks:
		draw_rect(Rect2(617,y-3,686.0*state.nodes.holdTicks/Nodes.HOLD_TICKS,3),MINT)
	# Keep routine directions and the perk ledger out of active fire.
	var rows := [[text.get("policy",""),GOLD]]
	if text.get("relay",false) or text.nodeFocus:
		var ticks: int = state.nodes.ready-state.tick
		var delay := "  •  %.1f s" % (ceilf(ticks/6.0)/10.0) if ticks>1 and not text.has("relay") else ""
		rows.append([text.action+delay,MINT])
	rows.append([text.get("side",""),GOLD if state.contracts.sideState=="active" else BLUE])
	if text.replay or state.tick<151:
		rows.append([text.hints,WHITE])
	var bottom := 1064
	for i in range(rows.size()-1,-1,-1):
		if not rows[i][0]:
			continue
		bottom -= 34
		draw_rect(Rect2(510,bottom,900,34),PANEL)
		_label(Vector2(960,bottom+24),rows[i][0],18,rows[i][1])
	var build := [text.path]
	if not text.threat:
		build.append_array(text.perkRows)
	if text.get("ack","") or text.payoff:
		build.append(text.get("ack","") if text.get("ack","") else text.payoff)
	if not text.threat or "Setup" not in text.effect:
		build.append(text.effect)
	var height := 13 + build.size()*23
	draw_rect(Rect2(1554,1064-height,350,height),PANEL)
	for i in build.size():
		var tint := GOLD if build[i] in [text.payoff,text.get("ack","")] else (MINT if i==0 else WHITE)
		_label(Vector2(1729,1088-height+i*23),build[i],17,tint)
