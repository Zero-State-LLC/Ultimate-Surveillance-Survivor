extends Control
## Home / Content. One logical cursor for pointer, D-pad and keyboard.
const Kit := preload("res://sdk_kit.gd")
const Library := preload("res://sdk_library.gd")
const Session := preload("res://sdk_run.gd")
const TABS := ["Play","Import","Installed","History"]
const INK := Color("06141f")
const MINT := Color("79ffda")
const GOLD := Color("ffca76")
const DIM := Color("b4cad3")
const PANEL := Color("102734")
const BACK := Rect2(92,916,280,96)
const DETAILS := Rect2(390,916,468,96)
const SECONDARY := Rect2(890,916,380,96)
const PRIMARY := Rect2(1290,916,540,96)
const PLATE := Rect2(890,280,940,600)
const PORTRAIT := Rect2(918,306,236,236)
signal launch(selection: Dictionary, mode: String)
signal watch(playback: Dictionary)
signal back
var db := Library.new()
var tab := 0
var cursor := 0
var large := false:
	set(value):
		large=value
		if is_node_ready():
			file_picker.content_scale_factor=_scale_text()
			if is_visible_in_tree():
				_layout()
var pending := {}
var notice := ""
var choices := []
var detail := []
var confirm := ""
var file_picker: FileDialog
var pad := false
var _art := {}
var _head := ""
var _action := ""
var _remove := false
var _blocked := false
var reading := false
var _body := Label.new()
var _stage: SubViewport
var _actor := {}

func _ready():
	hide()
	size=Vector2(1920,1080)
	mouse_filter=MOUSE_FILTER_IGNORE
	accessibility_name="Local content"
	accessibility_live=AccessibilityServer.LIVE_POLITE
	_body.name="Details"
	_body.mouse_filter=MOUSE_FILTER_IGNORE
	_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_body.clip_text=true
	_body.add_theme_color_override("font_color",Color.WHITE)
	_body.add_theme_constant_override("line_spacing",4)
	add_child(_body)
	visibility_changed.connect(_portrait)
	file_picker=FileDialog.new()
	file_picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	file_picker.access=FileDialog.ACCESS_FILESYSTEM
	file_picker.filters=PackedStringArray(["*.usskit ; Creator kit"])
	file_picker.file_selected.connect(inspect_file)
	file_picker.title="Import a local kit"
	add_child(file_picker)

func open(enlarged: bool, controller: bool):
	pad=controller
	large=enlarged
	show()
	if not db.refresh():
		tab_to(0)
		tell("Custom library unavailable. Base modes remain available from the title.")
		return
	tab_to(0 if db.data.catalog else 1)
	if db.status=="recovered":
		tell("Recovered the previous verified library after a damaged save.")

func tell(text: String):
	notice=text
	_layout()

func _row(name: String, note: String, key: String):
	choices.append([name,note,key])

func tab_to(next: int, prefer := ""):
	reading = false
	tab = posmod(next,4)
	cursor = 0
	choices = []
	pending = {}
	notice = ""
	confirm = ""
	if db.data:
		match tab:
			0:
				_row("Custom Quick","Shortcut through the city","quick")
				_row("Custom Standard","Full route","standard")
				_row("Use all stock kits","Disable all custom selections","base")
			1:
				_row("Choose a local file","Browse for a .usskit file","browse")
				var folder := OS.get_executable_path().get_base_dir().path_join("Kits")
				if DirAccess.dir_exists_absolute(folder):
					var files := DirAccess.get_files_at(folder)
					files.sort()
					for file in files:
						if file.get_extension().to_lower()=="usskit" and choices.size()<65:
							_row(file.get_basename(),"Kits folder",folder.path_join(file))
			2:
				var items := []
				var current := db.selection()
				var active: Array = current.lock.packages.map(func(p):return p.sha256) if current.ok else []
				for h in db.data.catalog:
					var m: Dictionary = db.data.catalog[h].manifest
					items.append([m.id+"@"+m.version,h])
				items.sort_custom(func(a,b):return a[0]<b[0])
				for pair in items:
					var h: String = pair[1]
					var p: Dictionary = db.data.catalog[h]
					var state := "Enabled" if h in db.data.selected else ("Required" if h in active else "Disabled")
					_row(p.manifest.name,state+"   /   "+p.manifest.version,h)
			3:
				for i in db.data.history.size():
					var r: Dictionary = db.data.history[i].receipt
					_row(r.identity.mode.capitalize()+"   /   "+r.outcome.capitalize(),r.date+"   ·   "+str(r.durationTicks)+" ticks",str(i))
	for i in choices.size():
		if choices[i][2]==prefer:
			cursor=i
	_refresh()

