extends SceneTree
## Close while the capture coroutine is waiting for its first warmup frame.
func _initialize():
	run.call_deferred()

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	if not game.shooting or game.course.clock()!=1140 or game.leaving:
		quit(1)
		return
	print("PROBE crossing close at warmup 1140")
	game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await create_timer(1.5).timeout
	quit(1)
