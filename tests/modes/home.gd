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
	if not game.home.visible or game.course.clock()!=0:
		return false
	input(KEY_DOWN)
	input(KEY_ENTER)
	if not game.choosing or game.info.selection.mode!="quick":
		return false
	input(KEY_LEFT)
	if game.info.selection.kit==game.KITS.find("arcLoom"):
		return false
	input(KEY_ESCAPE)
	input(JOY_BUTTON_DPAD_DOWN,true)
	input(JOY_BUTTON_A,true)
	if not game.choosing or game.info.selection.mode!="standard":
		return false
	input(KEY_ENTER)
	input(KEY_TAB)
	if game.operation!="standard" or not game.journal.eligible or game.course.clock()!=1:
		return false
	input(KEY_ESCAPE)
	game.signals.show()
	game._open_picker("standard")
	if game.signals.visible:
		return false
	input(KEY_ESCAPE)
	input(KEY_HOME)
	if not game.home.visible or game.course.clock()!=0:
		return false
	input(KEY_DOWN)
	input(KEY_DOWN)
	input(KEY_ENTER)
	if not game.history.visible or not game.history.summary.contains("Abandoned"):
		return false
	input(KEY_ESCAPE)
	if not game.home.visible or game.history.visible:
		return false
	input(KEY_ENTER)
	if not game.history.visible:
		return false
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(1700,980)
	game._input(click)
	return game.home.visible and not game.history.visible

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS home navigation" if ok else "FAIL home navigation"," ",game.course.clock())
	await game.silence()
	quit(0 if ok else 1)