func inspect_file(path: String):
	tab_to(1)
	pending=Kit.read(path)
	if pending.ok:
		_row(pending.project.manifest.name,"Inspect before installing",path)
		cursor=choices.size()-1
	else:
		notice=Kit.diagnostic(pending)
	_refresh()

func _selection_lines():
	var resolved := db.selection()
	if not resolved.ok:
		detail=[Kit.diagnostic(resolved)]
		return
	var names := {"city":"Civic Seam","player":"Courier","enemy":"Vendor","boss":"Moderate"}
	for p in resolved.lock.packages:
		var project: Dictionary = db.data.catalog[p.sha256]
		names[Kit.check(project).slot] = project.manifest.name
	for slot in Kit.SLOTS:
		detail.append(slot.capitalize()+"   /   "+names[slot])
	_art = resolved.slots.get("city",Kit.City.template("standard"))

func _describe(p: Dictionary):
	var m: Dictionary = p.manifest
	_art = p.declaration
	_head = m.name
	detail = [m.author+"   •   "+m.license.capitalize(),m.source,m.id+"   /   "+m.version,
		"Private   •   SDK 0.1   •   "+("City" if m.type=="city" else p.declaration.role.capitalize()),
		"SHA-256   "+Kit.sha(p)]
	for dep in m.dependencies:
		detail.append("Requires "+dep.id+" "+dep.version+"   "+dep.sha256)

func _revision(h: String) -> String:
	var m: Dictionary = db.data.catalog[h].manifest
	return m.name+" "+m.version

func _saved(h: String) -> String:
	var count := db.affected(h)
	return "1 saved run" if count==1 else "%d saved runs" % count

func _usage(h: String, active: Array) -> String:
	var state := "Enabled" if h in active else "Installed"
	var lines := ["%s   ·   %s   ·   %s" % [state,_revision(h),_saved(h)]]
	for ref in db.references(h):
		lines.append(("Required by " if ref in active else "Referenced by ")+_revision(ref))
	return "  /  ".join(lines)

func _impact(p: Dictionary, hash: String, installing: bool):
	var valid := db.preflight(p)
	if not valid.ok:
		notice=Kit.diagnostic(valid)
		_blocked=true
		_action="Blocked"
		return
	var active: Array = db.selection().lock.packages.map(func(pin):return pin.sha256)
	var existing: bool = db.data.catalog.has(hash)
	var used := db.dependents(hash) if existing else []
	var status := db.preview(hash,{} if existing else p)
	var impact := []
	if existing:
		impact.append(_usage(hash,active))
	for h in db.data.catalog:
		if h==hash:
			continue
		var other: Dictionary = db.data.catalog[h]
		if other.manifest.id==p.manifest.id or (h in active and Kit.check(other).slot==valid.slot):
			impact.append(_usage(h,active))
	if installing:
		if existing:
			notice="Already enabled." if used else "Already installed."
			_action="View installed"
		else:
			_action="Install"
			impact.push_front("Installs disabled. Saved runs keep their original versions.")
	else:
		_remove=true
		_action="Disable" if used else "Enable"
	if not used and not status.ok:
		notice=Kit.diagnostic(status)
		if not installing:
			_action="Blocked"
			_blocked=true
	elif not used:
		if status.ok:
			impact.append("Compatible with the selected kits.")
		for h in active:
			if not status.lock.packages.any(func(pin):return pin.sha256==h):
				impact.push_front("Enabling replaces "+_revision(h)+". History retained.")
	if confirm:
		var removing := confirm=="remove"
		_action="Remove" if removing else "Confirm"
		notice=("Remove this version? Reinstall for replays.   ·   "+_saved(hash)) if removing else "Disable the dependent kits too?"
		if used:
			impact.push_front("Turns off "+", ".join(used.map(_revision)))
	impact.append_array(detail)
	detail=impact

