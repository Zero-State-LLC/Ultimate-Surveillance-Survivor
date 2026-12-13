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
	input(KEY_P)
	input(KEY_K)
	for i in 4:
		input(KEY_DOWN)
	input(KEY_ENTER)
	input(KEY_Z)
	input(JOY_BUTTON_A,true)
	input(JOY_BUTTON_X,true)
	input(KEY_ESCAPE)
	input(KEY_ESCAPE)
	input(KEY_SPACE)
	if game.course.clock()!=0:
		return false
	input(KEY_Z)
	if not game.course.state.player.cooldownTicks:
		return false
	var prefs := preload("res://archive.gd").new().load()
	var map := preload("res://bindings.gd").new()
	if not map.restore(prefs.preferences.controls) or map.key("dodge")!=KEY_Z or map.button("target")!=JOY_BUTTON_A:
		return false
	await physics_frame
	await process_frame
	input(KEY_R)
	input(JOY_BUTTON_X,true)
	return game.course.state.player.cooldownTicks>0
func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := await check()
	print("PASS binding menu" if ok else "FAIL binding menu"," ",game.course.clock())
	await game.silence()
	quit(0 if ok else 1)
