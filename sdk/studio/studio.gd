extends Control
## Creator Studio owns the workspace. Only the shared SDK admits projects.
const Starter := preload("res://studio_starter.gd")
const Actor := preload("res://sdk_actor.gd")
const Stage := preload("res://studio_stage.gd")
const PENDING := "Editing   /   Local draft pending"
const ROLES := ["player", "enemy", "boss"]
const CityMap := preload("res://studio_map.gd")
const City := preload("res://sdk_city.gd")
const UI := preload("res://studio_ui.gd")
const Document := preload("res://studio_document.gd")
const Kit := preload("res://sdk_kit.gd")

var doc := Document.new()
var page: BoxContainer
var heading: Label
var undo_button: Button
var redo_button: Button
var play_button: Button
var export_button: Button
var status: Label
var digest: Label
var issue: Button
var fields := {}
var selected := 0
var picker: FileDialog
var confirm: ConfirmationDialog
var autosave: Timer
var pending := Callable()
var task := ""
var editing := false
var checked := {}
var city_map: CityMap
var index_picker: OptionButton
var role_summary: Label
var preview_info: Label
var legend: Label
var seed: LineEdit
var views := {}
var layer_buttons := {}
var issue_field: Control
var dependencies: Label
var clear_pins: Button
var pin: Button
var running := {}
var watch: Timer
var stage: Stage
var part_budget: Label
var socket: OptionButton
var socket_info: Label
var rights: CheckBox
var remove_part: Button


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == "--sdk":
		if args.size()==3 and args[1]=="probe":
			await _probe(args[2])
			return
		preload("res://sdk_cli.gd").execute(get_tree(), args)
		return
	picker = FileDialog.new()
	confirm = ConfirmationDialog.new()
	autosave = Timer.new()
	watch = Timer.new()
	theme = UI.skin()
	var bg := ColorRect.new()
	bg.color = UI.INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker.name = "ChooseFile"
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_selected.connect(_file)
	add_child(picker)
	var documents := OS.get_environment("USERPROFILE").path_join("Documents")
	picker.current_dir = documents if DirAccess.dir_exists_absolute(documents) else OS.get_user_data_dir()
	confirm.title = "Change project?"
	confirm.dialog_text = "This draft has unsaved edits. Save a copy first to keep both projects."
	confirm.ok_button_text = "Continue without saving"
	confirm.confirmed.connect(func(): pending.call())
	add_child(confirm)
	autosave.one_shot = true
	autosave.wait_time = 0.5
	autosave.timeout.connect(_checkpoint)
	add_child(autosave)
	watch.wait_time = 0.75
	watch.timeout.connect(_poll_game)
	add_child(watch)
	var kind := _arg(args, "--studio")
	if kind in Kit.NAMES:
		doc.seed = _arg(args, "--seed", doc.seed)
		doc.mode = "standard" if _arg(args, "--mode") == "standard" else "quick"
		_new(kind)
		if city_map and args.has("--detail"):
			_view("Detail")
		if stage:
			stage.configure(_arg(args, "--motion"), args.has("--tactical"), args.has("--distant"))
	else:
		_home()


func _arg(args: PackedStringArray, flag: String, fallback := "") -> String:
	var index := args.find(flag)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback


func _input(event: InputEvent) -> void:
	if not picker or not event is InputEventKey or not event.pressed or event.echo or picker.visible or confirm.visible:
		return
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_O:
				_browse("open")
			KEY_N:
				_home()
			KEY_S:
				if not editing:
					return
				if event.shift_pressed:
					_browse("save")
				else:
					_save()
			KEY_Z, KEY_Y:
				if not editing or get_viewport().gui_get_focus_owner() == seed:
					return
				_step(event.keycode == KEY_Y or event.shift_pressed)
			KEY_E:
				if not editing:
					return
				if export_button.disabled:
					_validate()
				else:
					_browse("pack")
			_:
				return
	elif event.keycode == KEY_F5 and editing:
		_playtest()
	elif event.keycode == KEY_F6 and editing:
		_validate()
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and autosave and not autosave.is_stopped():
		_checkpoint()