func _refresh():
	_art={}
	_head="Local library"
	_remove=false
	_blocked=false
	_action=""
	detail=[]
	var key: String = choices[cursor][2] if choices else ""
	if not db.data:
		detail=["Return to the title to play stock modes."]
	elif tab==0:
		_head="Selected kits"
		_selection_lines()
		_action="Disable all" if key=="base" else "Choose loadout"
	elif tab==1:
		_head="Add a kit"
		detail=["Choose a local file or a kit shown here.","Install it, then select Enable.","Run history stays separate from Daily."]
		_action="Browse" if key=="browse" else "Inspect kit"
		if pending.get("ok",false):
			_describe(pending.project)
			_impact(pending.project,pending.sha256,true)
	elif tab==2:
		if choices:
			_describe(db.data.catalog[key])
			_impact(db.data.catalog[key],key,false)
		else:
			_head="No kits installed"
			detail=["Open Import and choose a local kit."]
	else:
		_head="Custom runs"
		if choices:
			var entry: Dictionary = db.data.history[cursor]
			var ready := Kit.restore(db.data.catalog,entry.lock)
			_blocked=not ready.ok or not entry.tape
			detail=["Seed   "+entry.receipt.identity.seed,"Kits   "+str(entry.lock.packages.size())]
			for p in entry.lock.packages:
				detail.append(p.id+"   "+p.version+"   "+p.sha256)
			if not ready.ok:
				notice=Kit.diagnostic(ready)
			elif not entry.tape:
				notice="The command recording expired. Summary retained."
			_action="Unavailable" if _blocked else "Watch replay"
		else:
			detail=["Start a Custom run from Play.","Your official records stay separate."]
	_layout()

func _activate():
	if choices.is_empty() or _blocked and not confirm:
		return
	var key: String = choices[cursor][2]
	var result := {}
	match tab:
		0:
			if key=="base":
				result=db.clear_selection()
				if result.ok:
					tell("All custom kits disabled.")
					return
			else:
				result=db.selection()
				if result.ok:
					launch.emit(result,key)
					return
		1:
			if pending.get("ok",false):
				var existing: bool=db.data.catalog.has(pending.sha256)
				result=db.install(pending.project)
				if result.ok:
					tab_to(2,result.sha256)
					reading=existing and not db.dependents(result.sha256).is_empty()
					if reading:
						tell("Already enabled.")
					elif not existing and not _blocked:
						tell("Installed. Enable this version to play it.")
					return
			elif key=="browse":
				file_picker.popup_centered_ratio(0.8)
				return
			else:
				inspect_file(key)
				return
		2:
			var used := db.dependents(key)
			if confirm=="remove":
				result=db.remove(key)
			elif used:
				if not confirm and used!=[key]:
					confirm="disable"
					_refresh()
					return
				result=db.disable(key)
			else:
				result=db.enable(key)
			if result.ok:
				tab_to(2,key)
				return
		3:
			result=Session.prepare(db,db.data.history[cursor])
			if result.ok:
				watch.emit(result)
				return
	tell(Kit.diagnostic(result))

func _select(index: int):
	cursor=index
	confirm=""
	notice=""
	pending={}
	_refresh()

func _cancel():
	if confirm:
		_select(cursor)
	elif pending:
		tab_to(tab)
	else:
		back.emit()

func event_action(event: InputEvent):
	if file_picker.visible:
		return
	var key: int = event.keycode if event is InputEventKey else -1
	pad=event is InputEventJoypadButton
	var button: int = event.button_index if pad else -1
	var accept := key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or button==JOY_BUTTON_A
	var remove := key==KEY_DELETE or button==JOY_BUTTON_Y
	var more := key==KEY_I or button==JOY_BUTTON_X
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			key=KEY_DOWN if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else KEY_UP
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var pt: Vector2 = event.position
			if BACK.has_point(pt):
				key=KEY_ESCAPE
			elif reading:
				if PRIMARY.has_point(pt):
					key=KEY_PAGEDOWN
				elif SECONDARY.has_point(pt):
					key=KEY_PAGEUP
			else:
				for i in 4:
					if _tab_rect(i).has_point(pt):
						tab_to(i)
						return
				for i in range(_start(),mini(choices.size(),_start()+_rows())):
					if _row_rect(i).has_point(pt):
						if i==cursor and not confirm:
							_activate()
						else:
							_select(i)
						return
				more=DETAILS.has_point(pt) or PLATE.has_point(pt)
				remove=SECONDARY.has_point(pt)
				accept=PRIMARY.has_point(pt)
	var cancel := key in [KEY_ESCAPE,KEY_HOME] or button==JOY_BUTTON_B
	if reading:
		if cancel or more or accept:
			reading=false
			_layout()
		elif key in [KEY_PAGEUP,KEY_UP,KEY_LEFT] or button in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER]:
			_turn(-1)
		elif key in [KEY_PAGEDOWN,KEY_DOWN,KEY_RIGHT] or button in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER]:
			_turn(1)
	elif more:
		reading=true
		_layout()
	elif cancel:
		_cancel()
	elif key==KEY_LEFT or button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER]:
		tab_to(tab-1)
	elif key in [KEY_RIGHT,KEY_TAB] or button in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER]:
		tab_to(tab+1)
	elif remove and _remove and not confirm:
		confirm="remove"
		_refresh()
	elif accept:
		_activate()
	elif choices:
		if key==KEY_UP or button==JOY_BUTTON_DPAD_UP:
			_select(posmod(cursor-1,choices.size()))
		elif key==KEY_DOWN or button==JOY_BUTTON_DPAD_DOWN:
			_select((cursor+1)%choices.size())
	queue_redraw()

