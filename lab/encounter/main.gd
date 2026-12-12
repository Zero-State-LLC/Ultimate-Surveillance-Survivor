extends Node
## Isolated preview. U-05 / U-07 study. No saves, ranking or historical resources.
const Course := preload("res://route.gd")
const Districts := preload("res://city.gd")
const Info := preload("res://overlay.gd")
const Gate := preload("res://movement_input.gd")
const Cues := preload("res://cues.gd")
const SEED := "20261212"
var city := Districts.new()
var course := Course.new()
var gate := Gate.new()
var info := Info.new()
var cues := Cues.new()
var focused := true
var generation := 0
var dash := false
var acknowledge := false
var previous := Vector2i.ZERO
var steps := 0.0
var cycle := false
var vendors := {}
var quality := "performance"
var gamepad := false
var shooting := false
var network := false
var signals := preload("res://signals.gd").new()
var _retry := false
var _switch_mode := false
var leaving := false

func _ready():
	get_tree().auto_accept_quit = false
	var args := OS.get_cmdline_user_args()
	shooting = args.has("--cards")
	network = args.has("--network")
	if args.has("--high"):
		quality = "high"
	add_child(city)
	add_child(cues)
	cues.clips["hurt"] = cues._sample(0.32, [158.0,130.0], -82, 0.41)
	cues.clips["warning"] = cues._sample(0.29, [640.0,640.0], 100, 0.02)
	cues.clips["hit"] = cues._sample(0.12, [320.0], -148, 0.1)
	cues.clips["scan"] = cues._sample(0.24, [500.0,750.0], 200, 0)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(info)
	ui.add_child(signals)
	signals.hide()
	signals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not reset():
		return
	var street := preload("res://street_detail.gd").new()
	add_child(street)
	street.install(course.world.recipe)
	print("READY Civic Pulse ", course.world.recipeDigest)
	if shooting:
		get_window().set_flag(Window.FLAG_NO_FOCUS,true)
		set_physics_process(false)
		network = false
		if reset():
			_cards(args[args.find("--cards")+1])

func reset() -> bool:
	generation += 1
	dash = false
	acknowledge = false
	gate = Gate.new()
	steps = 0
	cycle = false
	for model in vendors.values():
		model.free()
	vendors.clear()
	info.clear_feedback()
	signals.hide()
	if not course.begin(SEED,network) or not city.reset(course.world.recipe, generation):
		push_error("Could not load encounter study")
		get_tree().quit(1)
		return false
	previous = Vector2i(course.state.player.x,course.state.player.z)
	_show_state()
	return true

func _show_state():
	var report := city.present(course.state,course.events,quality)
	for model in vendors.values():
		model.hide()
	for enemy in course.state.pulse.enemies:
		if not vendors.has(enemy.id):
			vendors[enemy.id] = _vendor()
		var model: Node3D = vendors[enemy.id]
		model.position = Vector3(enemy.x,enemy.y,enemy.z)/256.0
		model.rotation.y = course.clock() * 0.012
		model.visible = enemy.hp > 0
	info.set_view(course.state, report.district, gate.paused, cues.muted, gamepad)
	if network:
		signals.present(course.state,course.events,gamepad,gate.paused)

func _notification(what):
	if not is_node_ready() or leaving:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_lab()
	elif shooting:
		return
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		gate.pause()
		dash = false
		cycle = false
		acknowledge = false
		_retry = false
		_switch_mode = false
		signals.hide()
		info.stopped = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true

func silence():
	leaving = true
	set_physics_process(false)
	set_process_input(false)
	# Drain the audio mixer's outstanding play commands before stopping voices.
	await get_tree().process_frame
	await get_tree().create_timer(0.08, true, false, true).timeout
	for voice in cues.players:
		voice.stop()
		voice.stream = null
	await get_tree().create_timer(0.35, true, false, true).timeout

func close_lab():
	if not leaving:
		await silence()
		get_tree().quit()

