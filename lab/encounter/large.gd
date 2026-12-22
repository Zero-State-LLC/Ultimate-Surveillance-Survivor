extends Control
## U-16. Reflow at the 1920×1080 design resolution. Keep the middle clear
## for the playfield. Reuse label controls across frames and mode switches.
const Info := preload("res://overlay.gd")
const Study := preload("res://encounter.gd")
const INK := Color("04101a")
const WHITE := Color("f0f6f5")
const MINT := Color("81ffde")
const GOLD := Color("ffda75")
const ALERT := Color("ff9da9")
const BLUE := Color("9ae0ff")
var controls := preload("res://bindings.gd").new()
var _used := 0
var _picker_open := false
var _approach := PackedVector2Array()
var _areas: Array[Rect2] = []

func _draw():
	if _picker_open:
		draw_rect(Rect2(Vector2.ZERO,size),INK)

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE

func _line(y: int, h: int, value: String, px: int, tint := Color.WHITE, x := 0, w := 1920, active := false, wrap := false):
	var label: Label
	if _used == get_child_count():
		label = Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_stylebox_override("normal",StyleBoxFlat.new())
		add_child(label)
	else:
		label = get_child(_used)
	_used += 1
	var style: StyleBoxFlat = label.get_theme_stylebox("normal")
	style.bg_color = MINT if active else INK
	label.add_theme_color_override("font_color",INK if active else tint)
	label.add_theme_font_size_override("font_size",px)
	# Set width before measuring wrapped text, then clear the previous minimum height.
	label.size = Vector2(w,h)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD if wrap else TextServer.AUTOWRAP_OFF
	label.text = "› "+value if active and not wrap else value
	label.position = Vector2(x,y)
	label.size = Vector2(w,h)
	label.show()

func present(state: Dictionary, paused: bool, pad: bool, selection: Dictionary, cursor: int,
		caption: String, network_text: Dictionary, muted: bool):
	_used = 0
	var show_picker := not selection.is_empty() and not selection.has("row")
	if show_picker != _picker_open:
		_picker_open = show_picker
		queue_redraw()
	if selection.has("row"):
		_bindings(selection,pad)
	elif selection:
		_picker(selection,pad)
	elif paused or state.terminal:
		_result(state,pad,network_text,muted)
	elif state.has("build") and state.build.pending:
		_offer(state,pad,cursor)
	else:
		_hud(state,pad,caption,network_text,muted)
	for i in range(_used,get_child_count()):
		get_child(i).hide()