func _layout(pad: int) -> void:
	if page:
		remove_child(page)
		page.queue_free()
	page = UI.box(self, true, 14)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, pad)


func _home() -> void:
	if not autosave.is_stopped():
		_checkpoint()
	editing = false
	_layout(38)
	var toolbar := UI.box(page, false)
	UI.label(toolbar, "USS   /   Creator Studio", 24, UI.FOAM)
	UI.spring(toolbar)
	UI.label(toolbar, "OFFLINE    ·    SDK 0.1    ", 15, UI.MIST)
	if doc.project:
		UI.button(toolbar, "Resume", "Back to project", _workspace)
	UI.button(toolbar, "Open", "Open project or kit…", _browse.bind("open"), true)
	UI.label(page, "Start with a template", 38)
	var body := UI.box(page, false, 22, true)
	var cards := GridContainer.new()
	cards.columns = 3
	cards.add_theme_constant_override("h_separation", 14)
	cards.add_theme_constant_override("v_separation", 14)
	UI.attach(body, cards, "Starters", true)
	for kind in ["harbor", "compact", "standard", "player", "enemy", "boss"]:
		var card := Starter.new(kind)
		UI.attach(cards, card, "New" + kind.capitalize(), true)
		card.pressed.connect(_switch.bind(_new.bind(kind)))
		if kind == "harbor":
			card.grab_focus()
	var side := UI.scroll(body, 342)
	var saved := doc.recovery()
	if saved.ok:
		UI.label(side, "LAST LOCAL DRAFT", 15, UI.FOAM)
		var recover := UI.button(side, "Recover", "Recover   /   " + saved.project.manifest.name.left(40), _switch.bind(_recover))
		recover.clip_text = true
		recover.tooltip_text = saved.project.manifest.name.left(40)
	var files := doc.recent()
	if files:
		UI.label(side, "RECENT FILES", 15, UI.FOAM)
		for i in files.size():
			var file: String = files[i]
			var recent := UI.button(side, "Recent%d" % i, file.get_file().left(72), _switch.bind(_open.bind(file)))
			recent.clip_text = true
			recent.tooltip_text = file
	UI.label(side, "FIRST PROJECT", 15, UI.FOAM)
	UI.label(side, "1   Choose a city or a character. Give it a unique ID and credit your sources.", 17, UI.PAPER, true)
	UI.label(side, "2   Edit the layout or appearance. Select a warning to find a broken field.", 17, UI.PAPER, true)
	UI.label(side, "3   Playtest, then export a kit. Open Content in the game to install it.", 17, UI.PAPER, true)
	UI.label(side, "Save a project to keep editing later. Local drafts stay on this computer.", 16, UI.MIST, true)
	if not files and not saved.ok:
		UI.label(side, "FILE TYPES", 15, UI.FOAM)
		UI.label(side, "Project   /   .json", 17, UI.PAPER)
		UI.label(side, "Save a work in progress, including changes that need repair.", 16, UI.MIST, true)
		UI.label(side, "Game kit   /   .usskit", 17, UI.PAPER)
		UI.label(side, "Export a validated version to play. Keep prior versions for replays.", 16, UI.MIST, true)
	status = UI.truncate_label(page, "Status", 16, UI.MIST)
	_notice("Ctrl+O   Open      /      Ctrl+S   Save      /      F6   Validate      /      F5   Playtest      /      Ctrl+E   Export")


func _switch(action: Callable) -> void:
	if not doc.dirty():
		action.call()
		return
	pending = action
	confirm.popup_centered()


func _new(kind: String) -> void:
	doc.start(kind)
	_enter()


func _recover() -> void:
	var result := doc.recover()
	if result.ok:
		_enter()
		if result.get("fallback", false):
			_notice("The latest draft is unreadable. Recovered the previous draft. Save a copy to keep it.", true)
		else:
			_notice("Draft recovered. Save a copy to keep it.")
	else:
		_notice(Kit.diagnostic(result), true)


func _open(file: String) -> void:
	var result := doc.open(file)
	if result.ok:
		_enter()
		_notice("Opened  " + file.get_file() + ("   /   Editing a copy" if not doc.path else ""))
	else:
		_notice(Kit.diagnostic(result), true)