func _scale_text() -> int:
	return 2 if large else 1

func _rows() -> int:
	return 3 if large else 6

func _start() -> int:
	return cursor-cursor%_rows()

func _tab_rect(i: int) -> Rect2:
	return Rect2(92+435*i,150,420,100)

func _row_rect(i: int) -> Rect2:
	var h := 100*_scale_text()
	return Rect2(92,280+h*(i%_rows()),766,h-6)

func _layout():
	var lines := detail.duplicate()
	if notice:
		lines.push_front(notice)
	if reading:
		if choices:
			lines.push_front(choices[cursor][1])
			if _head!=choices[cursor][0]:
				lines.push_front(choices[cursor][0])
		lines.push_front(_head)
	_body.add_theme_font_size_override("font_size",24*_scale_text())
	_body.position=Vector2(128,204) if reading else Vector2(924,566 if _art else 424)
	_body.size=Vector2(1660,644) if reading else Vector2(874,850-_body.position.y)
	_body.lines_skipped=0
	if reading:
		_body.max_lines_visible=9 if large else 17
	elif _art:
		_body.max_lines_visible=4 if large else 7
	else:
		_body.max_lines_visible=6 if large else 11
	_body.text="\n".join(lines)
	_body.accessibility_name="Full details" if reading else "Summary"
	accessibility_description=TABS[tab]+". "+(choices[cursor][0]+". " if choices else "")+_head+". "+". ".join(lines)+". "+("Back" if reading else _action)
	_portrait()
	queue_redraw()

func _pages() -> int:
	return maxi(1,ceili(float(_body.get_line_count())/_body.max_lines_visible))

func _page() -> int:
	return floori(float(_body.lines_skipped)/_body.max_lines_visible)

func _turn(delta: int):
	_body.lines_skipped=clampi(_page()+delta,0,_pages()-1)*_body.max_lines_visible
	_body.accessibility_name="Details page %d of %d" % [_page()+1,_pages()]

func _portrait():
	# A single static frame from the same presenter as Studio. No live preview in a run.
	var show_model := is_visible_in_tree() and not reading and _art.has("role")
	if _stage and (not show_model or _actor!=_art):
		_stage.free()
		_stage=null
		_actor={}
	if not show_model or _stage:
		return
	_actor=_art
	_stage=SubViewport.new()
	_stage.size=Vector2i(472,472)
	_stage.own_world_3d=true
	_stage.gui_disable_input=true
	_stage.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(_stage)
	var camera := Camera3D.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=INK
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b4cde1")
	env.ambient_light_energy=0.78
	camera.environment=env
	camera.fov=35
	_stage.add_child(camera)
	camera.current=true
	var center := Vector3.UP*float({"player":0.92,"enemy":1.05,"boss":1.48}[_actor.role])
	camera.position=center+Vector3(0,0.6,center.y*4.5).rotated(Vector3.UP,0.25)
	camera.look_at(center)
	var key := DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-51,-39,0)
	key.light_color=Color("ffeed5")
	key.light_energy=1.85
	_stage.add_child(key)
	var edge := DirectionalLight3D.new()
	edge.rotation_degrees=Vector3(-24,145,0)
	edge.light_color=Color("96dce8")
	edge.light_energy=2.0
	_stage.add_child(edge)
	var model := preload("res://sdk_preview.gd").new()
	_stage.add_child(model)
	model.show_actor(_actor,"idle",0.4)

