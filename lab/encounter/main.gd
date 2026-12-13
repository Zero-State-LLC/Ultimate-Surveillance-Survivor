extends Node
## Isolated preview. U-05 / U-07 study. No saves, ranking or historical resources.
const Course := preload("res://route.gd")
const Districts := preload("res://city.gd")
const Info := preload("res://overlay.gd")
const Gate := preload("res://movement_input.gd")
const Cues := preload("res://spatial.gd")
const SEED := "20261212"
const Calendar := preload("res://calendar.gd")
const MODES := ["patrol","workshop","contracts","quick","standard","daily"]
var utc := Callable(Calendar,"today")
var operation := ""
var run_seed := SEED
var run_date := ""
var scenery: Node3D
var installed := ""
var city := Districts.new()
var course := Course.new()
var gate := Gate.new()
var info := Info.new()
var exit_cursor := 0
var mix := [100,100,100]
var score := preload("res://score.gd").new()
var rain: Node3D
var quay: Node3D
var transit: Node3D
var cues := Cues.new()
var large := preload("res://large.gd").new()
var impact := preload("res://impact.gd").new()
var enlarged := false
var captions := true
var reduced := false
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
var patrol := false
var workshop := false
var contracts := false
var decision := ""
var cursor := 0
var confirm := false
var kit := 0
var difficulty := 1
var choosing := false
var launching := false
const LEVELS := ["assist","normal","hard"]
const KITS := Course.Kernel.Arsenal.LOADOUTS
var signals := preload("res://signals.gd").new()
var _retry := false
var _switch_mode := false
var leaving := false

func _ready():
	get_tree().auto_accept_quit = false
	var args := OS.get_cmdline_user_args()
	if args.has("--operations") and args.has("--seed"):
		var slot := args.find("--seed")+1
		if slot >= args.size() or not Course.World.Stream.valid_seed(args[slot]):
			push_error("Expected an unsigned decimal seed for Quick or Standard")
			get_tree().quit(2)
			return
		run_seed = args[slot]
	shooting = args.has("--cards") or args.has("--crossings")
	contracts = args.has("--contracts") and not shooting
	workshop = not contracts and args.has("--workshop") and not shooting
	patrol = (contracts or workshop or args.has("--patrol")) and not shooting
	network = patrol or args.has("--network")
	if args.has("--high"):
		quality = "high"
	add_child(city)
	add_child(cues)
	add_child(score)
	add_child(impact)
	enlarged = args.has("--large")
	reduced = args.has("--reduced")
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(info)
	ui.add_child(signals)
	ui.add_child(large)
	large.mouse_filter = Control.MOUSE_FILTER_IGNORE
	large.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	signals.hide()
	signals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not reset():
		return
	if args.has("--operations") and not shooting:
		_open_picker("quick")
		_show_state()
	print("READY Civic Pulse ", course.world.recipeDigest)
	if shooting:
		get_window().set_flag(Window.FLAG_NO_FOCUS,true)
		set_physics_process(false)
		if args.has("--crossings"):
			var index := args.find("--crossings")+1
			if index>=args.size() or not await preload("res://crossings.gd").new().record(self,args[index]):
				push_error("Missing or incomplete crossing capture")
				await silence()
				get_tree().quit(18)
				return
			print("CROSSINGS ",quality," ",course.kernel.digest())
			close_lab()
		elif args.find("--cards")+1<args.size():
			network = false
			if reset():
				_cards(args[args.find("--cards")+1])
		else:
			get_tree().quit(19)

func _install_scenery():
	if installed == course.world.recipeDigest:
		return
	installed = course.world.recipeDigest
	if scenery:
		scenery.free()
	scenery = Node3D.new()
	add_child(scenery)
	rain = preload("res://rain.gd").new()
	scenery.add_child(rain)
	rain.install(course.world.recipe)
	quay = preload("res://quay.gd").new()
	scenery.add_child(quay)
	quay.install(course.world.recipe)
	transit = preload("res://transit.gd").new()
	scenery.add_child(transit)
	transit.install(course.world.recipe)
	var street := preload("res://street_detail.gd").new()
	scenery.add_child(street)
	street.install(course.world.recipe)
	var plaza := preload("res://plaza.gd").new()
	scenery.add_child(plaza)
	plaza.install(course.world.recipe)