func _enter() -> void:
	autosave.stop()
	selected = 0
	_workspace()


func _workspace() -> void:
	editing = true
	_layout(20)
	fields.clear()
	var toolbar := UI.box(UI.panel(page, 12), false)
	UI.label(toolbar, "USS   /   Studio", 22, UI.FOAM)
	UI.button(toolbar, "Templates", "Templates", _home)
	UI.button(toolbar, "Open", "Open…", _browse.bind("open"))
	UI.button(toolbar, "Save", "Save", _save)
	UI.button(toolbar, "SaveAs", "Save as…", _browse.bind("save"))
	UI.spring(toolbar)
	undo_button = UI.button(toolbar, "Undo", "Undo", _step.bind(false))
	redo_button = UI.button(toolbar, "Redo", "Redo", _step.bind(true))
	UI.button(toolbar, "Validate", "Validate", _validate)
	play_button = UI.button(toolbar, "Playtest", "Playtest", _playtest)
	play_button.tooltip_text = "Test without installing this kit. Required companion kits must be installed in the game."
	export_button = UI.button(toolbar, "Export", "Export kit…", _browse.bind("pack"), true)
	var body := UI.box(page, false, 14, true)
	_metadata(UI.scroll(body, 320))
	var center := UI.box(body, true, 10, true)
	var title := UI.box(center, false)
	heading = UI.truncate_label(title, "ProjectTitle", 25)
	UI.label(title, "Seed", 16, UI.MIST)
	seed = LineEdit.new()
	seed.max_length = 21
	seed.text = doc.seed
	seed.custom_minimum_size.x = 170
	seed.accessibility_name = "Preview and playtest seed"
	seed.text_changed.connect(func(value):
		doc.seed = value
		_refresh())
	UI.attach(title, seed, "Seed")
	var modes := UI.option(title, "Mode", "Preview and playtest mode", ["Quick", "Standard"], func(i):
		doc.mode = ["quick","standard"][i]
		_refresh())
	modes.custom_minimum_size.x = 135
	modes.select(0 if doc.mode == "quick" else 1)
	var inspector := UI.scroll(body, 328)
	stage = null
	city_map = null
	if doc.project.manifest.type == "city":
		_city_workspace(center, inspector)
	else:
		_actor_workspace(center, inspector)
	issue = UI.button(page, "Issue", "", _jump)
	issue.alignment = HORIZONTAL_ALIGNMENT_LEFT
	issue.clip_text = true
	status = UI.truncate_label(page, "Status", 16, UI.MIST)
	_notice(PENDING if not autosave.is_stopped() else "Ctrl+Z   Undo      /      Ctrl+Y   Redo      /      Ctrl+S   Save project      /      F6   Validate      /      F5   Playtest")
	_sync()


func _metadata(left: Control) -> void:
	UI.label(left, "PACKAGE", 15, UI.FOAM)
	_text(left, "Title", "Name", "manifest.name", 40)
	_text(left, "PackageID", "ID   /   e.g. mydistrict.harbor", "manifest.id", 83)
	_text(left, "Version", "Version", "manifest.version", 14)
	_text(left, "Author", "Creator", "manifest.author", 40)
	_pick(left, "License", "Rights", "manifest.license", ["original", "licensed"])
	_text(left, "Source", "Source or attribution", "manifest.source", 96)
	fields["manifest.source"].add_theme_font_size_override("font_size", 15)
	UI.label(left, "Private   /   SDK 0.1   /   Rules 001", 15, UI.MIST)
	digest = UI.label(left, "", 15, UI.FOAM, true)
	var pins := UI.box(left, false)
	pin = UI.button(pins, "Pin", "Pin companion…", _browse.bind("pin"))
	clear_pins = UI.button(pins, "ClearPins", "Clear", _clear_pins)
	dependencies = UI.label(left, "", 15, UI.MIST, true)
	dependencies.name = "Dependencies"


func _text(parent: Control, key: String, title: String, path: String, limit: int) -> void:
	var field := UI.line(parent, key, title, limit, _edit.bind(path, true))
	field.focus_exited.connect(doc.end_typing)
	fields[path] = field


