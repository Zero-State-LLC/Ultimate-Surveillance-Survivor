extends "launch.gd"
## R3-Home A01 A02 A11 A14. The private title frames a live hero and a real reader.
func check() -> bool:
	if not game.home.visible or not game.civic_rules: return false
	var cam: Camera3D = game.city._camera
	var feet: Vector3 = game.city._actor.position
	var actor := cam.unproject_position(feet)
	var hood := cam.unproject_position(feet+Vector3.UP*1.94)
	var optic := cam.unproject_position(game.info.lenses["71"])
	var open := Rect2(1010,140,894,817)
	if not open.has_point(actor) or not open.has_point(hood) or actor.y-hood.y<455 or not open.has_point(optic):
		print("Underframed ",[actor,hood,optic])
		return false
	if optic.x>hood.x-120 or game.home.CONTENT.has_point(hood) or game.home.CONTENT.has_point(actor):
		return false
	var click := InputEventMouseButton.new()
	click.position = game.home.CONTENT.get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	if game.home.event_action(click)!="content": return false
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	if game.operation!="standard":return false
	game._show_state()
	return game.city._camera.environment==null and game.city._camera.position.is_equal_approx(game.city._actor.position+game.VIEW)

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS R3 title" if ok else "FAIL R3 title")
	await game.silence()
	quit(0 if ok else 1)
