extends Control
## U06. Read-only captions and Q8 world marks for the network study.
const Choices := preload("res://choices.gd")
const Contact := preload("res://contact.gd")
const Nodes := preload("res://nodes.gd")
var bindings := preload("res://bindings.gd").new()
var operation := ""
var exit_cursor := 0
var enlarged := false
var contrast := false
var controller := false
var packet := ""
var packet_expiry := 0
var disruption := ""
var disruption_expiry := 0
var state := {}
var selected := {}

func present(snapshot: Dictionary, events: Array, pad: bool, paused: bool):
	if snapshot.tick == 0 or snapshot.tick < state.get("tick",0):
		packet_expiry = 0
		disruption_expiry = 0
	controller = pad
	for event in events:
		if event.eventType in ["alertDelivered","alertDropped"]:
			var verb := "Delivered" if event.eventType == "alertDelivered" else "Dropped"
			packet = "%s  %s → %s" % [verb,event.primaryId,event.secondaryId]
			packet_expiry = event.tick + 90
		match event.eventType:
			"tamperSpike":
				disruption = "%s   Tamper  +%d Exposure" % [event.primaryId,event.payload.amount]
			"nodeHit":
				disruption = "%s   Hit   /   %d left" % [event.primaryId,event.payload.integrity]
			"nodeSuppressed","nodeDestroyed","nodeRestored":
				disruption = event.primaryId + "   " + event.eventType.trim_prefix("node")
			_:
				continue
		disruption_expiry = event.tick + 90
	state = snapshot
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

func _core(c: Dictionary) -> String:
	var held := floorf(c.hold/6.0)/10.0
	match c.core:
		"cache":
			return "Cache   •   Hold zone   %.1f / %.1f s" % [held,Contracts.CACHE_TICKS/60.0]
		"pulse":
			if not c.waves:
				return "Pulse   •   Enter zone to start %d waves" % Contracts.WAVE_COUNT
			if state.player.surface != c.target.surface:
				return "Pulse   •   Return to Civic Plaza"
			if not c.waveActive:
				return "Pulse   •   Next wave in %.1f s" % (ceilf((c.nextWaveTick-state.tick)/6.0)/10.0)
			var guard := Info.wave_guard(state)
			var instruction: String = "Defeat "+Info.TYPES[guard.kind] if guard else "Watch for arrival"
			return "Pulse   •   Wave %d/%d   •   %s" % [c.waves,Contracts.WAVE_COUNT,instruction]
		"disrupt":
			return "Relay %s   •   Destroy or suppress   %.1f / %.1f s" % [c.target.target,held,Contracts.RELAY_TICKS/60.0]
	return "Core complete"

func _side(c: Dictionary) -> String:
	var results := PackedStringArray()
	for kind in Contracts.SIDES:
		if c.history.has(kind):
			results.append(kind.capitalize()+" "+c.history[kind])
	if not c.side:
		return "   •   ".join(results)
	var title: String = c.side.capitalize()
	if c.sideState == "available":
		var previous: String = results[-1] if results else "Optional"
		var keys := "%s   Accept    %s   Decline" % [_button("accept"), _button("decline")]
		var meters := ceili(_point(state.player).distance_to(_point(c.sideTarget)))
		return "%s   •   %s   %d m   /   %d s     %s" % [previous,title,meters,Contracts.SIDE_TICKS/60,keys]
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
		summary = "%s    •    %d HOSTILES    •    %d LIVE CAMERAS" % [
			state.identity.difficulty.to_upper(),state.pulse.enemies.size(),net.activeCameras]
		if not selected:
			target = "Auto-fire   /   Move to evade the red zones" if state.pulse.forecasts else "Auto-fire   /   Cycle to lock a target"
			if state.pulse.enemies.is_empty():
				target = "Area clear" if state.has("contracts") else "Area clear   /   Disrupt the network"
			if incoming:
				target = "%s inbound    /    %.1f s" % [
					Info.TYPES[incoming.kind],ceilf((incoming.dueTick-state.tick)/6.0)/10.0]
	var pending: Array = state.contact.alerts.pending
	var traffic := "Alerts in transit    %d" % pending.size()
	if state.tick < packet_expiry:
		traffic = packet
	var minimum: int = state.contact.get("recoveryFloor",0)
	var feedback := "Exposure Floor %d" % minimum if minimum else "Suppression avoids spikes"
	if selected and selected.kind=="camera" and selected.status!="destroyed":
		feedback = "Break +%d   •   Floor %d" % [Contact.SPIKE,Contact.floor_after_loss(minimum)]
	if state.tick < disruption_expiry:
		feedback = disruption
	var text := {"hints":hints,"summary":summary,"target":target,"packet":traffic,"action":action,"feedback":feedback}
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
		if build.specialization:
			text.path += "   /   " + Choices.title(build.specialization)
		var names: Array = build.perks.map(Choices.title)
		text.perks = "   •   ".join(names)
		text.perkRows = []
		for start in range(0,names.size(),2):
			text.perkRows.append(" • ".join(names.slice(start,start+2)))
		var effects := PackedStringArray()
		if state.contact.has("jammer"):
			effects.append("%d Exposure blocked" % state.contact.jammer.attenuated)
		var ghost: Dictionary = state.contact.get("ghost",{})
		if state.tick < ghost.get("concealedUntil",0):
			effects.append("Concealed")
		if state.tick < ghost.get("decoy",{}).get("expiresTick",0):
			effects.append("Decoy")
		if state.tick < state.pulse.get("guardedUntil",0):
			effects.append("Guard")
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
		var name: String = route.kind.capitalize()
		if e.active:
			text.checkpoint = "%s   •   Hold %.1f s longer" % [name,ceilf((route.required-e.hold)/6.0)/10.0]
			text.side = "Stay inside the ring   •   Leaving resets the clock"
		else:
			text.checkpoint = "%s   •   Hold %d s   •   %s pressure" % [name,route.required/60,["","Light","Medium","Heavy"][route.pressure]]
			text.side = "Enter the ring to begin"
			if e.routes.size()>1:
				text.side += "   •   %s   Switch guide %d/%d" % [_button("exit"),exit_cursor+1,e.routes.size()]
		var jobs: Dictionary = state.contracts
		if jobs.side and jobs.sideState in ["available","active"]:
			if jobs.sideState=="active" and not e.active:
				text.checkpoint = "Follow the job marker   •   Extraction open"
			else:
				text.policy = text.side
			text.side = _side(jobs)
	return text

