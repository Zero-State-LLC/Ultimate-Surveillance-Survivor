extends SceneTree
## Run against the configured scene, never bundled with either game.

func _initialize() -> void:
	_probe.call_deferred()


func _probe() -> void:
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene_path.is_empty() or change_scene_to_file(scene_path) != OK:
		printerr("ERROR: Cannot load the title for shutdown")
		quit(1)
		return
	await scene_changed
	for frame in 8:
		await process_frame
	print("WINDOW CLOSE ", current_scene.name)
	current_scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await create_timer(3.0).timeout
	printerr("ERROR: Window-close notification left the game running")
	quit(1)
