extends SceneTree
## SDK-P4. Run against a fresh, isolated profile in the staged Studio project.

const Kit := preload("res://sdk_kit.gd")

var app: Control
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
		printerr("FAIL  " + description)
	else:
		print("PASS  " + description)


func _ui(key: String) -> Control:
	return app.find_child(key, true, false) as Control


func _press(key: String) -> void:
	var button := _ui(key) as BaseButton
	if not button or button.disabled or not button.is_visible_in_tree():
		_expect(false, "Available button " + key)
		return
	button.pressed.emit()


func _type(key: String, value: String) -> void:
	var edit := _ui(key) as LineEdit
	edit.grab_focus()
	edit.text = value
	edit.text_changed.emit(value)
	edit.release_focus()


func _file(action: String, path: String) -> void:
	_press(action)
	var dialog := app.find_child("ChooseFile", true, false) as FileDialog
	if not dialog or not dialog.visible:
		_expect(false, action + " opens a file picker")
		return
	dialog.hide()
	dialog.file_selected.emit(ProjectSettings.globalize_path(path))


func _choose(key: String, index: int) -> void:
	var option := _ui(key) as OptionButton
	option.select(index)
	option.item_selected.emit(index)


func _shortcut(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.ctrl_pressed = true
	event.pressed = true
	root.push_input(event, true)


func _run() -> void:
	var scene := load("res://studio.tscn") as PackedScene
	if not scene:
		_expect(false, "Creator Studio starts")
		quit(1)
		return
	app = scene.instantiate()
	root.add_child(app)
	await process_frame
	_press("NewHarbor")
	await process_frame
	var field := _ui("DistrictName") as LineEdit
	if not field:
		_expect(false, "New city opens the district inspector")
		quit(1)
		return
	var start := field.text
	_type("DistrictName", "East Wharf")
	_press("Undo")
	_expect(_ui("DistrictName").text == start, "Undo restores the original district")
	_press("Redo")
	_expect(_ui("DistrictName").text == "East Wharf", "Redo restores a renamed district")
	_file("SaveAs", "user://Studio Δ.json")
	var draft := Kit.load_project("user://Studio Δ.json")
	_expect(draft.ok and draft.project.declaration.districts[0].name == "East Wharf", "An editable city survives a save with spaces and Unicode")
	if not draft.ok:
		quit(1)
		return
	_type("DistrictName", "")
	_press("Validate")
	_expect(_ui("Export").disabled and _ui("Playtest").disabled, "Invalid project cannot be exported or played")
	_press("Issue")
	_expect(_ui("DistrictName").has_focus(), "The issue takes the creator to the broken field")
	_press("Undo")
	_type("PackageID", "art.east-wharf")
	_type("Version", "1.1.0")
	_type("Author", "Test Artist")
	_type("Source", "Original test study")
	_file("Export", "user://Studio Δ.usskit")
	var kit := Kit.read("user://Studio Δ.usskit")
	_expect(kit.ok and kit.project.manifest.id == "art.east-wharf" and kit.project.manifest.version == "1.1.0" and kit.project.manifest.author == "Test Artist" and kit.project.manifest.source == "Original test study", "A packaged project passes the game reader with creator credit")
	_press("Save")
	_file("Open", "user://Studio Δ.json")
	_expect(_ui("DistrictName").text == "East Wharf" and _ui("PackageID").text == "art.east-wharf", "Saved metadata can be edited after reopening")
	_file("Open", "user://missing.usskit")
	_expect(_ui("DistrictName").text == "East Wharf", "A missing file does not replace the editor")
	_type("DistrictName", "West Pier")
	await create_timer(0.9).timeout
	app.free()
	app = scene.instantiate()
	root.add_child(app)
	await process_frame
	_press("Recover")
	_expect(_ui("DistrictName").text == "West Pier", "Restart can recover the autosave")
	_expect(Kit.load_project("user://Studio Δ.json").project.declaration.districts[0].name == "East Wharf", "Autosave leaves a named project untouched")
	_expect(_ui("CityMap") != null and _ui("Seed") != null, "City preview has a map and seed controls")
	if not _ui("CityMap"):
		quit(1)
		return
	_type("Seed", "021")
	_expect(_ui("Playtest").disabled and "seed" in _ui("Issue").text, "Invalid seeds stop the preview with a repair hint")
	_type("Seed", "117")
	_choose("Mode", 1)
	_choose("District", 6)
	_expect("Extraction" in _ui("RoleSummary").text, "Inspecting the final district shows its extraction role")
	_press("Grid")
	await process_frame
	var map := _ui("CityMap")
	var event := InputEventMouseButton.new()
	event.position = map.size / 2 + Vector2(3, 0) * minf(map.size.x, map.size.y) / 9
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	map.gui_input.emit(event)
	_expect(_ui("GridX").text == "3" and _ui("GridZ").text == "0", "A map click moves an entire district by one edit")
	_choose("Cover", 4)
	_choose("Spawn", 0)
	_choose("Facade", 1)
	_choose("Camera", 1)
	_choose("Relay", 2)
	_choose("Height", 3)
	_choose("Atmosphere", 2)
	_choose("GridX", 8)
	_expect(_ui("Export").disabled and "link" in _ui("Issue").text, "A broken ramp blocks export and identifies the districts")
	_press("Undo")
	_press("Detail")
	_expect(not _ui("Export").disabled and "117" in _ui("PreviewInfo").text, "Undo restores the selected seed preview")
	_file("Export", "user://Remapped.usskit")
	var changed := Kit.read("user://Remapped.usskit")
	if changed.ok:
		var d: Dictionary = changed.project.declaration.districts[6]
		_expect(d.x == 3 and d.z == 0 and d.height == 3 and d.cover == 13 and d.spawn == -8 and d.camera == -13 and d.relay == 7 and d.facade == "glass" and changed.project.declaration.theme == "moss", "All edited district properties reach the compatible package")
	else:
		_expect(false, Kit.diagnostic(changed))
	_expect(_ui("Pin") != null, "Creator can attach a companion package")
	if not _ui("Pin"):
		quit(1)
		return
	var player := Kit.template("player")
	var companion := Kit.pack(player, "user://companion.usskit")
	_file("Pin", "user://companion.usskit")
	_expect(companion.ok and player.manifest.id in _ui("Dependencies").text, "The dependency list displays the exact companion")
	var other := Kit.template("player")
	other.manifest.id = "art.second-player"
	_expect(Kit.pack(other, "user://other.usskit").ok, "Second player has a distinct valid ID")
	_file("Pin", "user://other.usskit")
	_expect("player" in _ui("Status").text and other.manifest.id not in _ui("Dependencies").text, "Two player slots are refused even with different IDs")
	_file("Pin", "user://Remapped.usskit")
	_file("Export", "user://Pair.usskit")
	var pair := Kit.read("user://Pair.usskit")
	_expect(pair.ok and pair.project.manifest.dependencies == [Kit.pin(player)], "A matching slot is refused and the valid pin survives export")
	_press("ClearPins")
	_expect(player.manifest.id not in _ui("Dependencies").text, "The companion can be detached")
	_press("Undo")
	_expect(player.manifest.id in _ui("Dependencies").text, "Undo restores companion pins")
	if not FileAccess.file_exists(OS.get_executable_path().get_base_dir().path_join("CivicPulse.exe")):
		_press("Playtest")
		_expect("CivicPulse.exe" in _ui("Status").text, "Missing playtest executable is reported")
	_file("SaveAs", "user://Remapped.json")
	app.free()
	app = scene.instantiate()
	root.add_child(app)
	await process_frame
	_file("Open", "user://Remapped.json")
	_press("Validate")
	_expect("installed" in _ui("Issue").text and "installed" in _ui("Status").text, "A saved project distinguishes package checks from installed availability")
	_file("Pin", "user://other.usskit")
	_expect(other.manifest.id not in _ui("Dependencies").text, "Unverified saved slots must be resolved before adding another companion")
	_file("Pin", "user://companion.usskit")
	_file("Pin", "user://other.usskit")
	_expect("player" in _ui("Status").text and other.manifest.id not in _ui("Dependencies").text, "Rechecking an exact pin restores slot conflict evidence")
	_press("Templates")
	_press("NewPlayer")
	if not _ui("Motion"):
		_expect(false, "Player opens a motion editor")
		quit(1)
		return
	await process_frame
	_expect(_ui("Motion").item_count == 7 and "17" in _ui("Rig").text, "The player shows seven motions and a 17-bone rig")
	_choose("Motion", 1)
	_ui("Timeline").value = 0.5
	_press("Tactical")
	_expect(_ui("Motion").text == "Run" and "Gameplay" in _ui("ViewInfo").text, "Run can be scrubbed from the gameplay camera")
	_press("CloseView")
	_choose("Palette", 2)
	_choose("Shape", 2)
	_type("Title", "Night Staff")
	_type("Author", "Studio Test Artist")
	_type("Source", "Breakwater sample, original test geometry")
	_ui("RightsConfirmed").button_pressed = true
	_file("ImportPart", "user://missing.glb")
	_expect("glb" in _ui("Status").text and _ui("RemovePart").disabled, "A rejected GLB shows guidance and preserves the valid rig")
	for glb in OS.get_cmdline_user_args():
		if glb.get_extension().to_lower() == "glb":
			_ui("RightsConfirmed").button_pressed = true
			_file("ImportPart", glb)
			_file("Export", "user://Wearable.usskit")
			var wearable := Kit.read("user://Wearable.usskit")
			var valid: bool = wearable.ok and wearable.project.declaration.parts.size() == 1
			_expect(valid and wearable.project.declaration.parts[0].sha256 == FileAccess.get_sha256(glb), "The GLB head attachment survives packaging with a source hash")
			_press("RemovePart")
			_expect(_ui("RemovePart").disabled, "A rigid part can be removed")
			_press("Undo")
			_expect(not _ui("RemovePart").disabled, "Undo restores the rigid part")
	_file("Export", "user://Courier.usskit")
	var courier := Kit.read("user://Courier.usskit")
	_expect(courier.ok and courier.project.declaration.palette == "moss" and courier.project.declaration.shape == "guard", "The courier exports with its new palette and shape")
	for index in [1, 2]:
		_choose("Role", index)
		await process_frame
		_expect(not _ui("ImportPart") and _ui("Motion").item_count >= 5 and _ui("Motion").get_item_text(1) == "Warning", "Enemy and boss have dedicated event cues and fixed rigs")
		_choose("Motion", 1)
		_ui("Timeline").value = 0.4
		_file("Export", "user://Enemy%d.usskit" % index)
		var actor := Kit.read("user://Enemy%d.usskit" % index)
		_expect(actor.ok and actor.slot == ["player", "enemy", "boss"][index], "Role-specific kit passes admission")
	_shortcut(KEY_Z)
	_expect(_ui("Role").selected == 1, "Keyboard undo returns to the previous role")
	_shortcut(KEY_Y)
	_expect(_ui("Role").selected == 2, "Keyboard redo restores the boss")
	_shortcut(KEY_N)
	_expect(_ui("NewBoss") != null and _ui("NewCompact") != null and _ui("Resume") != null, "Ctrl+N opens starters without losing the current project")
	if _ui("Resume"):
		_press("Resume")
		_expect(_ui("Role").selected == 2, "Creator can return from templates")
	print("Studio journey failures = ", failures.size())
	quit(int(not failures.is_empty()))