func _preview():
	if _stage:
		draw_texture_rect(_stage.get_texture(),PORTRAIT,false)
		return
	if not _art.has("districts"):
		return
	draw_rect(PORTRAIT,INK)
	var points := []
	var bounds := Rect2()
	for d in _art.districts:
		var point := Vector2(d.x,d.z)
		bounds=bounds.expand(point) if points else Rect2(point,Vector2.ZERO)
		points.append(point)
	var scale_px := 186.0/maxf(1,maxf(bounds.size.x,bounds.size.y))
	for i in points.size():
		points[i]=PORTRAIT.get_center()+(points[i]-bounds.get_center())*scale_px
	for link in Kit.City.Source.PLAN.links:
		draw_line(points[link[0]-1],points[link[1]-1],DIM,4,true)
	for i in points.size():
		var radius := minf(19,scale_px*0.36)
		draw_rect(Rect2(points[i]-Vector2.ONE*radius,Vector2.ONE*radius*2),GOLD if i==6 else MINT if i==0 else Color("42667a"))

func _line(rect: Rect2, text: String, color: Color, font_size: int, centered := false):
	var px := font_size*_scale_text()
	var line := TextLine.new()
	line.width=rect.size.x
	line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	line.alignment=HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	line.add_string(text,ThemeDB.fallback_font,px)
	line.draw(get_canvas_item(),rect.position+Vector2(0,(rect.size.y-line.get_size().y)*0.5),color)

func _button(rect: Rect2, text: String, ink: Color, bg := PANEL, px := 24):
	draw_rect(rect,bg)
	_line(rect.grow(-8),text,ink,px,true)

func _draw():
	draw_rect(Rect2(0,0,1920,1080),Color("06141ffa"))
	_line(Rect2(92,10,910,122),"DETAILS" if reading else "LOCAL CONTENT",Color.WHITE,46)
	_line(Rect2(1020,10,810,122),"OFFLINE   /   UNRANKED",MINT,25)
	_button(BACK,("B" if pad else "Esc")+"  Back",Color.WHITE)
	if reading:
		draw_rect(Rect2(92,160,1738,720),PANEL)
		_line(DETAILS,"%d / %d" % [_page()+1,_pages()],MINT,26,true)
		_button(SECONDARY,"↑  Previous",DIM if _page()==0 else Color.WHITE)
		_button(PRIMARY,"↓  Next",INK,DIM if _page()+1==_pages() else MINT)
		_line(Rect2(92,1014,1738,64),"D-pad   Turn page" if pad else "↑ ↓   Turn page     /     Mouse wheel",DIM,22)
		return
	for i in 4:
		_button(_tab_rect(i),TABS[i],INK if i==tab else DIM,MINT if i==tab else PANEL,32)
	for i in range(_start(),mini(choices.size(),_start()+_rows())):
		var box := _row_rect(i)
		var active := i==cursor
		draw_rect(box,Color("193c48") if active else PANEL)
		if active:
			draw_rect(Rect2(box.position,Vector2(8,box.size.y)),GOLD)
		_line(Rect2(120,box.position.y+4,710,50*_scale_text()),choices[i][0],Color.WHITE,30)
		_line(Rect2(120,box.position.y+50*_scale_text(),710,40*_scale_text()),choices[i][1],MINT if active else DIM,22)
	draw_rect(PLATE,PANEL)
	_preview()
	if _art:
		_line(Rect2(1182,313,622,98),_head,MINT,34)
		var description: String = "City map" if _art.has("districts") else _art.role.capitalize()+"  /  "+_art.shape
		_line(Rect2(1182,424,622,85),description,DIM,23)
	else:
		_line(Rect2(924,292,874,112),_head,MINT,34)
	_button(DETAILS,("X" if pad else "I")+"  Details",Color.WHITE)
	if _remove and not confirm:
		_button(SECONDARY,("Y" if pad else "Del")+"  Remove",GOLD)
	if _action:
		_button(PRIMARY,("A" if pad else "Enter")+"  "+_action,INK,DIM if _blocked and not confirm else MINT)
	var hint := "D-pad   Tabs and kits" if pad else "← →   Tabs      ↑ ↓   Browse"
	if choices:
		hint+="      %d / %d" % [cursor+1,choices.size()]
	_line(Rect2(94,1014,1734,64),notice if notice else hint,GOLD if notice else DIM,22)
