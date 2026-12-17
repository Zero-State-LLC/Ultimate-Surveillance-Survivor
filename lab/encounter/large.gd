extends Control
## U-16. Reflow at the 1920×1080 design resolution. Keep the middle clear
## for the playfield. Reuse label controls across frames and mode switches.
const Info := preload("res://overlay.gd")
const Study := preload("res://encounter.gd")
const INK := Color("04101a")
const MINT := Color("81ffde")
const GOLD := Color("ffda75")
const ALERT := Color("ff9da9")
const BLUE := Color("9ae0ff")
var controls := preload("res://bindings.gd").new()
var _used := 0
var _picker_open := false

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
	var sensor := {}
	for row in c.cameras:
		if row.contact or sensor.is_empty() or (not sensor.contact and row.confidence > sensor.confidence):
			sensor = row
	var contact: String = "CAM "+sensor.id if sensor.contact else ("LOST "+sensor.id if sensor.confidence else "CLEAR")
	var target := "Searching"
	for enemy in p.enemies:
		if enemy.id == p.targetId:
			target = Info.TYPES[enemy.kind]+" "+enemy.id
	var signature: String = ["Focus %d" % p.focus,"Echo","Primed" if p.get("primeUntil",0)>0 else "Unprimed","Disrupt"][index]
	var dodge := controls.label("dodge",pad)
	if state.player.cooldownTicks:
		dodge = "%.1f s" % (ceilf(state.player.cooldownTicks/6.0)/10.0)
	_line(0,69,"%d HP" % p.hp,50,ALERT if p.hp <= 30 else MINT,0,250)
	_line(0,69,c.detection.to_upper(),48,GOLD,250,360)
	_line(0,69,"Exposure %d" % c.exposure,38,Color.WHITE,610,330)
	_line(0,69,contact+"   Confidence %d" % sensor.confidence,38,GOLD if sensor.contact else MINT,940,590)
	_line(0,69,"Dodge  "+dodge,48,BLUE,1530,390)
	_line(69,64,Info.NAMES[index],46,BLUE,0,380)
	_line(69,64,signature,36,MINT,380,260)
	_line(69,64,"SYNC READY" if p.sync else "SYNC —",36,GOLD if p.sync else BLUE,640,300)
	_line(69,64,"Target   "+target,40,Color.WHITE,940,590)
	_line(69,64,("START" if pad else "Esc")+"   Pause",40,MINT,1530,390)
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
	var crowded: bool = (active_forecasts + active_volleys.size()) > 3
	for f in p.forecasts:
		if f.get("spent",false):
			continue
		var timer := "NOW" if state.tick >= f.hitTick else "%.2f s" % ((f.hitTick-state.tick)/60.0)
		var source: String = Info.TYPES[f.get("kind","victorianVendor")]
		if crowded:
			_line(205,54,"%s −%d %s" % [source,f.damage,timer],36,ALERT,slot*480,480)
		else:
			_line(205,54,"%s   −%d HP   %s" % [source,f.damage,timer],38,ALERT,slot*640,640)
		slot += 1
	for ps in active_volleys:
		if slot >= (4 if crowded else 3):
			break
		var timer := "%.2f s" % ((int(ps.hitTick) - state.tick) / 60.0)
		var pname: String = String(ps.get("pattern", "volley")).to_upper()
		if crowded:
			_line(205,54,"%s −%d %s" % [pname,int(ps.get("damage",8)),timer],36,ALERT,slot*480,480)
		else:
			_line(205,54,"%s   −%d HP   %s" % [pname,int(ps.get("damage",8)),timer],38,ALERT,slot*640,640)
		slot += 1
	if text.has("policy"):
		_line(259 if slot else 205,54,text.policy,38,GOLD)
		if state.contracts.side and text.side:
			_line(313 if slot else 259,54,text.side,36,GOLD)
	elif text.has("side"):
		_line(259 if slot else 205,54,text.side,36,GOLD)
	if state.has("nodes"):
		_network(state,text,pad,muted,caption)
		return
	if caption:
		_line(862,54,caption,38,GOLD)
	_line(916,54,"Signal %d/%d     •     Vendors %d/2" % [state.traceTicks,Study.TRACE_TICKS,2-p.enemies.size()],36,BLUE)
	_line(970,55,controls.movement(pad)+"   Move      "+controls.label("target",pad)+("   Cycle      Y   Retry" if pad else " / LMB   Cycle      R   Retry"),40)
	_line(1025,55,("R3   Setup      LB   Network" if pad else "P   Setup      N   Network")+("      MUTED" if muted else ""),38,MINT)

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
	_line(1024,56,"MUTED" if muted else controls.label("target",pad)+"   Cycle",38,BLUE,1510,410)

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
	var help := "D-pad    Select      A    Change      Y    Defaults      B    Save and back" if pad else "↑ ↓   Select      Enter   Change      Delete   Defaults      Esc   Save and back"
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
		_picker_button(KEY_1+i,"Loom locked" if locked else Info.NAMES[i],52,BLUE if locked else Color.WHITE,i==index)
	_line(274,180,Info.TRAITS[index],56)
	_line(454,96,"Auto-fire    •    %d m range    •    %s" % [Info.RANGES[index],Info.BRIEF[index]],48,BLUE)
	_picker_button(KEY_DOWN,Info.level_text(selection),68,GOLD)
	_picker_button(KEY_TAB,("X" if pad else "Tab")+"   Mode     /     "+Info.practice_mode(selection),48,MINT)
	_picker_button(KEY_HOME,"LB   Title" if pad else "Home   Title",42,BLUE)
	_line(860,80,"Win Standard to unlock Arc Loom" if selection.get("locked",false) else "",42,BLUE,480,1440)
	var labels := Info.footer_text(pad)
	for i in Info.FOOTER.size():
		_picker_button(Info.FOOTER[i],labels[i],44,MINT,Info.FOOTER[i]==KEY_ENTER)

