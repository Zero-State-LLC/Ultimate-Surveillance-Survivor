extends Node3D

const METRES := preload("res://adapter.gd").METRES
const EYE := Vector3(7, 25, 14)
const HIGH := Vector2i(2560, 1440)
const PERFORMANCE := Vector2i(1920, 1080)
var session := preload("res://adapter.gd").new()
var camera := Camera3D.new()
var street
var cast
var overlay
var _frame := {}
var _events := []
var _paused := false
var _held := {}
var _choice := ""
var _dodge := false
var _capturing := false

func option(name_: String) -> String:
	var args := OS.get_cmdline_user_args()
	var index := args.find(name_)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_capturing = args.has("--capture")
	var error := session.start(option("--oracle"))
	if error != "":
		_fail(error)
		return
	var screen := get_window()
	var low := args.has("--performance")
	screen.content_scale_size = PERFORMANCE if low else HIGH
	screen.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	if not _capturing and DisplayServer.get_name() != "headless":
		var usable := DisplayServer.screen_get_usable_rect(screen.current_screen)
		var unit := mini(100, mini(floori(usable.size.x * 0.055), floori(usable.size.y * 0.095)))
		screen.borderless = false
		screen.unfocusable = false
		screen.size = Vector2i(16, 9) * maxi(1, unit)
		screen.position = usable.get_center() - screen.size / 2
		screen.grab_focus()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	screen.focus_exited.connect(_suspend)
	camera.fov = 43.0
	camera.near = 0.1
	camera.far = 130.0
	add_child(camera)
	camera.current = true
	street = load("res://street.gd").new()
	cast = load("res://cast.gd").new()
	overlay = load("res://overlay.gd").new()
	add_child(street)
	add_child(cast)
	add_child(overlay)
	_frame = session.snapshot()
	_present()

	if _capturing:
		_capture()

# Fixed shot list on the archived route. Capture readbacks run AFTER timing.
const SHOTS := {
	0: "frame", 120: "approach", 121: "warning", 124: "before",
	125: "contact", 181: "inside", 182: "clear", 2563: "choice-1",
	5505: "choice-2", 6857: "pre-hit", 6858: "hit", 16397: "success"
}

func _capture() -> void:
	var folder := option("--capture")
	var tape := option("--tape-file")
	var replaying := OS.get_cmdline_user_args().has("--tape-file")
	if replaying:
		var issue := session.replay(tape)
		if not issue.is_empty():
			_fail(issue)
			return
	if DisplayServer.get_name() == "headless":
		_fail("capture_requires_gpu")
		return
	if not folder.is_absolute_path() or "://" in folder.replace("\\", "/"):
		_fail("capture_path")
		return
	if DirAccess.make_dir_recursive_absolute(folder) != OK or not DirAccess.get_files_at(folder).is_empty():
		_fail("capture_requires_empty_directory")
		return
	var window := get_window()
	var rid := window.get_viewport_rid()
	var size := window.content_scale_size
	var env := camera.environment if camera.environment else window.world_3d.environment
	var metadata := {
		"engine": Engine.get_version_info().hash, "source": OS.has_feature("editor"),
		"oracle": session.ORACLE_SHA256, "tape": session.TAPE_SHA256 if replaying else "",
		"seed": str(_frame.seed), "loadout": _frame.weapon,
		"adapter": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"viewport": [size.x, size.y], "preview": [window.size.x, window.size.y],
		"unfocusable": window.unfocusable, "scale": window.scaling_3d_scale,
		"msaa": window.msaa_3d, "ssao": env.ssao_enabled if env else null,
		"vsync": DisplayServer.window_get_vsync_mode(), "fov": camera.fov, "shots": []
	}
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var rows := PackedStringArray(["frame,tick,drawn,wall_us,render_cpu_ms,gpu_ms,draws,primitives,video_bytes"])
	var previous := Time.get_ticks_usec()
	for i in range(-60, 300):
		if i >= 0 and replaying:
			_events = session.step()
			_frame = session.snapshot()
		_present()
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		rows.append("%d,%d,%d,%d,%.6f,%.6f,%d,%d,%d" % [i, _frame.tick,
			Engine.get_frames_drawn(), now - previous,
			RenderingServer.viewport_get_measured_render_time_cpu(rid),
			RenderingServer.viewport_get_measured_render_time_gpu(rid),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)])
		previous = now
	if not _write(folder.path_join("frames.csv"), "\n".join(rows)):
		_fail("capture_csv")
		return
	session.reset()
	_frame = session.snapshot()
	for tick in SHOTS:
		if tick > 0 and not replaying:
			break
		for step_index in range(_frame.tick, tick):
			_events = session.step()
		_frame = session.snapshot()
		if _frame.tick != tick:
			_fail("capture_tick")
			return
		var facts := _facts()
		_present()
		var eye := camera.position
		facts["eye"] = [eye.x, eye.y, eye.z]
		for draw in 3:
			await RenderingServer.frame_post_draw
		var file: String = SHOTS[tick] + ".png"
		var image := window.get_texture().get_image()
		if image.get_size() != size or image.save_png(folder.path_join(file)) != OK:
			_fail("capture_image")
			return
		facts["image"] = file
		facts["draw"] = Engine.get_frames_drawn()
		metadata.shots.append(facts)
	if not _write(folder.path_join("run.json"), JSON.stringify(metadata, "  ")):
		_fail("capture_report")
		return
	print("Captured ", metadata.shots.size(), " corridor shots through tick ", _frame.tick)
	get_tree().quit()

