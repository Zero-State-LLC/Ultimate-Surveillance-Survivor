extends SceneTree
## #28 A02. Route keyboard input through the live title on an unreadable profile.

var game
func _initialize():
	call_deferred("run")

func press(code: int):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func verify() -> bool:
	if not game.home.visible or game.home.profile:
		return false
	for i in 4:
		press(KEY_DOWN)
	press(KEY_ENTER)
	if not game.history.visible or game.history.summary:
		return false
	press(KEY_ESCAPE)
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	if not game.enlarged:
		return false
	press(KEY_ESCAPE)
	if not game.options.visible or not game.unsaved:
		return false
	press(KEY_ESCAPE)
	if not game.home.visible:
		return false
	press(KEY_DOWN)
	press(KEY_ENTER)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	press(KEY_ENTER)
	return game.home.visible and not game.leaving and game.home.confirm_quit and game.course.clock()==0

func run():
	if DirAccess.dir_exists_absolute("user://ultimate-v3") or DirAccess.make_dir_recursive_absolute("user://ultimate-v3/generation-1") != OK:
		quit(2)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var ok := verify()
	print("PASS first use session only and keyboard focus" if ok else "FAIL first use")
	if not game.leaving:
		await game.silence()
	quit(0 if ok else 1)