func _pick(parent: Control, key: String, title: String, path: String, options: Array) -> void:
	UI.label(parent, title, 15, UI.MIST)
	var labels := options.map(func(item): return str(item).capitalize() if item is String else ("Seeded" if item == 0 and path in ["district.cover", "district.spawn"] else str(item)))
	var pick := UI.option(parent, key, title, labels, func(i): _edit(options[i], path))
	pick.set_meta("values", options)
	fields[path] = pick


func _record(path: String) -> Dictionary:
	if path.begins_with("district."):
		return doc.project.declaration.districts[selected]
	return doc.project[path.get_slice(".", 0)]


func _edit(value: Variant, path: String, typing := false) -> void:
	doc.edit(_record(path), path.get_slice(".", 1), value, path if typing else "")
	_changed()


func _step(forward: bool) -> void:
	if not doc.can_step(forward):
		return
	var before: Array = doc.project.declaration.get("districts", [])
	doc.step(forward)
	if city_map:
		var changed := []
		for i in before.size():
			if before[i] != doc.project.declaration.districts[i]:
				changed.append(i)
		if changed.size() == 1:
			selected = changed[0]
	_changed(true)


func _changed(sync := false) -> void:
	autosave.start()
	_notice(PENDING)
	if stage and stage.role != doc.project.declaration.role:
		_workspace()
	elif sync:
		_sync()
	else:
		_refresh()


func _checkpoint() -> void:
	autosave.stop()
	if doc.checkpoint():
		if status.text == PENDING:
			_notice("Draft saved locally   /   " + ("Unsaved changes" if doc.dirty() else "Up to date"))
	else:
		_notice("Draft could not be saved. Choose Save as to keep your changes.", true)


func _sync() -> void:
	for path in fields:
		var field: Control = fields[path]
		var value: Variant = _record(path)[path.get_slice(".", 1)]
		if field is LineEdit:
			field.max_length = maxi(field.max_length, value.length())
			field.text = value
		else:
			field.select(field.get_meta("values").find(value))
	_refresh()


func _refresh() -> void:
	heading.text = doc.project.manifest.name
	undo_button.disabled = not doc.can_step(false)
	redo_button.disabled = not doc.can_step(true)
	checked = doc.check()
	export_button.disabled = not checked.ok
	play_button.disabled = not checked.ok or not running.is_empty()
	play_button.text = "Testing…" if running else "Playtest"
	issue.disabled = checked.ok
	var text := "Ready   /   Valid package" if checked.ok else "Fix   /   " + Kit.diagnostic(checked)
	if checked.ok and checked.has("unverified"):
		text = "Package format valid   /   The game must check installed companions."
		if checked.unverified:
			text += " Re-select pinned files to check their slots."
	issue.text = text
	issue.tooltip_text = text
	issue.add_theme_color_override("font_disabled_color", UI.GOLD if checked.has("unverified") else UI.FOAM)
	issue.add_theme_color_override("font_color", UI.FAULT)
	digest.text = "SHA-256   " + checked.sha256.left(16) + "…" if checked.ok else "Export paused"
	digest.tooltip_text = checked.get("sha256", "")
	var pins: Array = doc.project.manifest.dependencies
	pin.disabled = pins.size() >= 3 and not checked.get("unverified", false)
	clear_pins.disabled = pins.is_empty()
	var titles := []
	for p in pins.slice(0, 3):
		titles.append("%s   v%s   /   %s…" % [p.id, p.version, p.sha256.left(12)])
	dependencies.text = "No companion kits required." if pins.is_empty() else "\n".join(titles) + "\nInstall these in the game first."
	dependencies.tooltip_text = JSON.stringify(pins.slice(0, 3), "  ")
	if city_map:
		_render_map()
	else:
		_render_actor()
	_mark_issue()


func _validate() -> void:
	_refresh()
	if not checked.ok:
		_jump()
	else:
		_notice("Valid package format. Playtest checks installed companions." if checked.has("unverified") else "Validated for export and local playtest.")


