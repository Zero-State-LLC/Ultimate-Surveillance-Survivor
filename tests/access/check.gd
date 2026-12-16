extends SceneTree
## Use Godot's input queue to exercise short taps and held levels across ticks.
var game


func _initialize():
	call_deferred("_play")


func key(code: Key, pressed: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func advance(count := 1):
	for i in count:
		game._physics_process(1.0 / 60)


func tap(code: Key):
	key(code, true)
	key(code, false)
	advance()


func _play():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	if not game.has_method("_access"):
		print("FAIL unavailable settings")
		await game.silence()
		quit(1)
		return
	tap(KEY_TAB)
	tap(KEY_ESCAPE)
	var digest: String = game.course.kernel.digest()
	for code in [KEY_T,KEY_C,KEY_H,KEY_F,KEY_M]:
		tap(code)
	var changed: bool = game.large.visible and game.reduced and not game.captions and game.quality=="high" and game.cues.muted
	var frozen: bool = game.gate.paused and game.course.kernel.digest()==digest
	tap(KEY_C)
	tap(KEY_ESCAPE)
	advance(3)
	var resumed: bool = game.course.clock()>1 and game.captions and game.large.visible
	tap(KEY_R)
	var retry: bool = game.large.visible and game.reduced and game.cues.muted and game.course.clock()==0
	await game.silence()
	game.queue_free()
	await process_frame
	if not (changed and frozen and resumed and retry):
		print("FAIL settings ",[changed,frozen,resumed,retry])
		quit(1)
		return
	print("PASS settings")
	quit()
