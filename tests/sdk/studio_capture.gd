extends SceneTree
## Run with a disposable profile and an existing output folder after --.
var app: Control
var folder := ""


func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	_run.call_deferred()


func _find(key: String) -> Node:
	return app.find_child(key, true, false)


func _press(key: String) -> void:
	_find(key).pressed.emit()


func _choose(key: String, index: int) -> void:
	var option: OptionButton = _find(key)
	option.select(index)
	option.item_selected.emit(index)


func _still(key: String) -> void:
	for i in 7:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.get_size() != Vector2i(1440, 900) or frame.save_png(folder.path_join(key + ".png")) != OK:
		printerr("FAIL  Studio capture ", key, " ", frame.get_size())
		quit(1)
		return
	print("Captured ", key, " ", frame.get_size())


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		quit(1)
		return
	folder = args[0]
	print("Renderer ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_current_rendering_method())
	app = load("res://studio.tscn").instantiate()
	root.add_child(app)
	await _still("studio-home")
	_press("NewHarbor")
	await _still("studio-city")
	_press("Grid")
	await _still("studio-grid")
	_press("Detail")
	_choose("District", 4)
	await _still("studio-detail")
	_press("Templates")
	_press("NewPlayer")
	_choose("Motion", 1)
	_find("Timeline").value = 0.32
	await _still("studio-courier")
	_press("Tactical")
	await _still("studio-courier-gameplay")
	_press("Templates")
	_press("NewEnemy")
	_choose("Motion", 1)
	_find("Timeline").value = 0.75
	await _still("studio-vendor")
	_find("Distant").button_pressed = true
	await _still("studio-vendor-distant")
	_press("Templates")
	_press("NewBoss")
	_choose("Motion", 1)
	_find("Timeline").value = 0.7
	await _still("studio-boss")
	quit()
