extends SceneTree
## Drive actual scene input, focus, physics and camera at the viewport seam.

func _initialize() -> void:
	call_deferred("start")

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	root.push_input(event)

func tap(code: Key) -> void:
	key(code)
	key(code, false)

func start() -> void:
	var path := str(ProjectSettings.get_setting("application/run/main_scene"))
	if not ResourceLoader.exists(path):
		print("FAIL configured corridor scene missing")
		quit(1)
		return
	var scene = load(path).instantiate()
	root.add_child(scene)
	current_scene = scene
	var problem: String = await exercise(scene)
	if not problem.is_empty():
		print("FAIL ", problem)
		quit(1)
		return
	print("PASS controls, camera, focus, retry. Sending quit key.")
	tap(KEY_Q)
	await process_frame
	await process_frame
	print("FAIL quit key")
	quit(1)

func exercise(scene) -> String:
	var camera := root.get_camera_3d()
	if not camera or camera.position != Vector3(15,25,8) or camera.fov != 43.0:
		return "spawn camera"
	if not camera.is_current() or camera.near > 0.101 or camera.far != 130.0:
		return "camera projection"
	var initial: Dictionary = scene.snapshot()
	if initial.tick != 0 or initial.pos != Vector2(160,192) or Engine.physics_ticks_per_second != 60:
		return "spawn"
	key(KEY_W)
	tap(KEY_SPACE)
	await physics_frame
	await physics_frame
	var motion: Dictionary = scene.snapshot()
	if motion.active <= 0 or motion.pos.x >= 160 or motion.pos.y <= 192:
		return "camera-relative move and dodge"
	tap(KEY_ESCAPE)
	await physics_frame
	await physics_frame
	if scene.snapshot().tick != motion.tick or scene.status() != "paused":
		return "pause"
	tap(KEY_ESCAPE)
	await physics_frame
	await physics_frame
	if scene.snapshot().tick <= motion.tick:
		return "resume"
	tap(KEY_R)
	if scene.snapshot().tick != 0 or scene.snapshot().pos != initial.pos:
		return "same-seed retry"
	key(KEY_RIGHT)
	await physics_frame
	await physics_frame
	var arrow: Dictionary = scene.snapshot()
	if arrow.pos.x <= 160 or arrow.pos.y <= 192:
		return "arrow movement"
	root.focus_exited.emit()
	await physics_frame
	root.focus_entered.emit()
	await physics_frame
	if scene.status() != "paused" or scene.snapshot().tick != arrow.tick:
		return "automatic suspension"
	tap(KEY_ESCAPE)
	await physics_frame
	await physics_frame
	await physics_frame
	if scene.status() != "running" or scene.snapshot().pos != arrow.pos or scene.snapshot().tick <= arrow.tick:
		return "stuck key across focus loss"
	return ""