func _input(event):
	if shooting or leaving or not focused or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		gamepad = false
		match event.keycode:
			KEY_Q: close_lab()
			KEY_ESCAPE, KEY_ENTER: acknowledge = true
			KEY_R: _retry = true
			KEY_N: _switch_mode = true
			KEY_M: cues.toggle()
			KEY_SPACE: dash = true
			KEY_TAB: cycle = true
	elif event is InputEventMouseButton:
		gamepad = false
		match event.button_index:
			MOUSE_BUTTON_LEFT: cycle = true
			MOUSE_BUTTON_RIGHT: dash = true
	elif event is InputEventJoypadButton:
		gamepad = true
		match event.button_index:
			JOY_BUTTON_START: acknowledge = true
			JOY_BUTTON_A: dash = true
			JOY_BUTTON_X: cycle = true
			JOY_BUTTON_Y: _retry = true
			JOY_BUTTON_LEFT_SHOULDER: _switch_mode = true
			JOY_BUTTON_BACK: cues.toggle()
			JOY_BUTTON_B:
				if gate.paused or course.complete():
					close_lab()

func _axes() -> Vector2i:
	var ax := int(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var az := int(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	if ax or az:
		gamepad = false
		return Vector2i(ax,az)*127
	for id in Input.get_connected_joypads():
		var pad := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X),Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		var x := int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_RIGHT))-int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_LEFT))
		var z := int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_DOWN))-int(Input.is_joy_button_pressed(id,JOY_BUTTON_DPAD_UP))
		if x or z:
			gamepad = true
			return Vector2i(x,z)*127
		if pad.length() > 0.18:
			gamepad = true
			return Vector2i((pad.normalized()*minf(1.0,(pad.length()-0.18)/0.82)*127).round())
	return Vector2i.ZERO

func _held(key: Key, mouse: MouseButton, button: JoyButton) -> bool:
	if Input.is_key_pressed(key) or Input.is_mouse_button_pressed(mouse):
		return true
	for id in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(id, button):
			return true
	return false


func _physics_process(_delta):
	if shooting or not focused:
		return
	var axes := _axes()
	if _switch_mode:
		_switch_mode = false
		if gate.paused or course.clock() == 0 or course.complete():
			network = not network
			_retry = false
			reset()
			return
	if _retry:
		_retry = false
		if not reset():
			return
	if acknowledge and not gate.paused and not course.complete():
		gate.pause()
		acknowledge = false
	# Pause admission needs held levels. Gameplay consumes the non-echo press
	# events directly so taps on adjacent ticks each produce a single command.
	var held_dash := dash or _held(KEY_SPACE, MOUSE_BUTTON_RIGHT, JOY_BUTTON_A)
	var held_cycle := cycle or _held(KEY_TAB, MOUSE_BUTTON_LEFT, JOY_BUTTON_X)
	var interact := network and Input.is_physical_key_pressed(KEY_E)
	if network:
		for id in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(id, JOY_BUTTON_RIGHT_SHOULDER):
				interact = true
				gamepad = true
	var sample := gate.sample({"moveX":axes.x,"moveZ":axes.y,"dodge":held_dash,
		"targetCycle":held_cycle,"interact":interact,"choiceId":null},focused,acknowledge)
	if not sample.is_empty() and not course.complete():
		sample.dodge = dash
		sample.targetCycle = cycle
		_advance(sample)
	cycle = false
	acknowledge = false
	dash = false
	_show_state()