func _hud(state: Dictionary, pad: bool, caption: String, text: Dictionary, muted: bool):
	var p: Dictionary = state.pulse
	var c: Dictionary = state.contact
	var index := Study.Arsenal.LOADOUTS.find(state.identity.loadout)
	var sensor := Info.camera_status(c.cameras)
	var contact: String = sensor.label + (("  Conf %s" if sensor.overlap else "   Confidence %s") % sensor.values)
	var target := "Searching"
	for enemy in p.enemies:
		if enemy.id == p.targetId:
			target = Info.TYPES[enemy.kind]+" "+enemy.id
	var signature: String = ["Focus %d" % p.focus,"Echo","Primed" if p.get("primeUntil",0)>0 else "Unprimed","Disrupt"][index]
	var dodge := controls.label("dodge",pad)
	if state.player.cooldownTicks:
		dodge = "%.1f s" % (ceilf(state.player.cooldownTicks/6.0)/10.0)
	_line(0,69,"%d HP" % p.hp,50,ALERT if p.hp <= 30 else MINT,0,250)
	var latch := Info.lockdown_hint(state)
	var severity := ALERT if c.detection in ["hunted","lockdown"] else (MINT if c.detection=="hidden" else GOLD)
	var detection: String = "NET HIDDEN" if state.has("strips") and c.detection=="hidden" else c.detection.to_upper()
	if latch:
		detection += " · "+latch
	_line(0,69,detection,36 if latch or detection=="NET HIDDEN" else 48,severity,250,500 if latch else 360)
	_line(0,69,"Exposure %d" % c.exposure,38,Color.WHITE,750 if latch else 610,290 if latch else 330)
	_line(0,69,contact,36 if latch else 38,GOLD if sensor.contact else MINT,1040 if latch else 940,490 if latch else 590)
	_line(0,69,"Dodge  "+dodge,36 if dodge.length()>7 else 48,BLUE,1530,390)
	if text.get("street",false):
		_street(state,pad,text,caption,muted,index,signature,target)
		return
	_line(69,64,Info.NAMES[index],46,BLUE,0,380)
	_line(69,64,signature,36,MINT,380,260)
	_line(69,64,"SYNC READY" if p.sync else "SYNC —",36,GOLD if p.sync else BLUE,640,300)
	_line(69,64,"Target   "+target,40,Color.WHITE,940,590)
	var pause_key := "START" if pad else ("Space" if text.get("replay",false) else "Esc")
	_line(69,64,pause_key+"   Pause",40,MINT,1530,390)
	_line(133,72,text.target,52)
	var slot := 0
	var seen_volleys := {}
	var active_volleys := []
	for ps in p.get("patternProjectiles", []):
		if state.tick < int(ps.get("hitTick", 0)):
			var vid: String = String(ps.get("volleyId", ""))
			if vid and not seen_volleys.has(vid):
				seen_volleys[vid] = true
				active_volleys.append(ps)
	var active_forecasts: int = p.forecasts.filter(func(f): return not f.get("spent",false)).size()
	# Three role warnings can coincide with a boss and a single pending volley.
	var warnings := active_forecasts + active_volleys.size()
	var crowded := warnings > 3
	var column := 384 if warnings > 4 else 480
	for f in p.forecasts:
		if f.get("spent",false):
			continue
		var timer := "NOW" if state.tick >= f.hitTick else "%.2f s" % ((f.hitTick-state.tick)/60.0)
		var source: String = Info.TYPES[f.get("kind","victorianVendor")]
		if crowded:
			_line(205,54,"%s −%d %s" % [source,f.damage,timer],36,ALERT,slot*column,column)
		else:
			_line(205,54,"%s   −%d HP   %s" % [source,f.damage,timer],38,ALERT,slot*640,640)
		slot += 1
	for ps in active_volleys:
		var timer := "%.2f s" % ((int(ps.hitTick) - state.tick) / 60.0)
		var pname: String = String(ps.get("pattern", "volley")).to_upper()
		if crowded:
			_line(205,54,"%s −%d %s" % [pname,int(ps.get("damage",8)),timer],36,ALERT,slot*column,column)
		else:
			_line(205,54,"%s   −%d HP   %s" % [pname,int(ps.get("damage",8)),timer],38,ALERT,slot*640,640)
		slot += 1
	if text.has("policy"):
		_line(259 if slot else 205,54,text.policy,38,GOLD)
		if state.contracts.side and text.side:
			_line(313 if slot else 259,54,text.side,36,GOLD)
	elif text.get("side",""):
		_line(259 if slot else 205,54,text.side,36,GOLD)
	if state.has("nodes"):
		_network(state,text,pad,muted,caption)
		return
	if caption:
		_line(862,54,caption,38,GOLD)
	_line(916,54,"Signal %d/%d     •     Vendors %d/2" % [state.traceTicks,Study.TRACE_TICKS,2-p.enemies.size()],36,BLUE)
	_line(970,55,controls.movement(pad)+"   Move      "+controls.label("target",pad)+("   Cycle      Y   Retry" if pad else " / LMB   Cycle      R   Retry"),40)
	var setup := "R3   Setup" if pad else "P   Setup"
	if state.tick == 0:
		setup += "      %s   Network" % (controls.label("exit",true) if pad else "N")
	_line(1025,55,setup+("      MUTED" if muted else ""),38,MINT)

