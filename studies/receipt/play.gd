extends SceneTree
## External Godot editor entry point. The stock PCK supplies the city and actors.
const City := preload("res://city.gd")
const Horde := preload("res://horde_mesh.gd")
const Evening := preload("res://evening.gd")
const Rain := preload("res://rain.gd")
var trial
var state: Dictionary
var city: City
var rain: Rain
var cast: Horde
var hud
var waiting := true
var suspended := false
var dodge := false
var reduced := false
var generation := 0

func _initialize():
	_start.call_deferred()

func _start():
	var base: String = get_script().resource_path.get_base_dir()
	trial = load(base.path_join("study.gd")).new()
	hud = load(base.path_join("street.gd")).new()
	root.title = "Service Seam   /   Return policy   /   Unranked"
	city = City.new()
	rain = Rain.new()
	cast = Horde.new()
	for node in [city,rain,cast,hud]:
		root.add_child(node)
	var args := OS.get_cmdline_user_args()
	reduced = args.has("--reduced")
	if not _retry("mine"):
		return
	var i := args.find("--capture")
	if i >= 0:
		if i+1 >= args.size() or DisplayServer.get_name() == "headless":
			printerr("Use native rendering with --capture PATH")
			quit(1)
			return
		await _cards(args[i+1])
	elif args.has("--smoke"):
		await _cards("")
	else:
		root.window_input.connect(_key)
		root.focus_exited.connect(_suspend)
		physics_frame.connect(_tick)

func _retry(attack: String) -> bool:
	var result: Dictionary = trial.reset(attack)
	if not result.ok:
		printerr(result)
		quit(1)
		return false
	state = result.snapshot
	var recipe: Dictionary = trial.recipe()
	generation += 1
	if not city.reset(recipe,generation):
		printerr("Service street rejected")
		quit(1)
		return false
	if generation == 1:
		rain.install(recipe)
	cast.reset(recipe)
	waiting = true
	suspended = false
	dodge = false
	_show([])
	return true

func _show(events: Array):
	city._actor.consume(events)
	city._actor.presentation(state,reduced)
	city.present(state,events,"high")
	Evening.present(city,state.tick,reduced)
	rain.present(state,reduced)
	cast.consume(events)
	cast.present(state,{},reduced,false,"high",city._camera.position)
	hud.present(state,city._camera,waiting,suspended,reduced)

func _advance(x: int,z: int,burst: bool) -> bool:
	var result: Dictionary = trial.step(trial.command(state.tick+1,x,z,burst))
	if not result.ok:
		printerr(result)
		quit(1)
		return false
	state = result.snapshot
	_show(result.events)
	return true

func _suspend():
	dodge = false
	if not waiting and not state.terminal:
		suspended = true
		_show([])

func _key(e: InputEvent):
	if not e is InputEventKey or e.echo or not e.pressed:
		return
	match e.keycode:
		KEY_ESCAPE:
			quit()
		KEY_TAB:
			_retry("disk" if state.attack == "mine" else "mine")
		KEY_R:
			_retry(state.attack)
		KEY_M:
			reduced = not reduced
			_show([])
		KEY_ENTER, KEY_P:
			if not state.terminal:
				suspended = false if waiting else not suspended
				waiting = false
				dodge = false
				_show([])
		KEY_SPACE:
			dodge = not waiting and not suspended and not state.terminal

func _axis(plus: Key, arrow: Key, minus: Key, opposite: Key) -> int:
	return 127 * (int(Input.is_key_pressed(plus) or Input.is_key_pressed(arrow)) -
		int(Input.is_key_pressed(minus) or Input.is_key_pressed(opposite)))

func _tick():
	if not waiting and not suspended and not state.terminal:
		_advance(_axis(KEY_D,KEY_RIGHT,KEY_A,KEY_LEFT),_axis(KEY_S,KEY_DOWN,KEY_W,KEY_UP),dodge)
		dodge = false

# The same input seam drives interactive and captured trials. Entries are
# [distance in ticks, east input, south input, dodge at step, expected phase, label].
func _cards(folder: String):
	if folder and DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Cannot create capture directory")
		quit(1)
		return
	for run in [
			["disk",[[30,127,0,0,"triggered","01-disk"],[19,127,0,0,"spent","02-disk-miss"]]],
			["mine",[[30,127,0,0,"arming","03-print"],[22,127,0,0,"armed","04-armed"],
				[22,127,0,0,"triggered","05-warning"],[25,127,0,15,"spent","06-concealed-hit"]]],
			["mine",[[69,127,0,0,"triggered",""],[30,-127,0,0,"spent","07-bait"]]],
			["mine",[[99,127,0,90,"spent","08-dodge"]]],
			["mine",[[40,0,127,0,"arming",""],[54,127,0,0,"armed","09-bypass"]]],
			["mine",[[529,0,0,0,"expired","10-expiry"]]]]:
		if not _retry(run[0]):
			return
		waiting = false
		for leg in run[1]:
			for t in range(1,leg[0]+1):
				if not _advance(leg[1],leg[2],t == leg[3]):
					return
				if t % 30 == 0:
					await process_frame
			if state.phase != leg[4]:
				printerr("Unexpected study phase ",state.phase," for ",leg)
				quit(1)
				return
			if not leg[5]:
				continue
			if folder:
				for i in 5:
					await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				if image.save_png(folder.path_join(leg[5]+".png")) != OK:
					printerr("Failed to capture ",leg[5])
					quit(1)
					return
			else:
				await process_frame
			print(leg[5]," ",state.tick," ",state.phase," hp=",state.pulse.hp," ",trial.digest())
	print("PASS Service study cards")
	quit()
