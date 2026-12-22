extends SceneTree
## SDK-P4 Input and recovery probes. Use an empty, disposable Studio profile.
const Kit := preload("res://sdk_kit.gd")
var editor: Control
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _find(key: String) -> Node:
	return editor.find_child(key, true, false)


func _check(condition: bool, claim: String) -> void:
	if not condition:
		failed += 1
		printerr("FAIL  " + claim)
	else:
		print("PASS  " + claim)


func _settle() -> void:
	for _frame in 4:
		await process_frame


func _click(key: String) -> void:
	var control: Control = _find(key)
	if not control or not control.is_visible_in_tree():
		_check(false, "Visible " + key)
		return
	var point := control.get_global_rect().get_center()
	_check(Rect2(Vector2.ZERO, root.size).has_point(point), key + " fits the viewport")
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move, true)
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = point
		mouse.global_position = point
		mouse.pressed = down
		root.push_input(mouse, true)
		await process_frame
	await _settle()


func _text(value: String) -> void:
	var field: LineEdit = _find("DistrictName")
	field.text = value
	field.text_changed.emit(value)
	field.release_focus()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1440, 900)
	var scene := load("res://studio.tscn") as PackedScene
	editor = scene.instantiate()
	root.add_child(editor)
	await _settle()
	await _click("NewCompact")
	await _click("DistrictName")
	_check(_find("DistrictName").has_focus(), "Pointer opens a district field")
	_text("Harbor West")
	await _click("SaveAs")
	var file: FileDialog = _find("ChooseFile")
	var destination := "user://Studio Ω %d.json" % OS.get_process_id()
	file.current_path = ProjectSettings.globalize_path(destination)
	await process_frame
	file.get_ok_button().pressed.emit()
	await create_timer(0.65).timeout
	var saved := Kit.load_project(destination)
	_check(saved.ok and saved.project.declaration.districts[0].name == "Harbor West", "File picker persists an edited city")
	_check(destination.get_file() in _find("Status").text, "A pending autosave preserves the named save result")
	var wrong := Kit.template("harbor")
	wrong.manifest.sdk = "999"
	_check(Kit.save_project(wrong, "user://incompatible.json"), "Created a project with a future SDK")
	await _click("Open")
	file.current_path = ProjectSettings.globalize_path("user://incompatible.json")
	await process_frame
	file.get_ok_button().pressed.emit()
	await _settle()
	_check(_find("DistrictName").text == "Harbor West" and "sdk" in _find("Status").text, "An unsupported fixed schema cannot replace the current project")
	_text("Second checkpoint")
	await create_timer(0.65).timeout
	editor.free()
	var damaged := FileAccess.open("user://studio-draft.json", FileAccess.WRITE)
	damaged.store_string("{")
	damaged.close()
	editor = scene.instantiate()
	root.add_child(editor)
	await _settle()
	await _click("Recover")
	_check(_find("DistrictName").text == "Harbor West" and "previous" in _find("Status").text, "A damaged draft recovers the previous version with a visible explanation")
	editor.free()
	editor = scene.instantiate()
	root.add_child(editor)
	await _settle()
	await _click("NewEnemy")
	var motion: OptionButton = _find("Motion")
	motion.select(2)
	motion.item_selected.emit(2)
	await _click("PlayMotion")
	await create_timer(0.25).timeout
	_check(_find("Timeline").value == 1 and _find("PlayMotion").text == "Play", "A brief attack cue plays once and holds its final pose")
	await _click("Tactical")
	_check("Gameplay" in _find("ViewInfo").text, "Gameplay camera available from the pointer")
	print("SDK Studio controls failures ", failed)
	quit(int(failed != 0))