func _offer(state: Dictionary, pad: bool, cursor: int):
	var build: Dictionary = state.build
	var title: String = {"branch":"Pick a countermeasure","specialization":"Choose a specialization",
		"perk":"Choose a perk","optional":"Choose a reward"}[build.pending]
	_line(0,130,title,92)
	_line(130,74,"CHECKPOINT   %02d     /     TIME FROZEN" % state.checkpoint.clears,44,BLUE)
	for i in build.options.size():
		var id: String = build.options[i]
		var box := Info.offer_rect(i,true)
		var y := int(box.position.y)
		_line(y,86,Study.Choices.title(id),60,BLUE,0,1920,i == cursor)
		_line(y+86,int(box.size.y)-86,Study.Choices.description(id),46,Color.WHITE,0,1920,i == cursor,true)
	var hints := "D-PAD   Browse       A   Equip       B   Pause" if pad else "↑ ↓   Browse       Enter   Equip       Esc   Pause"
	_line(946,134,hints,50,MINT)

func _result(state: Dictionary, pad: bool, settings: Dictionary, muted: bool):
	var title := "Run paused"
	var help := "Release movement before resuming."
	var tint := GOLD
	match state.terminal:
		"extracted":
			title = "Extracted"
			help = state.extraction.active.capitalize()+"   •   Both bosses defeated"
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
	_line(90,170,title,116,tint)
	_line(260,100,help,54)
	var actions := "Y   Retry      BACK   Sound      B   Quit" if pad else "R   Retry      M   Sound      Q   Quit"
	if not state.terminal:
		actions = ("START   Resume      " if pad else "Esc   Resume      ")+actions
		_line(360,80,("Up" if pad else "T")+"   Text    200%",48,MINT)
		_line(440,80,("Down" if pad else "F")+"   Reduced motion and flashes    "+("On" if settings.reduced else "Off"),48)
		_line(520,80,("Left" if pad else "C")+"   Captions    "+("On" if settings.captions else "Off"),48)
		_line(600,80,("Right" if pad else "H")+"   Quality    "+settings.quality,48)
		_line(680,80,Info.mixer(settings.get("mix",[100,100,100]),pad),48,GOLD)
	else:
		_line(360,400,Info.retry_hint(state.pulse.lastDamage.kind) if state.terminal == "death" else "Time    %.2f s" % (state.tick/60.0),48,BLUE)
	_line(760,100,("R3" if pad else "P")+"   Loadout and run modes",44,BLUE)
	if settings.get("record",""):
		_line(860,100,settings.record,42,GOLD)
	else:
		_line(860,100,("LB" if pad else "N")+("   Start Residential trace" if state.has("nodes") else "   Start network practice"),44,BLUE)
	_line(960,120,actions+("     •   Muted" if muted else ""),46,MINT)