func reset() -> bool:
	exit_cursor = 0
	decision = ""
	generation += 1
	impact.reset()
	cues.reset()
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
	confirm = false
	cursor = 0
	var admitted := false
	if operation:
		admitted = course.operation(operation,run_seed,KITS[kit],LEVELS[difficulty])
	elif contracts:
		admitted = course.extraction(SEED,KITS[kit],LEVELS[difficulty])
	elif workshop:
		admitted = course.workshop(SEED,KITS[kit],LEVELS[difficulty])
	elif patrol:
		admitted = course.patrol(SEED,KITS[kit],LEVELS[difficulty])
	else:
		admitted = course.begin(SEED,network)
	if not admitted or not city.reset(course.world.recipe, generation):
		push_error("Could not load encounter study")
		get_tree().quit(1)
		return false
	_install_scenery()
	info.run_label = ""
	if operation:
		var key := run_date+" UTC" if operation=="daily" else "Seed "+run_seed
		info.run_label = "     /     "+operation.capitalize()+"     /     "+key
	info.layout = course.world.recipe
	previous = Vector2i(course.state.player.x,course.state.player.z)
	_show_state()
	return true

func _show_state() -> Dictionary:
	city._actor.presentation(course.state,reduced)
	info.mix = mix
	var zones: Array = course.state.get("extraction",{}).get("routes",[])
	for i in zones.size():
		if zones[i].kind == course.state.extraction.active:
			exit_cursor = i
	info.exit_cursor = exit_cursor
	signals.exit_cursor = exit_cursor
	score.present(course.state,course.events,cues.muted or shooting,gate.paused or choosing or _offered() or course.complete())
	if rain:
		rain.present(course.state,reduced)
	if quay:
		quay.present(course.state,reduced)
	if transit:
		transit.present(course.state,reduced)
	var report := city.present(course.state,course.events,quality)
	report.time_of_day = preload("res://evening.gd").present(city,course.state.tick,reduced)
	var present := {}
	for enemy in course.state.pulse.enemies:
		present[enemy.id] = true
	for id in vendors.keys():
		if not present.has(id):
			vendors[id].queue_free()
			vendors.erase(id)
	for enemy in course.state.pulse.enemies:
		if not vendors.has(enemy.id):
			vendors[enemy.id] = _vendor() if enemy.kind == "victorianVendor" else _actor(enemy.kind)
			city._actor.mark_occluder(vendors[enemy.id])
		var model: Node3D = vendors[enemy.id]
		model.position = Vector3(enemy.x,enemy.y,enemy.z)/256.0
		if enemy.kind == "victorianVendor":
			model.rotation.y = 0.0 if reduced else course.clock() * 0.012
		else:
			var dx: int = course.state.player.x - enemy.x
			var dz: int = course.state.player.z - enemy.z
			model.rotation.y = atan2(dx,dz)
			if not reduced and enemy.kind in ["fogAnalyticsCloud","interceptorDrone"]:
				model.position.y += 0.13 * sin(course.clock()*0.07 + int(enemy.id))
		if enemy.kind in ["improperSearchDaemon","algorithmicModerate"]:
			model.present(course.state,reduced)
		model.visible = enemy.hp > 0
	impact.present(course.state,vendors,reduced,reduced)
	info.reduced = reduced
	info.enlarged = enlarged
	info.caption = cues.caption() if captions else ""
	info.captions = captions
	info.quality = quality
	signals.enlarged = enlarged
	info.set_view(course.state, report.district, gate.paused, cues.muted, gamepad)
	info.selection = _selection if choosing else {}
	info.cursor = cursor
	if network and not choosing and not _offered():
		signals.present(course.state,course.events,gamepad,gate.paused)

	large.visible = enlarged
	if enlarged:
		var text := {}
		if network and not choosing and not _offered():
			text = signals.captions()
		elif not network:
			text.target = info.guidance(course.state.contact.cameras.any(func(cam): return cam.contact))
		text.merge({"run_label":info.run_label,"mix":mix,"quality":quality,"reduced":reduced,"captions":captions})
		large.present(course.state,gate.paused,gamepad,info.selection,cursor,info.caption,text,cues.muted)

	return report

func _notification(what):
	# A crossing may still be awaiting draws inside _ready. It cannot
	# report success if its window closes before the receipt is complete.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and shooting and not leaving:
		leaving = true
		get_tree().quit(20)
		return
	if not is_node_ready() or leaving:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_lab()
	elif shooting:
		return
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		choosing = false
		confirm = false
		launching = false
		info.selection = {}
		decision = ""
		focused = false
		gate.pause()
		score.present(course.state,[],cues.muted,true)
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
	score.shutdown()
	cues.shutdown()
	await get_tree().create_timer(0.35, true, false, true).timeout