# Keep 200% type. Size panels to their contents and keep optional offers
# below the play space, with the bindings and countdown always reachable.
static func street_dock(y: int, width: int, lanes: PackedVector2Array, areas: Array[Rect2] = []) -> Vector2i:
	var center := floori((1920-width)*0.5)
	var best := Vector2i(center,lanes.size()+areas.size()+1)
	if lanes.is_empty() and areas.is_empty(): return Vector2i(center,0)
	var positions := PackedInt32Array([center,0,1920-width])
	for i in range(0,lanes.size(),2):
		var a := lanes[i]
		var b := lanes[i+1]
		if absf(a.y-b.y)<0.01: continue
		for level in [y-78,y+23]:
			var cut := a.lerp(b,clampf((level-a.y)/(b.y-a.y),0,1))
			positions.append(clampi(ceili(cut.x)+24,0,1920-width))
			positions.append(clampi(floori(cut.x)-width-24,0,1920-width))
	for area in areas:
		positions.append(clampi(ceili(area.end.x)+24,0,1920-width))
		positions.append(clampi(floori(area.position.x)-width-24,0,1920-width))
	for x in positions:
		var box := Rect2(x,y-55,width,55).grow(23)
		var hits := 0
		for area in areas:
			if area.intersects(box): hits += 1
		for i in range(0,lanes.size(),2):
			if Info._segment_hits_rect(lanes[i],lanes[i+1],box):
				hits += 1
		if hits<best.y or (hits==best.y and absi(x-center)<absi(best.x-center)):
			best = Vector2i(x,hits)
		if hits==0 and x==center: break
	return best