func _write(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	file.store_line(contents)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok

func _facts() -> Dictionary:
	var contacts := []
	for lens in _frame.cameras:
		if lens.contact:
			contacts.append(lens.id)
	var pos: Vector2 = _frame.pos
	return {"tick": _frame.tick, "status": status(), "state": session.digest(),
		"pos": [pos.x, pos.y], "contacts": contacts,
		"exposure": _frame.exposure, "hp": _frame.hp, "events": _events.map(func(e): return e.type)}

func _fail(reason: String) -> void:
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	printerr("Corridor stopped: ", reason)
	get_tree().quit(2)

func snapshot() -> Dictionary:
	return _frame.duplicate(true)

func status() -> String:
	if _frame.outcome != "running":
		return _frame.outcome
	if _paused:
		return "paused"
	return "choice" if _frame.pending else "running"

func _clear() -> void:
	_held.clear()
	_choice = ""
	_dodge = false

func _suspend() -> void:
	if not _capturing:
		_paused = true
		_clear()

func _input(event: InputEvent) -> void:
	if _capturing or not event is InputEventKey:
		return
	var code: Key = event.keycode
	if not event.pressed:
		_held.erase(code)
		return
	if event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return
	if code == KEY_Q:
		get_tree().quit()
	elif code == KEY_R:
		_clear()
		_paused = false
		_events.clear()
		session.reset()
		_frame = session.snapshot()
		_present()
	elif code == KEY_ESCAPE:
		_clear()
		_paused = not _paused
	elif status() == "choice" and code >= KEY_1 and code <= KEY_3:
		if code - KEY_1 < _frame.choices.size() and _choice == "":
			_choice = _frame.choices[code - KEY_1]
	elif status() == "running":
		if code == KEY_SPACE:
			_dodge = true
		else:
			_held[code] = true

func _axis() -> Vector2:
	var right := int(KEY_D in _held or KEY_RIGHT in _held) - int(KEY_A in _held or KEY_LEFT in _held)
	var forward := int(KEY_W in _held or KEY_UP in _held) - int(KEY_S in _held or KEY_DOWN in _held)
	var ground_right := Vector2(EYE.z, EYE.x)
	return (ground_right * right - ground_right.orthogonal() * forward).normalized()

func _physics_process(_delta: float) -> void:
	if _capturing or (status() != "running" and _choice == ""):
		return
	_events.append_array(session.step(_axis(), _dodge, _choice))
	_dodge = false
	_frame = session.snapshot()
	if status() != "running" or _choice != "":
		_clear()

func _process(_delta: float) -> void:
	if not _capturing:
		_present()

func _present() -> void:
	var pos: Vector2 = _frame.pos * METRES
	var target := Vector3(clampf(pos.x, 8, 35), 0, -clampf(pos.y, 6, 23))
	camera.position = target + EYE
	camera.look_at(target)
	street.present(_frame, camera, status())
	cast.present(_frame, camera, status())
	overlay.present(_frame, camera, status(), _events)
	_events = []