func close_lab():
	if not leaving:
		await silence()
		get_tree().quit()

var _selection := {}

func _offered() -> bool:
	return course.state.has("build") and course.state.build.pending != ""

func _open_picker(mode: String):
	choosing = true
	_selection = {"kit":kit,"difficulty":difficulty,"seed":run_seed if operation!="daily" else SEED}
	_select_mode(mode)

func _select_mode(mode: String):
	_selection.mode = mode
	_selection.workshop = mode=="workshop"
	_selection.contracts = mode=="contracts"
	if mode=="daily":
		_selection.difficulty = 1
		_selection.date = utc.call()

func _launch():
	kit = _selection.kit
	difficulty = _selection.difficulty
	var mode: String = _selection.mode
	operation = mode if mode in ["quick","standard","daily"] else ""
	contracts = _selection.contracts or operation!=""
	workshop = _selection.workshop
	run_date = utc.call()
	run_seed = Calendar.seed(run_date) if operation=="daily" else _selection.seed
	network = true
	patrol = true
	reset()

func _menu(event) -> bool:
	var key: int = event.keycode if event is InputEventKey else -1
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	if _offered() and not gate.paused:
		var count: int = course.state.build.options.size()
		gamepad = event is InputEventJoypadButton
		if key == KEY_ESCAPE or button == JOY_BUTTON_B or button == JOY_BUTTON_START:
			gate.pause()
			confirm = false
		elif key == KEY_DOWN or button == JOY_BUTTON_DPAD_DOWN:
			cursor = (cursor+1)%count
		elif key == KEY_UP or button == JOY_BUTTON_DPAD_UP:
			cursor = posmod(cursor-1,count)
		elif key == KEY_ENTER or button == JOY_BUTTON_A:
			confirm = true
		return true
	if not choosing:
		if key != KEY_P and button != JOY_BUTTON_RIGHT_STICK:
			return false
		_open_picker(operation if operation else ("contracts" if contracts else ("workshop" if workshop else "patrol")))
		if course.clock() and not course.complete():
			gate.pause()
		dash = false
		cycle = false
		acknowledge = false
		_retry = false
		_switch_mode = false
		signals.hide()
	elif key == KEY_ESCAPE or button == JOY_BUTTON_B:
		choosing = false
	elif key == KEY_ENTER or button == JOY_BUTTON_A:
		choosing = false
		launching = true
	elif key == KEY_TAB or button == JOY_BUTTON_X:
		_select_mode(MODES[(MODES.find(_selection.mode)+1)%MODES.size()])
	elif key == KEY_G or button == JOY_BUTTON_Y:
		if _selection.mode in ["quick","standard"]:
			_selection.seed = str(randi())
	elif key == KEY_LEFT or button == JOY_BUTTON_DPAD_LEFT:
		_selection.kit = posmod(_selection.kit-1,KITS.size())
	elif key == KEY_RIGHT or button == JOY_BUTTON_DPAD_RIGHT:
		_selection.kit = (_selection.kit+1)%KITS.size()
	elif _selection.mode=="daily":
		return true
	elif key == KEY_UP or button == JOY_BUTTON_DPAD_UP:
		_selection.difficulty = posmod(_selection.difficulty-1,3)
	elif key == KEY_DOWN or button == JOY_BUTTON_DPAD_DOWN:
		_selection.difficulty = (_selection.difficulty+1)%3
	gamepad = event is InputEventJoypadButton
	return true

func _access(event) -> bool:
	if not gate.paused or choosing:
		return false
	var key: int = event.keycode if event is InputEventKey else -1
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	var channel := [KEY_1,KEY_2,KEY_3].find(key)
	if button >= 0:
		channel = [JOY_BUTTON_X,JOY_BUTTON_A,JOY_BUTTON_RIGHT_SHOULDER].find(button)
	if channel >= 0:
		mix[channel] = (mix[channel]+100)%125
		cues.set_gains(mix[0]/100.0,mix[1]/100.0,mix[1]/100.0)
		score.set_level(linear_to_db(maxf(0.00001,mix[0]*mix[2]/10000.0)))
	elif key == KEY_T or button == JOY_BUTTON_DPAD_UP:
		enlarged = not enlarged
	elif key == KEY_F or button == JOY_BUTTON_DPAD_DOWN:
		reduced = not reduced
	elif key == KEY_C or button == JOY_BUTTON_DPAD_LEFT:
		captions = not captions
	elif key == KEY_H or button == JOY_BUTTON_DPAD_RIGHT:
		quality = "performance" if quality == "high" else "high"
	else:
		return false
	gamepad = event is InputEventJoypadButton
	return true

