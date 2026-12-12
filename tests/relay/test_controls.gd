extends SceneTree
## Synthetic player inputs through the lab root. No external device claims.
var game
var failed := false

func _initialize():
	call_deferred("_test")

func expect(value: bool, title: String):
	if not value:
		failed = true
		print("FAIL ",title)

func key(code: Key):
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	game._input(e)
	game._physics_process(1.0/60)

func pad(code: JoyButton):
	var e := InputEventJoypadButton.new()
	e.pressed = true
	e.button_index = code
	game._input(e)
	game._physics_process(1.0/60)

func _test():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	expect(game.course.clock()==0 and game.course.world.ok,"waiting")
	var digest: String = game.course.kernel.digest()
	key(KEY_SPACE)
	expect(game.course.state.player.dodgeTicks==18,"keyboard dodge")
	key(KEY_ESCAPE)
	var frozen: String = game.course.kernel.digest()
	for i in 10:
		game._physics_process(1.0/60)
	expect(game.gate.paused and game.course.kernel.digest()==frozen,"pause freezes")
	key(KEY_ESCAPE)
	game._physics_process(1.0/60)
	expect(not game.gate.paused and game.course.clock()==2,"resume")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game._physics_process(1.0/60)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	game._physics_process(1.0/60)
	expect(game.course.clock()==2 and game.gate.paused,"regaining focus does not restart")
	pad(JOY_BUTTON_START)
	expect(not game.gate.paused and game.info.pad,"pad resume")
	pad(JOY_BUTTON_Y)
	expect(game.course.kernel.digest()==digest,"pad retry")
	pad(JOY_BUTTON_A)
	expect(game.course.state.player.dodgeTicks==18,"pad dodge")
	key(KEY_R)
	expect(game.course.kernel.digest()==digest,"keyboard retry")
	key(KEY_M)
	expect(game.cues.muted,"toggle mute")
	for clip in game.cues.clips.values():
		expect(clip.data.size()>100 and clip.data.has(0) and clip.data.has(1),"nonempty PCM")
	key(KEY_M)
	expect(not game.cues.muted,"restore sound")
	key(KEY_SPACE)
	await game.silence()
	expect(game.leaving,"controlled exit")
	game.queue_free()
	await process_frame
	if not failed:
		print("PASS relay controls")
	quit(1 if failed else 0)