func _jump() -> void:
	if checked.ok:
		return
	var index := _problem()
	if index >= 0 and index != selected:
		_select(index)
	if is_instance_valid(issue_field):
		issue_field.grab_focus()


func _notice(message: String, fault := false) -> void:
	status.text = message
	status.tooltip_text = message
	status.add_theme_color_override("font_color", UI.FAULT if fault else UI.MIST)


func _save() -> void:
	if doc.path:
		_save_to(doc.path)
	else:
		_browse("save")


func _save_to(file: String) -> void:
	var result := doc.save(file)
	_notice("Saved  " + file if result.ok else Kit.diagnostic(result), not result.ok)


func _browse(action: String) -> void:
	task = action
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE if action in ["save", "pack"] else FileDialog.FILE_MODE_OPEN_FILE
	picker.clear_filters()
	picker.current_file = ""
	picker.title = {"save":"Save editable project", "pack":"Export a kit", "open":"Open a project or package"}.get(action, "")
	if action == "open":
		picker.add_filter("*.json,*.usskit", "Projects and kits")
	if action == "save":
		picker.add_filter("*.json", "Studio projects")
	if action == "glb":
		picker.title = "Import a rigid courier accessory"
		picker.add_filter("*.glb", "Rigid mesh")
	if action == "pin":
		picker.title = "Pin a companion from a local kit"
	if action in ["pack", "pin"]:
		picker.add_filter("*.usskit", "Creator kits")
	if action in ["save", "pack"]:
		var m: Dictionary = doc.project.manifest
		var base: String = m.id if Kit.Wire.valid_id(m.id) else "studio"
		picker.current_file = base + ("-" + m.version + ".usskit" if action == "pack" else ".json")
	picker.popup_centered_ratio(0.75)


func _file(file: String) -> void:
	match task:
		"open":
			_switch(_open.bind(file))
		"glb":
			_import_part(file)
		"pin":
			var attached := doc.pin(file)
			if attached.ok and not attached.get("unchanged", false):
				_changed()
			else:
				_refresh()
				_notice("Companion identity checked. The game checks installed versions." if attached.ok else Kit.diagnostic(attached), not attached.ok)
		"save":
			_save_to(file)
		"pack":
			var result := doc.pack(file)
			_notice("Exported  " + file if result.ok else Kit.diagnostic(result), not result.ok)


func _city_workspace(center: Control, inspector: Control) -> void:
	var row := UI.box(center, false, 6)
	views.clear()
	for view in ["Route", "Grid", "Detail"]:
		var button := UI.button(row, view, view, _view.bind(view))
		button.toggle_mode = true
		views[view] = button
	UI.spring(row)
	UI.button(row, "Rotate", "Rotate city", _transform_city.bind(true))
	UI.button(row, "Mirror", "Mirror", _transform_city.bind(false))
	city_map = CityMap.new()
	city_map.district_picked.connect(_select)
	city_map.placement_requested.connect(_move)
	UI.attach(UI.panel(center, 1, UI.WELL, true), city_map, "CityMap", true)
	layer_buttons.clear()
	var toggles := UI.box(center, false, 6)
	for layer in city_map.layers:
		var toggle := UI.button(toggles, "Show" + layer, layer, _toggle.bind(layer))
		layer_buttons[layer] = toggle
		toggle.toggle_mode = true
		toggle.set_pressed_no_signal(true)
		toggle.size_flags_horizontal = UI.FILL
	legend = UI.label(center, "", 15, UI.MIST, true)
	preview_info = UI.truncate_label(center, "PreviewInfo", 15, UI.FOAM)
	_view("Route")
	UI.label(inspector, "DISTRICT", 15, UI.FOAM)
	index_picker = UI.option(inspector, "District", "Select a district", range(7), _select)
	_text(inspector, "DistrictName", "District name", "district.name", 24)
	var position_row := UI.box(inspector, false)
	_pick(UI.box(position_row, true, 7, true), "GridX", "Grid X", "district.x", range(-4, 5))
	_pick(UI.box(position_row, true, 7, true), "GridZ", "Grid Z", "district.z", range(-4, 5))
	_pick(UI.box(position_row, true, 7, true), "Height", "Height (m)", "district.height", range(5))
	var style := UI.box(inspector, false)
	_pick(UI.box(style, true, 7, true), "Facade", "Facade", "district.facade", ["brick", "glass", "steel"])
	_pick(UI.box(style, true, 7, true), "Atmosphere", "City palette", "declaration.theme", ["slate", "harbor", "moss"])
	UI.label(inspector, "PLACEMENT   /   METRES", 15, UI.FOAM)
	var offsets := UI.box(inspector, false)
	for key in ["cover", "spawn", "camera", "relay"]:
		if key == "camera":
			offsets = UI.box(inspector, false)
		var title: String = key.capitalize()
		_pick(UI.box(offsets, true, 7, true), title, title + (" X" if key in ["cover","spawn"] else " Z"), "district." + key, City.OPTIONS[key])
	UI.label(inspector, "ROLES HERE", 15, UI.FOAM)
	role_summary = UI.label(inspector, "", 16, UI.PAPER, true)
	role_summary.name = "RoleSummary"


