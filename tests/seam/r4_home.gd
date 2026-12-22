extends "launch.gd"
## A01 A02 A14. The approach is a title-only set. No additional live threat.
func check() -> bool:
	if not game.civic_rules or not game.home.visible: return false
	var env: Node3D = game.home._corner
	var car := env.get_node_or_null("LastCar") as Node3D
	var lamp := env.get_node_or_null("Trace") as Node3D
	if not car or not lamp or not car.is_visible_in_tree() or not lamp.is_visible_in_tree():
		print("FAIL crossing motif missing")
		return false
	var cam: Camera3D = game.city._camera
	var front := cam.unproject_position(car.global_position)
	var lens := cam.unproject_position(game.info.lenses["71"])
	if front.x<1020 or front.x>1335 or front.y<lens.y+170: return false
	if car in game.vendors.values(): return false
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	game._show_state()
	var retired := not is_instance_valid(env) or not env.is_visible_in_tree()
	return retired and game.city._camera.environment==null and game.operation=="standard" \
		and not game.city.find_children("LastCar","Node3D",true,false).any(func(n):return n.is_visible_in_tree())

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS R4 opening" if ok else "FAIL R4 opening")
	await game.silence()
	quit(0 if ok else 1)