func _input(event):
	if shooting or leaving or not focused or not event.is_pressed() or event.is_echo():
		return
	if launching or _access(event) or _menu(event):
		decision = ""
		return
	if contracts and not gate.paused and not course.complete() and course.state.extraction.routes:
		if (event is InputEventKey and event.keycode==KEY_V) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_SHOULDER):
			gamepad = event is InputEventJoypadButton
			if not course.state.extraction.active and course.state.contracts.sideState!="active":
				exit_cursor = (exit_cursor+1)%course.state.extraction.routes.size()
			return
	if contracts and not gate.paused and course.state.contracts.sideState == "available" and course.state.contracts.side:
		if event is InputEventKey and event.keycode in [KEY_Y,KEY_J]:
			decision = "accept" if event.keycode == KEY_Y else "decline"
		if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_LEFT_STICK,JOY_BUTTON_B]:
			decision = "accept" if event.button_index == JOY_BUTTON_LEFT_STICK else "decline"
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
	if launching:
		launching = false
		_launch()
		return
	if choosing:
		if _selection.mode=="daily":
			_selection.date = utc.call()
		_show_state()
		return
	var axes := _axes()
	if _switch_mode:
		_switch_mode = false
		if gate.paused or course.clock() == 0 or course.complete():
			operation = ""
			contracts = false
			workshop = false
			patrol = false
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
	var choice = null
	if (workshop or contracts) and not gate.paused and not confirm and Input.is_key_pressed(KEY_ENTER):
		held_dash = true
	if _offered() and not gate.paused:
		if confirm:
			choice = course.state.build.options[cursor]
			# Controller A is mapped to confirm while the offer is visible.
			held_dash = Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

	confirm = false
	var sample := gate.sample({"moveX":axes.x,"moveZ":axes.y,"dodge":held_dash,
		"targetCycle":held_cycle,"interact":interact,"choiceId":choice},focused,acknowledge)
	if not sample.is_empty() and not course.complete():
		sample.dodge = dash and choice == null
		sample.targetCycle = cycle and choice == null
		_advance(sample)
	decision = ""
	cycle = false
	acknowledge = false
	dash = false
	_show_state()

func _advance(command: Dictionary):
	var before := course.state
	if not course.move(command,decision):
		return
	info.consume(course.events,before)
	for event in course.events:
		match event.eventType:
			"choiceOffered":
				gate.offer(course.state.build.options)
				signals.present(course.state,course.events,gamepad,true)
				cursor = 0
				signals.hide()
	impact.consume(before,course.state,course.events)
	cues.present(before,course.state,course.events)
	if before.tick == course.clock():
		return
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

