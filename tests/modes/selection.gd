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

var date := "2026-12-13"

func check() -> bool:
	if not game.choosing or game.info.selection.seed!="18446744073709551615":
		return false
	input(KEY_ESCAPE)
	input(KEY_P)
	for i in 3:
		input(KEY_TAB)
	if game.info.selection.get("mode") != "quick":
		return false
	game.utc = func(): return date
	input(KEY_DOWN)
	input(KEY_RIGHT)
	input(KEY_G)
	var seed_value: String = game.info.selection.seed
	input(KEY_ENTER)
	var quick: Dictionary = game.course.state.identity
	if quick.mode!="quick" or quick.difficulty!="hard" or quick.seed!=seed_value or quick.seed==game.SEED:
		return false
	input(JOY_BUTTON_RIGHT_STICK,true)
	input(JOY_BUTTON_X,true)
	input(JOY_BUTTON_A,true)
	if game.course.state.identity.mode!="standard" or game.course.state.identity.seed!=seed_value:
		return false
	input(KEY_P)
	input(KEY_TAB)
	input(KEY_DOWN)
	input(KEY_G)
	if game.info.selection.difficulty!=1 or game.info.selection.date!=date:
		return false
	input(KEY_ENTER)
	var daily: Dictionary = game.course.state.identity
	if daily.mode!="daily" or daily.seed!="2921657041927289805" or daily.difficulty!="normal" or daily.loadout!=quick.loadout:
		return false
	date = "2026-12-14"
	input(KEY_Y)
	input(KEY_R)
	if game.course.state.identity!=daily or game.course.clock()!=0:
		return false
	input(KEY_P)
	input(KEY_ESCAPE)
	input(KEY_R)
	if game.course.state.identity!=daily:
		return false
	input(KEY_P)
	input(KEY_ENTER)
	return game.course.state.identity.seed==load("res://calendar.gd").seed(date)

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS mode selection" if ok else "FAIL mode selection"," ",game.course.clock())
	await game.silence()
	quit(0 if ok else 1)