func _view(mode: String) -> void:
	for key in views:
		views[key].set_pressed_no_signal(mode == key)
	for layer in layer_buttons:
		layer_buttons[layer].disabled = mode == "Grid" and layer != "Ramps"
	city_map.mode = mode
	city_map.mouse_default_cursor_shape = CURSOR_ARROW if mode == "Detail" else CURSOR_POINTING_HAND
	city_map.queue_redraw()
	legend.text = {
		"Route":"Select a district. Hover over a ramp to see its gate. Use Grid to move a district.",
		"Grid":"Select a number, then click an empty cell to move it. Each cell is 64 m. Join ramps edge to edge.",
		"Detail":"Triangle   Camera     /     Ring   Relay     /     +   Spawn     /     Diamond   Objective     /     Block   Cover"
	}[mode]


func _toggle(layer: String) -> void:
	city_map.layers[layer] = not city_map.layers[layer]
	city_map.queue_redraw()


func _select(index: int) -> void:
	selected = index
	doc.end_typing()
	_sync()


func _move(cell: Vector2i) -> void:
	var pads: Array = doc.project.declaration.districts.duplicate(true)
	pads[selected].x = cell.x
	pads[selected].z = cell.y
	doc.edit(doc.project.declaration, "districts", pads)
	_changed(true)


func _transform_city(rotate: bool) -> void:
	var pads: Array = doc.project.declaration.districts.duplicate(true)
	for d in pads:
		var x: int = d.x
		d.x = -d.z if rotate else -x
		if rotate:
			d.z = x
	doc.edit(doc.project.declaration, "districts", pads)
	_changed(true)


func _problem() -> int:
	if checked.ok or not checked.error.path.begins_with("declaration.districts["):
		return -1
	return clampi(checked.error.path.get_slice("[", 1).get_slice("]", 0).to_int(), 0, 6)


func _mark_issue() -> void:
	if is_instance_valid(issue_field):
		issue_field.remove_theme_stylebox_override("normal")
	issue_field = null
	if checked.ok:
		return
	var path: String = checked.error.path
	if _problem() >= 0:
		path = "district." + path.get_slice("].", 1)
		if _problem() != selected:
			issue_field = index_picker
		elif path == "district.":
			issue_field = fields["district.x"]
	if path == "manifest.dependencies":
		issue_field = clear_pins
	if not issue_field:
		issue_field = seed if path == "request.seed" else fields.get(path)
	if issue_field:
		issue_field.add_theme_stylebox_override("normal", UI.plate(UI.WELL, UI.FAULT, 2, 9))


