extends SceneTree
## Headless workflow. Kept outside res:// so it is never a shipped entry point.

func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var action := OS.get_cmdline_user_args()[0]
	var expected := OS.get_environment("XDG_DATA_HOME").replace("\\", "/").path_join("ultimate-v3")
	var profile := OS.get_user_data_dir().replace("\\", "/")
	if profile != expected or ProjectSettings.globalize_path("user://").trim_suffix("/") != expected:
		printerr("Unexpected user storage ", profile, ", expected ", expected)
		quit(1)
		return
	var main: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if main.is_empty() or change_scene_to_file(main) != OK:
		printerr("Cannot launch configured main scene")
		quit(1)
		return
	await scene_changed
	await process_frame
	var focus := root.gui_get_focus_owner() as Button
	if not focus or focus.text != "Exit" or not focus.is_visible_in_tree() or focus.disabled:
		printerr("Expected visible focused Exit button")
		quit(1)
		return
	print("READY ultimate-v3 ", action)
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER if action == "accept" else KEY_ESCAPE
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	# The application must request quit. A still-running window fails the test.
	for index in 5:
		await process_frame
	printerr("Window did not close after ", action)
	quit(1)