func _review_feedback(before: Dictionary):
	impact.consume(before,course.state,course.events)
	info.consume(course.events,before)
	# Fast-forward still retires and projects captions, without playing a burst of sound.
	var silent := cues.muted
	cues.muted = true
	cues.present(before,course.state,course.events)
	cues.muted = silent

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
	patrol = true
	kit = 3
	if not reset():
		return
	await _picture(folder,600)
	for frame in range(1,91):
		_advance({"moveX":0,"moveZ":0,"dodge":frame==35,"interact":false,
			"targetCycle":frame==1,"choiceId":null})
		if frame in [8,23,50,90]:
			await _picture(folder,600+frame)
			print("PATROL ",course.clock()," ",course.kernel.digest())
	if course.clock() != 90:
		get_tree().quit(6)
		return
	workshop = true
	kit = 1
	difficulty = 0
	if not reset():
		return
	_selection = {"kit":kit,"difficulty":difficulty,"workshop":workshop,"contracts":contracts}
	choosing = true
	signals.hide()
	await _picture(folder,700)
	choosing = false
	var input := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":true,"choiceId":null}
	for frame in range(1,401):
		_advance(input)
		input.targetCycle = false
		if _offered():
			break
	if not _offered() or course.state.build.pending != "branch":
		get_tree().quit(7)
		return
	var stopped := course.clock()
	await _picture(folder,701)
	input.choiceId = "ghostStep"
	_advance(input)
	if course.clock()!=stopped or course.state.build.branch!="ghostStep":
		get_tree().quit(8)
		return
	input.choiceId = null
	input.moveZ = -127
	for frame in range(1,17):
		input.dodge = frame==1
		_advance(input)
	await _picture(folder,702)
	print("WORKSHOP ",stopped," ",course.clock()," ",course.kernel.digest())
	await _review(folder)
	workshop = false
	contracts = true
	enlarged = false
	reduced = false
	if not reset():
		return
	await _picture(folder,1400)
	for tick in range(1,181):
		decision = "accept" if tick == 1 else ""
		_advance({"moveX":127 if tick<=106 else 0,"moveZ":0,"dodge":false,
			"interact":false,"targetCycle":false,"choiceId":null})
	if course.state.contracts.hold <= 0 or course.state.contracts.remaining != 1020:
		get_tree().quit(11)
		return
	await _picture(folder,1401)
	enlarged = true
	await _picture(folder,1402)
	enlarged = false
	if not reset():
		return
	var tour := preload("res://tour.gd").new()
	while course.clock() < 8460:
		var before := course.state
		if not tour.advance(course):
			get_tree().quit(12)
			return
		_review_feedback(before)
		if before.tick != course.clock() and course.clock() in [7330,7640,7740,8180,8460]:
			await _picture(folder,course.clock())
			print("DAEMON ",course.clock()," ",course.kernel.digest())
	if "daemon" not in course.state.gates:
		get_tree().quit(13)
		return
	await _court_cards(folder)
	if not await _exit_cards(folder):
		push_error("Incomplete extraction review")
		get_tree().quit(17)
		return
	if not await preload("res://district_review.gd").new().record(self,folder):
		push_error("Incomplete district windows")
		get_tree().quit(16)
		return
	gate.pause()
	await _picture(folder,1610)
	enlarged = true
	gamepad = true
	await _picture(folder,1611)
	gamepad = false
	var comparison := preload("res://detour.gd").new()
	var reference := ""
	for preset in ["performance","high"]:
		quality = preset
		if not await comparison.record(self,folder):
			get_tree().quit(21)
			return
		var digest := course.kernel.digest()
		if reference and reference!=digest:
			get_tree().quit(22)
			return
		reference = digest
		print("COVER ",preset," ",digest)
	enlarged = false
	_open_picker("quick")
	await _picture(folder,1720)
	_select_mode("daily")
	enlarged = true
	gamepad = true
	await _picture(folder,1721)
	enlarged = false
	choosing = false
	_launch()
	await _picture(folder,1722)
	close_lab()

func _exit_cards(folder: String) -> bool:
	var tape := preload("res://departure.gd").new()
	var frames := 0
	while course.clock()<12200 and not course.complete():
		var before := course.state
		if not tape.sidestep(course):
			return false
		_review_feedback(before)
		var tick := course.clock()
		if tick in [11850,11902,12031,12097,12164]:
			await _picture(folder,tick)
			print("EXIT ",tick," ",course.kernel.digest())
		if tick>=12030 and tick<12102 and tick%3==0:
			_show_state()
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			if image.save_jpg(folder.path_join("escape-%04d.jpg" % frames),0.92)!=OK:
				return false
			frames += 1
	return frames==24 and course.clock()==12164 and course.state.terminal=="extracted" and course.state.pulse.hp==54


func _court_cards(folder: String):
	var appeal := preload("res://appeal.gd").new()
	var start := 0
	var captures := {}
	while course.clock()<14000 and not course.complete():
		var before := course.state
		if not appeal.advance(course):
			break
		_review_feedback(before)
		var boss: Dictionary = course.state.moderate
		var tick := course.clock()
		if boss.status == "waiting":
			continue
		if not start:
			start = tick
		var elapsed := tick-start
		if elapsed < 90 and elapsed%3 == 0:
			_show_state()
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img.save_jpg(folder.path_join("court-%04d.jpg" % elapsed),0.92) != OK:
				get_tree().quit(14)
				return
		var card := 0
		if elapsed == 30:
			card = 1501
		elif boss.nextPolicy == "liberties":
			card = 1502
		elif boss.policy == "liberties" and boss.forecast:
			card = 1503
		elif boss.phase == 3 and boss.forecast and tick < boss.vulnerableUntil:
			card = 1504
		elif boss.status == "defeated":
			card = 1505
		if card and not captures.has(card):
			captures[card] = tick
			await _picture(folder,card)
			print("COURT ",card," ",tick," ",course.kernel.digest())
		if boss.status == "defeated":
			break
	if captures.size()!=5:
		push_error("Incomplete Court review "+str(captures))
		get_tree().quit(15)