func _render_map() -> void:
	var city: Dictionary = doc.project.declaration
	for i in city.districts.size():
		index_picker.set_item_text(i, "%02d   %s" % [i + 1, city.districts[i].name.left(24)])
	index_picker.select(selected)
	var recipe: Dictionary = checked.get("recipe", {})
	city_map.present(city, recipe, selected, _problem())
	if not recipe:
		preview_info.text = "Preview paused   /   Select the issue below to fix it."
		role_summary.text = "This placement is a draft. Validate it to see routes and objectives."
		return
	var pad: Dictionary = recipe.surfaces[selected]
	var roles := []
	for p in recipe.slots:
		if p.surface == pad.id:
			var title: String = "Extraction" if p.kind == "phoenixSteps" else p.kind.capitalize()
			roles.append(title + ("   /   %ds hold" % int(p.holdTicks / 60.0) if p.has("holdTicks") else ""))
	role_summary.text = "\n".join(roles)
	preview_info.text = "%s   /   Seed %s   /   %d ramps   /   %d sockets   /   %d spawns" % [doc.mode.capitalize(), doc.seed, recipe.links.size(), recipe.sockets.size(), recipe.spawns.size()]
	preview_info.tooltip_text = "Recipe SHA-256   " + checked.recipeDigest


func _clear_pins() -> void:
	doc.edit(doc.project.manifest, "dependencies", [])
	_changed()


func _playtest() -> void:
	if running:
		return
	var result := doc.playtest()
	if not result.ok:
		_notice(Kit.diagnostic(result), true)
		return
	running = result
	watch.start()
	_refresh()
	_notice("Playtest started   /   Close the game to return. This run does not save history.")


# Headless smoke test uses the same application path, cook and return ticket as F5.
func _probe(kind: String):
	if kind not in Kit.NAMES:
		get_tree().quit(2)
		return
	doc.start(kind)
	var test := doc.playtest(true)
	if not test.ok:
		print("FAIL ",Kit.diagnostic(test))
		get_tree().quit(2)
		return
	var deadline := Time.get_ticks_msec()+45000
	while OS.is_process_running(test.pid) and Time.get_ticks_msec()<deadline:
		await get_tree().create_timer(0.2).timeout
	var message := doc.result_for(test)
	if FileAccess.get_sha256(test.file)==test.hash:
		DirAccess.remove_absolute(test.file)
	var ok := message.begins_with("Abandoned") and "12 ticks" in message
	print("USS_SDK ",JSON.stringify({"ok":ok,"outcome":message}))
	get_tree().quit(0 if ok else 3)


func _poll_game() -> void:
	if OS.is_process_running(running.pid):
		return
	watch.stop()
	var code := OS.get_process_exit_code(running.pid)
	if FileAccess.get_sha256(running.file) == running.hash:
		DirAccess.remove_absolute(running.file)
	var result := doc.result_for(running)
	running.clear()
	if editing:
		_refresh()
	if result:
		_notice("Playtest   /   "+result,result.begins_with("Rejected"))
	else:
		_notice("Playtest closed without a report (exit %d). Check the kit and companion versions." % code,true)


func _actor_workspace(center: Control, inspector: Control) -> void:
	var decl: Dictionary = doc.project.declaration
	stage = Stage.new()
	UI.attach(center, stage, "Preview", true)
	stage.build(decl)
	UI.label(inspector, "CHARACTER", 15, UI.FOAM)
	var role := UI.option(inspector, "Role", "Character role",
		["Player   /   Courier", "Enemy   /   Vendor", "Boss   /   Moderate"], _role)
	role.select(ROLES.find(decl.role))
	role.tooltip_text = "Changing role resets the rig and removes the attachment. Undo restores it."
	var looks := UI.box(inspector, false)
	_pick(UI.box(looks, true, 7, true), "Palette", "Palette", "declaration.palette", ["slate", "harbor", "moss"])
	_pick(UI.box(looks, true, 7, true), "Shape", "Shape", "declaration.shape", ["standard", "pilot", "guard"])
	UI.label(inspector, "RIG   /   " + decl.rig, 15, UI.FOAM)
	var notes := {
		"player":"17 bones   /   7 motions\nGround at 0 m. Choose one socket for a rigid accessory.",
		"enemy":"Instanced Vendor   /   5 event poses\nFixed rig and scale. No additional meshes.",
		"boss":"Moderate   /   5 event poses\nFixed rig and scale. No additional meshes."
	}
	var rig := UI.label(inspector, notes[decl.role], 16, UI.PAPER, true)
	rig.name = "Rig"
	if decl.role == "enemy":
		var horde := preload("res://horde_mesh.gd")
		UI.label(inspector, "LEVEL OF DETAIL", 15, UI.FOAM)
		UI.label(inspector, "The distant mesh drops extra trim beyond %d m on High or %d m on Performance, measured to the nearest edge of the group." % [horde.DETAIL_HIGH, horde.DETAIL_PERFORMANCE], 16, UI.MIST, true)
	if decl.role != "player":
		UI.label(inspector, "CUE CHECK", 15, UI.FOAM)
		UI.label(inspector, "Inspect warning, attack and recovery at gameplay scale. The slider samples each action. Playtest to check timing against the encounter.", 16, UI.MIST, true)
		return
	UI.label(inspector, "RIGID PART   /   GLB", 15, UI.FOAM)
	socket = UI.option(inspector, "Socket", "Accessory socket", Actor.bones(), _remap_bone)
	socket_info = UI.label(inspector, "", 15, UI.MIST, true)
	part_budget = UI.label(inspector, "", 16, UI.PAPER, true)
	part_budget.name = "PartBudget"
	rights = CheckBox.new()
	rights.text = "I have rights to this GLB"
	UI.attach(inspector, rights, "RightsConfirmed")
	var row := UI.box(inspector, false)
	UI.button(row, "ImportPart", "Import GLB…", _browse_part)
	remove_part = UI.button(row, "RemovePart", "Remove", _remove_part)
	UI.label(inspector, "Credit the source and creator in Package. Import replaces the current part. Keep the original file.", 15, UI.MIST, true)


