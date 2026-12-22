extends SceneTree
var game

func _initialize():
	call_deferred("_run")

func input(code: int, pad := false):
	for down in [true,false]:
		var event: InputEvent
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = code
		else:
			event = InputEventKey.new()
			event.keycode = code
			event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0/60)

func check() -> bool:
	if not game.choosing or game.info.selection.get("mode")!="tutorial":
		return false
	input(KEY_RIGHT)
	input(KEY_DOWN)
	input(KEY_ENTER)
	if game.course.state.identity.loadout!="chorus" or game.LEVELS[game.difficulty]!="assist" or not game.info.lesson.contains("WASD"):
		return false
	for tick in 45:
		game._advance({"moveX":0,"moveZ":-127,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null})
	game._show_state()
	if not game.info.lesson.contains("Camera contact"):
		return false
	var box: Rect2 = game.info.lesson_bounds(game.get_viewport().get_camera_3d(),game.course.state)
	if box.intersects(game.info.STANDARD_CAPTION):
		return false
	input(KEY_ESCAPE)
	input(KEY_T)
	input(JOY_BUTTON_Y,true)
	return game.course.clock()==0 and game.enlarged and game.info.lesson.contains("Left stick") and not DirAccess.dir_exists_absolute("user://ultimate-v3")
func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS tutorial launch" if ok else "FAIL tutorial launch"," ",game.course.clock())
	await game.silence()
	quit(0 if ok else 1)