func _review(folder: String):
	# Compare the same command tape with only presentation toggles changed.
	var reference := {}
	for variant in 3:
		quality = "performance" if variant == 0 else "high"
		enlarged = variant == 2
		reduced = enlarged
		if not reset():
			return
		for frame in range(1,161):
			_advance({"moveX":0,"moveZ":0,"dodge":false,"interact":false,
				"targetCycle":frame==1,"choiceId":null})
			if frame in [8,20,130]:
				var key := 800 + variant*200 + frame
				var digest := course.kernel.digest()
				if variant == 0:
					reference[frame] = digest
				await _picture(folder,key)
				if digest != reference[frame] or digest != course.kernel.digest():
					push_error("Presentation changed the replay")
					get_tree().quit(9)
					return
				print("PRESET ",key," ",quality," ",enlarged," ",digest)
			if variant == 1 and frame <= 120 and frame%3 == 0:
				_show_state()
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				if img.save_jpg(folder.path_join("motion-%04d.jpg" % frame),0.92) != OK:
					get_tree().quit(10)
					return
			if _offered():
				break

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

# Distinct toy-scale enamel silhouettes. All dimensions in metres.
func _actor(kind: String) -> Node3D:
	if kind == "algorithmicModerate":
		var scales := preload("res://moderate_view.gd").new()
		add_child(scales)
		return scales
	if kind == "improperSearchDaemon":
		var bell := preload("res://daemon_view.gd").new()
		add_child(bell)
		return bell
	var body := Node3D.new()
	add_child(body)
	var ink := Color("182039")
	var brass := Color("ec954a")
	var enamel := Color("c52d52")
	var light := Color("fef48e")
	match kind:
		"interceptorDrone":
			_block(body,Vector3(0,1.45,0),Vector3(1.35,0.36,0.58),ink)
			for side in [-1,1]:
				_block(body,Vector3(0.63*side,1.58,0),Vector3(0.32,0.24,1.1),brass)
				_block(body,Vector3(0.63*side,1.58,0.56),Vector3(0.26,0.12,0.04),light)
			_block(body,Vector3(0,1.48,0.32),Vector3(0.58,0.19,0.08),light)
		"fogAnalyticsCloud":
			for i in 5:
				var a := TAU*i/5
				_block(body,Vector3(cos(a)*0.5,1.5,sin(a)*0.5),Vector3(0.54,0.7,0.54),Color("9265ce")).rotation.y = -a
			_block(body,Vector3(0,1.2,0),Vector3(0.95,0.15,0.95),light)
		"cableCarCorrelator":
			_block(body,Vector3(0,0.62,0),Vector3(1.22,1,1.75),enamel)
			_block(body,Vector3(0,1.28,0),Vector3(1,0.44,1.51),ink)
			_block(body,Vector3(0,1.58,0),Vector3(1.3,0.16,1.78),brass)
			for side in [-1,1]:
				_block(body,Vector3(0.39*side,0.65,0.89),Vector3(0.26,0.18,0.07),light)
		_:
			var warden := kind == "relayWarden"
			var witch := kind == "sutroSignalWitch"
			for side in [-1,1]:
				_block(body,Vector3(side*0.19,0.4,0),Vector3(0.24,0.8,0.31),ink)
				if warden:
					_block(body,Vector3(side*0.54,1,0.15),Vector3(0.36,1.6,0.55),brass)
				if witch:
					_block(body,Vector3(side*0.34,1.88,0),Vector3(0.07,1.24,0.07),light).rotation.z = -side*0.29
			_block(body,Vector3(0,1.04,0),Vector3(0.76,0.87,0.55),Color("783bcb") if witch else enamel)
			_block(body,Vector3(0,1.68,0),Vector3(0.56,0.46,0.53),ink)
			_block(body,Vector3(0,1.7,0.28),Vector3(0.49,0.11,0.04),light)
	return body

func _block(body: Node3D, point: Vector3, extent: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = extent
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.36
	mat.roughness = 0.32
	if color.g > 0.9:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shape.material = mat
	node.mesh = shape
	node.position = point
	body.add_child(node)
	return node