func _role(index: int) -> void:
	var decl: Dictionary = doc.project.declaration
	if ROLES[index] == decl.role:
		return
	var replacement := Actor.template(ROLES[index])
	replacement.palette = decl.palette
	replacement.shape = decl.shape
	doc.edit(doc.project, "declaration", replacement)
	_changed(true)


func _render_actor() -> void:
	var decl: Dictionary = doc.project.declaration
	stage.present(decl)
	if decl.role != "player":
		return
	var status_part := Actor.check(decl)
	var detail := "No part attached"
	remove_part.disabled = decl.parts.is_empty()
	if not decl.parts.is_empty():
		var part: Dictionary = decl.parts[0]
		socket.select(Actor.bones().find(part.bone))
		detail = "%d / 384 vertices   /   %d / 128 triangles\nSHA-256   %s…" % [int(part.vertices.size() / 3.0), status_part.triangles, part.sha256.left(14)]
		part_budget.tooltip_text = part.sha256
	else:
		detail += "\n256 KiB   /   128 triangles max."
		part_budget.tooltip_text = ""
	part_budget.text = detail
	var limits: Array = Actor.SOCKETS[socket.text]
	socket_info.text = "Socket bounds in mm\nX %s   Y %s   Z %s" % [limits[0], limits[1], limits[2]]


func _remap_bone(index: int) -> void:
	var parts: Array = doc.project.declaration.parts.duplicate(true)
	if parts.is_empty():
		_render_actor()
		return
	parts[0].bone = Actor.bones()[index]
	var decl: Dictionary = doc.project.declaration.duplicate()
	decl.parts = parts
	var result := Actor.check(decl)
	if not result.ok:
		_render_actor()
		_notice(Kit.diagnostic(result), true)
		return
	doc.edit(doc.project.declaration, "parts", parts)
	_changed()


func _browse_part() -> void:
	var m: Dictionary = doc.project.manifest
	if not rights.button_pressed:
		rights.grab_focus()
		_notice("Confirm you have rights to the GLB before importing it.", true)
		return
	if not m.source.strip_edges() or m.source.begins_with("Creator Studio "):
		fields["manifest.source"].grab_focus()
		_notice("Enter your accessory source and credit information in Package.", true)
		return
	_browse("glb")


func _import_part(file: String) -> void:
	rights.button_pressed = false
	var cooked := Actor.cook_glb(file, socket.text)
	if not cooked.ok:
		_notice(Kit.diagnostic(cooked), true)
		return
	doc.edit(doc.project.declaration, "parts", cooked.parts)
	_changed()


func _remove_part() -> void:
	doc.edit(doc.project.declaration, "parts", [])
	_changed()
