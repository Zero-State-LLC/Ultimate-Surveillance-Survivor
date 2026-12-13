extends Node
## Isolated preview. The only source of positions is U-04, backed by U-03.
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
var best := 0
var quality := "performance"
var gamepad := false
var shooting := false
var last_tag := -100
var _retry := false
var leaving := false

func _ready():
	get_tree().auto_accept_quit = false
	var args := OS.get_cmdline_user_args()
	shooting = args.has("--cards")
	if args.has("--high"):
		quality = "high"
	add_child(city)
	add_child(cues)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not reset():
		return
	print("READY Civic Relay ", course.world.recipeDigest)
	if shooting:
		get_window().set_flag(Window.FLAG_NO_FOCUS,true)
		set_physics_process(false)
		_cards(args[args.find("--cards")+1])

func reset() -> bool:
	generation += 1
	dash = false
	acknowledge = false
	gate = Gate.new()
	steps = 0
	last_tag = -100
	if not course.begin(SEED) or not city.reset(course.world.recipe, generation):
		push_error("Could not load approved course")
		get_tree().quit(1)
		return false
	previous = Vector2i(course.state.player.x,course.state.player.z)
	_show_state()
	return true

func _show_state():
	var report := city.present(course.state,course.events,quality)
	info.set_view(course, report.district, gate.paused, cues.muted, best, gamepad, last_tag)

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
		acknowledge = false
		_retry = false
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
			KEY_M: cues.toggle()
			KEY_SPACE: dash = true
	elif event is InputEventJoypadButton:
		gamepad = true
		match event.button_index:
			JOY_BUTTON_START: acknowledge = true
			JOY_BUTTON_A: dash = true
			JOY_BUTTON_Y: _retry = true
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

func _physics_process(_delta):
	if shooting or not focused:
		return
	var axes := _axes()
	if _retry:
		_retry = false
		if not reset():
			return
	if acknowledge and not gate.paused and not course.complete():
		gate.pause()
		acknowledge = false
	var sample := gate.sample({"moveX":axes.x,"moveZ":axes.y,"dodge":dash,"targetCycle":false,
		"interact":false,"choiceId":null},focused,acknowledge)
	if not sample.is_empty() and not course.complete():
		_advance(axes,sample.dodge)
	acknowledge = false
	dash = false
	_show_state()

func _advance(axes: Vector2i, dodge: bool):
	if course.move(axes,dodge):
		last_tag = course.clock()
		cues.cue("finish" if course.complete() else "tag")
		if course.complete() and (not best or course.clock() < best):
			best = course.clock()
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
	# Scripted comparison path. Do not sample interactive input during capture.
	var frame := 0
	var checkpoints := [0,35,93,415,840,1570,2170,2800,3359]
	for axis in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.RIGHT]:
		var index := course.reached
		for i in 1200:
			if frame in checkpoints:
				await _picture(folder,frame)
			_advance(axis*127,i == 1)
			frame += 1
			if i % 35 == 0:
				_show_state()
				await get_tree().process_frame
			if course.complete() or (course.reached > index and course.distance_to_mark(index)<0.11):
				break
		if course.reached != index+1:
			push_error("Incomplete route")
			get_tree().quit(2)
			return
	await _picture(folder,frame)
	print("PASS relay cards ",course.kernel.digest()," ",course.splits)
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