func _street_row(y: int, message: String, tint: Color, px := 38) -> int:
	if message.is_empty():
		return y
	var font := ThemeDB.fallback_font
	var width := clampi(ceili(font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+56,848,1920)
	var dock := street_dock(y,width,_approach,_areas)
	if width==1920 or dock.y:
		message = message.replace("   "," ").replace("  "," ").trim_prefix("Optional · ")
		px = 36
		width = mini(1920,ceili(font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+24)
		dock = street_dock(y,width,_approach,_areas)
	_line(y-55,55,message,px,tint,dock.x,width)
	return y-55

func _street(state: Dictionary, pad: bool, text: Dictionary, caption: String, muted: bool, index: int, signature: String, target: String):
	var p: Dictionary = state.pulse
	var active := Info.active_warnings(state)
	var n := active.size()
	var col := 960
	var cam := get_viewport().get_camera_3d()
	_approach.clear()
	_areas = []
	if cam and n and state.has("strips"):
		_areas = Info._street_layout(cam,state,true).areas
	for i in n:
		var f: Dictionary = active[i]
		if cam and f.get("shape")=="line" and f.has("originX") and f.has("x"):
			_approach.append(cam.unproject_position(Vector3(f.originX,f.y,f.originZ)/256.0))
			_approach.append(cam.unproject_position(Info._point(f)))
		var cue := Info.origin_marker(cam,f,true) if cam else {}
		var bearing := cue.get("arrow","") as String
		var message := Info.warning_text(f,bearing,state.tick,active)
		var row := i if n<=2 else i/2
		_line(69+row*55,55,message,38,ALERT,0 if n<=2 else col*(i%2),col)
	var mark: String = text.get("ack","") if text.get("ack","") else (text.payoff if text.payoff else ("Sync ready" if p.sync else ""))
	var y := 69
	if n==0:
		_line(y,55,Info.NAMES[index]+"   /   "+signature,36,BLUE,0,640)
	if n<2 and mark:
		_line(y,55,mark,36,GOLD if p.sync or text.payoff else MINT,1280 if n else 640,640)
	if not n:
		_line(y,55,("Target   "+target) if target!="Searching" else ("START   Pause" if pad else "Esc   Pause"),36,WHITE,1280,640)
	var bottom := 1080
	if muted:
		_line(124 if n<2 else 179,55,"Muted",36,BLUE,0,186)
	if text.replay:
		bottom = _street_row(bottom,"Replay   •   B   Title" if pad else "Replay   •   Home",BLUE,36)
	if text.get("guided",false) and text.get("lesson","") and not text.nodeFocus:
		# Keep the approach and the windup visible while teaching. Avoid the
		# old full-width card over the cover pocket and two initial forecasts.
		var lines := str(text.lesson).split("\n")
		for i in range(lines.size()-1,-1,-1):
			bottom = _street_row(bottom,lines[i],MINT if i==0 else WHITE,36)
	elif not text.threat and not text.bossLive and not text.nodeFocus and "strip" not in text.target:
		var build: String = text.path+("   •   "+text.perks if text.perks else "")
		if ThemeDB.fallback_font.get_string_size(build,HORIZONTAL_ALIGNMENT_LEFT,-1,36).x>1850:
			bottom = _street_row(bottom,text.perks,WHITE,36)
			build = text.path
		bottom = _street_row(bottom,build,WHITE,36)
	bottom = _street_row(bottom,text.get("side",""),GOLD if state.contracts.sideState=="active" else BLUE,36)
	if text.livePacket or text.liveFeedback:
		var events := PackedStringArray()
		if text.livePacket: events.append(text.packet)
		if text.liveFeedback: events.append(text.feedback)
		bottom = _street_row(bottom,"     /     ".join(events),GOLD,36)
	if text.effect and "Setup" not in text.effect:
		var effect: String = text.effect
		if text.threat and "blocked" in effect:
			effect = "Guard" if "Guard" in effect else ""
		bottom = _street_row(bottom,effect,MINT,36)
	if text.nodeFocus or text.has("relay"):
		var delay: int = state.nodes.ready-state.tick
		var wait := "   •   %.1f s" % (ceilf(delay/6.0)/10.0) if delay>1 and not text.has("relay") else ""
		bottom = _street_row(bottom,text.action+wait,MINT)
	if text.track:
		bottom = _street_row(bottom,text.target,WHITE)
	bottom = _street_row(bottom,text.get("policy",""),GOLD)
	bottom = _street_row(bottom,text.checkpoint,BLUE,36 if text.checkpoint.begins_with("Job marker") else 40)
	_street_row(bottom,caption,GOLD)

func _network(state: Dictionary, text: Dictionary, pad: bool, muted: bool, caption: String):
	if text.get("lesson","") and not state.pulse.forecasts:
		_line(376,112,text.lesson,40,MINT)
	var y := 916
	if caption:
		y -= 54
		_line(y,54,caption,38,GOLD)
	if text.has("checkpoint"):
		y -= 54
		_line(y,54,text.summary,38,BLUE,0,1090)
		_line(y,54,text.path,38,MINT,1090,830)
		if text.perks:
			_line(y-54,54,text.perks,36)
	_line(916,54,text.packet,38,GOLD,0,575)
	_line(916,54,text.feedback,38,Color.WHITE,575,660)
	_line(916,54,text.get("effect","R3   Practice setup" if pad else "P   Practice setup"),36,MINT,1235,685)
	_line(970,54,text.get("checkpoint",text.summary),38,BLUE)
	var action: String = text.action
	var wait: int = state.nodes.ready - state.tick
	if wait > 1 and not text.has("relay"):
		action += "   •   %.1f s" % (ceilf(wait/6.0)/10.0)
	_line(1024,56,action,40,MINT,0,1510)
	var hint := "MUTED" if muted else controls.label("target",pad)+"   Cycle"
	if text.get("replay",false):
		hint = "Replay   •   B   Title" if pad else "Replay   •   Home"
	_line(1024,56,hint,38,BLUE,1510,410)

func _bindings(selection: Dictionary, pad: bool):
	var names := ["Move up","Move down","Move left","Move right","Dodge","Cycle target","Interact","Accept job","Decline job","Select exit"]
	_line(0,98,"GAMEPLAY CONTROLS",54,MINT)
	_line(98,68,selection.notice,40,GOLD)
	for i in controls.ACTIONS.size():
		var action: String = controls.ACTIONS[i]
		var active: bool = i==selection.row
		var y := 166+i*76
		_line(y,76,names[i],44,Color.WHITE,0,880,active)
		_line(y,76,controls.label(action,false),44,BLUE,880,520,active)
		_line(y,76,controls.label(action,true),44,BLUE,1400,520,active)
	var exit_action := "Back" if selection.get("unsaved",false) else "Save and back"
	var help := ("D-pad    Select      A    Change      Y    Defaults      B    " if pad else "↑ ↓   Select      Enter   Change      Delete   Defaults      Esc   ")+exit_action
	if selection.listening:
		help = "Esc or Start    Cancel"
	_line(926,154,help,42,MINT)

func _picker_button(key: int, text: String, px: int, tint: Color, active := false):
	var box := Info.picker_rect(key,true)
	_line(box.position.y,box.size.y,text,px,tint,box.position.x,box.size.x,active)
	if not active:
		var label: Label = get_child(_used-1)
		label.get_theme_stylebox("normal").bg_color = Info.LINE

func _picker(selection: Dictionary, pad: bool):
	var index: int = selection.kit
	var seedable: bool = selection.get("mode") in ["quick","standard"]
	_line(0,164,Info.heading(selection,pad),48,MINT,0,1400 if seedable else 1920)
	if seedable:
		_picker_button(KEY_G,("Y" if pad else "G")+"   New seed",44,MINT)
	for i in 4:
		var locked: bool = i==3 and selection.get("locked",false)
		_picker_button(KEY_1+i,"Arc Loom locked" if locked else Info.NAMES[i],52,BLUE if locked else Color.WHITE,i==index)
	_line(274,104,Info.TRAITS[index],56)
	_line(378,80,"Auto-fire    •    %d m range    •    %s" % [Info.RANGES[index],Info.BRIEF[index]],48,BLUE)
	_line(458,92,Info.Notes.sync_hint(selection),48,GOLD)
	_picker_button(KEY_DOWN,Info.level_text(selection),68,GOLD)
	_picker_button(KEY_TAB,("X" if pad else "Tab")+"   Mode     /     "+Info.practice_mode(selection),48,MINT)
	_picker_button(KEY_HOME,"LB   Title" if pad else "Home   Title",42,BLUE)
	_line(860,80,Info.unlock_hint() if selection.get("locked",false) else "",42,BLUE,480,1440)
	var labels := Info.footer_text(pad,selection.get("mode")=="tutorial")
	for i in Info.FOOTER.size():
		_picker_button(Info.FOOTER[i],labels[i],44,MINT,Info.FOOTER[i]==KEY_ENTER)

func _offer(state: Dictionary, pad: bool, cursor: int):
	var build: Dictionary = state.build
	var title: String = Info.OFFER_TITLES[build.pending]
	_line(0,94,title,64)
	_line(94,56,Info.offer_status(state.checkpoint.clears),40,BLUE)
	_line(150,64,Info.Notes.offer(state,build.options[cursor])[1],42,GOLD)
	for i in build.options.size():
		var id: String = build.options[i]
		var box := Info.offer_rect(i,true)
		var y := int(box.position.y)
		_line(y,86,Study.Choices.title(id),60,BLUE,0,850,i == cursor)
		_line(y,86,Info.Notes.offer(state,id)[0],50,GOLD,850,1070,i == cursor,true)
		_line(y+86,int(box.size.y)-86,Study.Choices.description(id),46,Color.WHITE,0,1920,i == cursor,true)
	var hints := Info.offer_controls(pad)
	_line(946,134,hints,50,MINT)

func _result(state: Dictionary, pad: bool, settings: Dictionary, muted: bool):
	var reports: Dictionary = settings.get("reports",{})
	if reports.get("id",-1)>=0:
		_line(0,156,Info.report_title(reports),62,GOLD)
		_line(156,100,Info.report_status(reports),40,BLUE)
		for i in 8:
			_line(256+i*84,84,reports.rows[i] if i<reports.rows.size() else "",42,WHITE if i%2==0 else BLUE)
		_line(928,66,reports.get("kit",""),36,GOLD)
		_line(994,86,Info.report_footer(reports,pad),44,MINT)
		return
	var title := "Run paused"
	var help := "Release all controls, then resume."
	if reports: help += "    •    "+("RT" if pad else "F4")+"   Reports"
	var tint := GOLD
	match state.terminal:
		"extracted":
			title = "Extracted"
			help = settings.get("exit_name",state.extraction.active.capitalize())+"   •   Both bosses defeated"
			tint = MINT
		"clear":
			title = "Signal delivered"
			help = "Both Vendors defeated. You returned Hidden."
			tint = MINT
		"death":
			title = "Courier down"
			var hit: Dictionary = state.pulse.lastDamage
			help = "%s %s dealt the final %d damage." % [Info.TYPES[hit.kind],hit.sourceId,hit.amount]
			tint = ALERT
		"lockdown":
			title = "Lockdown"
			help = "Exposure reached %d." % state.contact.exposure
			tint = ALERT
	_line(0,90,Info.NAMES[Study.Arsenal.LOADOUTS.find(state.identity.loadout)]+settings.get("run_label",""),40,BLUE)
	var incident: Dictionary = settings.get("incident",{})
	if incident:
		title = incident.verdict
		help = incident.chain
	var ledger := Info.job_log(state) if not state.terminal else ""
	if not state.terminal and state.has("strips") and settings.get("lesson",""):
		_line(90,88,title,72,tint)
		_line(178,120,settings.lesson,40,MINT,0,1920,false,true)
		_line(298,62,help,38,BLUE)
	elif ledger:
		_line(90,112,title,80,tint)
		_line(202,58,help,40)
		_line(260,100,ledger,40,BLUE)
	else:
		_line(90,170,title,92 if incident else 116,tint)
		_line(260,100,help,54)
	var actions := "Y   Retry      BACK   Sound      B   Quit" if pad else "R   Retry      M   Sound      Q   Quit"
	if not state.terminal:
		actions = ("START   Resume      " if pad else "Esc   Resume      ")+actions
		var pressure := Info.Notes.pressure(state)
		var h := 56 if pressure else 80
		var px := 38 if pressure else 48
		_line(360,h,("Up" if pad else "T")+"   Text    200%",px,MINT)
		_line(360+h,h,("Down" if pad else "F")+"   Reduced motion and flashes    "+("On" if settings.reduced else "Off"),px)
		_line(360+2*h,h,("Left" if pad else "C")+"   Captions    "+("On" if settings.captions else "Off"),px)
		_line(360+3*h,h,("Right" if pad else "H")+"   Quality    "+settings.quality.capitalize(),px)
		_line(360+4*h,h,Info.mixer(settings.get("mix",[100,100,100]),pad),px,GOLD)
		if pressure:
			_line(640,60,pressure[0],40,GOLD)
			_line(700,60,pressure[1],40,BLUE)
	else:
		var detail := "Time    %.2f s" % (state.tick/60.0)
		if state.terminal == "death":
			var cause: Dictionary = state.pulse.lastDamage
			detail = Info.retry_hint(cause.kind,cause.get("pattern",""))
		elif state.terminal == "lockdown":
			detail = "Break contact early. Stay clear to lower Exposure."
		if incident:
			_line(360,132,incident.network,40,BLUE)
			_line(492,156,incident.tip,46,MINT,0,1920,false,true)
			_line(648,112,incident.priority if incident.priority else (detail if state.terminal=="extracted" else ""),40,BLUE)
		else:
			_line(360,400,detail,48,BLUE)
	_line(760,100,Info.setup_hint(pad),44,BLUE)
	if settings.get("record",""):
		_line(860,100,settings.record,42,GOLD)
	else:
		_line(860,100,("LB" if pad else "N")+("   Start Residential trace" if state.has("nodes") else "   Start network practice"),44,BLUE)
	_line(960,120,actions+("     •   Muted" if muted else ""),46,MINT)