func _advance(command: Dictionary):
	var before := course.state
	if not course.move(command):
		return
	info.consume(course.events,before)
	for event in course.events:
		match event.eventType:
			"warning": cues.cue("warning")
			"damage": cues.cue("hurt" if event.secondaryId == course.state.player.id else "hit")
			"syncGranted", "traceAcquired": cues.cue("tag")
			"detectionChanged", "alertDelivered": cues.cue("scan")
			"nodeHit": cues.cue("hit")
			"nodeDestroyed", "tamperSpike": cues.cue("warning")
			"nodeSuppressed", "alertDropped": cues.cue("tag")
			"networkBlackout": cues.cue("finish")
	if course.state.terminal == "clear":
		cues.cue("finish")
	var p: Dictionary = course.state.player
	if p.dodgeTicks == 18:
		cues.cue("dash",-10)
	var point := Vector2i(p.x,p.z)
	if not p.dodgeTicks:
		steps += Vector2(point-previous).length()
		if steps > 366.0:
			steps = fmod(steps,366.0)
			cues.cue("step",-18)
	previous = point

func _cards(folder: String):
	await _picture(folder,0)
	for frame in range(1,151):
		var axis := Vector2i.LEFT if frame <= 13 else (Vector2i.UP if frame <= 82 else Vector2i.DOWN)
		_advance({"moveX":axis.x*127,"moveZ":axis.y*127,"dodge":frame==83,
			"interact":false,"targetCycle":false,"choiceId":null})
		if frame in [20,82,150]:
			await _picture(folder,frame)
			print("CARD ",course.clock()," ",course.state.contact.exposure," ",course.kernel.digest())
	# Second route accepts damage, holds through Observed and recovers at home.
	if not reset():
		return
	for frame in range(1,292):
		var z := -127 if frame > 65 and frame <= 121 else (127 if frame > 215 and frame <= 233 else 0)
		_advance({"moveX":0,"moveZ":z,"dodge":frame==216,
			"interact":false,"targetCycle":frame==1,"choiceId":null})
		if frame in [65,205,289,291]:
			await _picture(folder,frame)
			print("RECOVERY ",course.clock()," ",course.state.contact.exposure," ",course.kernel.digest())
	if course.state.terminal != "clear" or course.state.contact.exposure != 199:
		push_error("Unexpected recovery outcome")
		get_tree().quit(4)
		return
	network = true
	if not reset():
		return
	for frame in range(1,584):
		_advance({"moveX":-127 if frame <= 107 else 0,
			"moveZ":-127 if frame > 107 and frame <= 294 else 0,
			"dodge":false,"interact":frame > 294 and frame <= 354 or frame in [535,559,583],
			"targetCycle":frame in [535,559,583],"choiceId":null})
		if frame in [333,355,583]:
			await _picture(folder,frame)
			print("NETWORK ",course.clock()," ",course.state.contact.exposure," ",course.kernel.digest())
	if course.state.nodes.destroyedCameras != 1 or course.state.contact.recoveryFloor != 50:
		push_error("Unexpected network outcome")
		get_tree().quit(5)
		return
	close_lab()

func _picture(folder: String, frame: int):
	for i in 9:
		_show_state()
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(folder.path_join("stop-%04d.png" % frame))
	if err:
		push_error("Capture failed")
		get_tree().quit(3)

# A rotating kiosk with scalloped enamel canopy and an illuminated waist.
func _vendor() -> Node3D:
	var model := Node3D.new()
	add_child(model)
	for layer in [[0.14,0.28,0.54,0.44,"263042"], [0.73,0.9,0.39,0.39,"921637"],
			[1.22,0.08,0.41,0.41,"ffeb99"], [1.37,0.22,0.4,0.4,"171d29"],
			[1.55,0.14,0.71,0.71,"ff4164"], [1.81,0.38,0.71,0.21,"b31b45"],
			[2.04,0.1,0.22,0.15,"ffeb99"]]:
		var node := MeshInstance3D.new()
		var part := CylinderMesh.new()
		part.radial_segments = 8
		part.height = layer[1]
		part.bottom_radius = layer[2]
		part.top_radius = layer[3]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(layer[4])
		if layer[4] == "ffeb99":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.material = mat
		node.mesh = part
		node.position.y = layer[0]
		model.add_child(node)
	return model
