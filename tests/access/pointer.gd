extends SceneTree
var game


func _initialize():
	call_deferred("_run")


func click(x: int, y: int):
	var event := InputEventMouseButton.new()
	event.position = Vector2(x,y)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	game._input(event)


func picker(large: bool) -> bool:
	game.enlarged = large
	game.home.hide()
	game.info.show()
	game._open_picker("quick")
	game._show_state()
	click(1180 if large else 1050,211 if large else 380)
	if game._selection.kit != 2:
		return false
	if not large:
		click(710,380)
		if game._selection.kit != 2:
			return false
	click(1630 if large else 1320,211 if large else 380)
	if game._selection.kit != 2:
		return false
	var level: int = game._selection.difficulty
	click(530,631)
	if game._selection.difficulty != (level+1)%3:
		return false
	click(840,788 if large else 694)
	if game._selection.mode != "standard":
		return false
	var seed_before: String = game._selection.seed
	click(1630 if large else 1300,76 if large else 295)
	if game._selection.seed == seed_before:
		return false
	game._select_mode("daily")
	click(530,631)
	if game._selection.difficulty != 1:
		return false
	click(1700 if large else 1320,1000 if large else 795)
	if game.choosing or game.launching:
		return false
	game._open_picker("tutorial")
	click(1180 if large else 1050,211 if large else 380)
	click(530,631)
	if game._selection.kit != 1 or game._selection.difficulty != 0:
		return false
	click(750 if large else 825,1000 if large else 795)
	if not game.launching or game.choosing:
		return false
	game.launching = false
	return true


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := picker(false) and picker(true) and perk(false)
	await create_timer(0.18).timeout
	ok = ok and perk(true)
	await create_timer(0.18).timeout
	print("PASS access pointer" if ok else "FAIL access pointer")
	await game.silence()
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)


func mouse(down: bool, at: Vector2):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_screen_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tick():
	game._physics_process(1.0/60)


func perk(large: bool) -> bool:
	game.enlarged = large
	game.patrol = true
	game.workshop = true
	game.network = true
	game.difficulty = 0
	game.kit = 1
	if not game.reset():
		return false
	game.cues.set_gains(0,0,0)
	var at := Vector2(920,620 if large else 510)
	mouse(true,at)
	for leg in preload("../checkpoints/six.gd").TAPE:
		while game.course.clock() < leg[0] and not game._offered():
			game._advance({"moveX":127*leg[1],"moveZ":127*leg[2],"interact":leg[3],
				"dodge":leg[4],"targetCycle":false,"choiceId":null})
		if game._offered():
			break
	if not game._offered():
		return false
	game._show_state()
	var frozen: int = game.course.clock()
	var second: String = game.course.state.build.options[1]
	tick()
	tick()
	if not game._offered():
		return false
	mouse(false,at)
	tick()
	click(920,450 if large else 484)
	tick()
	if not game._offered() or game.cursor != 0:
		return false
	mouse(true,at)
	tick()
	var ok: bool = not game._offered() and game.course.state.build.branch == second
	tick()
	mouse(false,at)
	tick()
	if not ok or game.course.clock()!=frozen:
		print("FAIL fresh press or post-choice neutral ",large," ",game.course.state.build)
		return false
	tick()
	return game.course.clock() == frozen+1