const POLICIES := {
	"safety":"Safety · 3 m zones",
	"liberties":"Liberties · half direct sensing, faster pursuit"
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
				text.checkpoint = "Evade the red zones" if boss.phase > 1 else "Sidestep charges and volleys"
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
			text.checkpoint = "Moderate defeated   •   Phoenix Steps unlocked"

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
	var span: int = f.radius+f.innerRadius
	return "Move to the clear center" if 4*squared <= span*span else "Move outward past the rim"


func _daemon(text: Dictionary, boss: Dictionary):
	match boss.status:
		"waiting":
			text.checkpoint = "Approach the Improper Search Daemon within %d m" % Info.ENTRY_METRES
		"defeated":
			if state.tick < state.pulse.get("protectedUntil",0):
				text.checkpoint = "Court unlocked   •   Protected %.1f s" % (ceilf((state.pulse.protectedUntil-state.tick)/6.0)/10.0)
				return
			text.checkpoint = "Daemon defeated   •   Authority Court unlocked"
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
					text.action = "Move within %d m of the marked relay" % (Contracts.RADIUS/256)
					text.relay = true
				if ring:
					var slack: int = ring.dueTick-state.tick-DISRUPT_TICKS+boss.hold
					if boss.hold:
						text.checkpoint = "Keep holding   •   Damage resets progress"
					else:
						text.checkpoint = "Relay open   •   Start now" if slack==0 else "Relay open   •   Start within %.2f s" % (slack/60.0)

func _point(node: Dictionary) -> Vector3:
	return Vector3(node.x,node.y,node.z)/256.0

func marker(cam: Camera3D, node: Dictionary) -> Dictionary:
	var caption := _name_of(node)
	match node.status:
		"destroyed": caption += "   DOWN"
		"suppressed": caption += "   " + _timer(node)
	var anchor := cam.unproject_position(_point(node))
	var mark := {"anchor":anchor,"caption":caption}
	if enlarged and _in_view(anchor):
		mark.bounds = Info.node_panel(cam,state,anchor)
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

func _mark(cam: Camera3D, node: Dictionary):
	var mark := marker(cam,node)
	var at: Vector2 = mark.anchor
	if not _in_view(at):
		return
	var tint := MINT if node.kind == "relay" else BLUE
	if node.status == "destroyed":
		tint = MUTED
	elif node.status == "suppressed":
		tint = GOLD
	var locked: bool = state.nodes.targetId == node.id
	var center: Vector2 = mark.bounds.get_center() if enlarged else Info.standard_node_center(at,locked)
	draw_line(at,center,INK,5,true)
	draw_line(at,center,tint,2,true)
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
	for node in state.nodes.nodes:
		if node.surface == state.player.surface and not cam.is_position_behind(_point(node)):
			_mark(cam,node)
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
	draw_rect(Rect2(617,32,686,116),PANEL)
	_label(Vector2(960,61),text.summary,19,MINT)
	_label(Vector2(960,98),text.target,26,WHITE)
	_label(Vector2(790,130),text.packet,19,GOLD if state.tick<packet_expiry else MUTED)
	_label(Vector2(1120,130),text.feedback,19,GOLD if state.tick<disruption_expiry else MUTED)
	if text.has("checkpoint"):
		draw_rect(Rect2(617,148,686,31),PANEL)
		_label(Vector2(960,171),text.checkpoint,18,BLUE)
		if text.has("side"):
			draw_rect(Rect2(617,179,686,32),PANEL)
			_label(Vector2(960,202),text.side,18,GOLD)
		if text.has("policy"):
			draw_rect(Rect2(440,918,1040,40),PANEL)
			_label(Vector2(960,946),text.policy,22,GOLD)
		var rise := 24 if text.perkRows.size()>1 else 0
		draw_rect(Rect2(1510,958-rise,374,86+rise),PANEL)
		_label(Vector2(1697,983-rise if text.perks else 995),text.path,19,MINT)
		for row in text.perkRows.size():
			_label(Vector2(1697,1008-rise+row*24),text.perkRows[row],17,WHITE)
		_label(Vector2(1697,1033 if text.perks else 1026),text.effect,18,BLUE)
	var net: Dictionary = state.nodes
	if net.holdTicks:
		draw_rect(Rect2(617,142,686.0*net.holdTicks/Nodes.HOLD_TICKS,6),MINT)
	draw_rect(Rect2(440,958,1040,86),PANEL)
	var wait_ticks: int = net.ready-state.tick
	var cooldown := "     •     %.1f s" % (ceilf(wait_ticks/6.0)/10.0) if wait_ticks > 1 and not text.has("relay") else ""
	_label(Vector2(960,992),text.action+cooldown,23,MINT)
	_label(Vector2(960,1027),text.hints,20,WHITE)
