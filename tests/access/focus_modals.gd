extends SceneTree
## #26/#28 A02. Focus loss / resume across Settings, Picker, Controls remapping,
## 200% active play, and Upgrade offers through the public main.tscn seam.
const Archive := preload("res://archive.gd")
var game


func _initialize():
	call_deferred("_run")


func key(code: Key, pressed: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key):
	key(code, true)
	key(code, false)
	game._physics_process(1.0 / 60)


func tap_pad(code: JoyButton):
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0 / 60)


func mouse(down: bool, at: Vector2):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_screen_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func advance(count := 1):
	for i in count:
		game._physics_process(1.0 / 60)


func large_text() -> String:
	var out := ""
	for child in game.large.find_children("*", "Label", true, false):
		if child.is_visible_in_tree():
			out += child.text + "\n"
	return out


func focus_out():
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)


func focus_in():
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)


func check() -> bool:
	# 1. Settings survive focus loss and save cleanly on Back/B (and gamepad B syncs Home prompts).
	if not game.home.visible:
		print("FAIL not on home")
		return false
	for i in 5:
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	if not game.options.visible:
		print("FAIL options did not open")
		return false
	tap(KEY_ENTER) # Text size -> 200%
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_ENTER) # Captions -> Off
	focus_out()
	var opts_unfocused: bool = game.options.visible and game.options.values.enlarged and not game.options.values.captions
	focus_in()
	tap_pad(JOY_BUTTON_B)
	var saved: Dictionary = Archive.new().load().get("preferences", {}).get("settings", {})
	var opts_saved: bool = not game.options.visible and game.home.visible and game.home.pad and saved.get("enlarged", false) and not saved.get("captions", true)
	if not (opts_unfocused and opts_saved):
		print("FAIL settings focus ", [opts_unfocused, opts_saved, game.home.pad, saved])
		return false

	# 2. Setup Picker preserves choices and cancels pending launch cleanly on FOCUS_OUT.
	for i in 4:
		tap(KEY_UP) # row 1 = Quick
	tap(KEY_ENTER)
	tap(KEY_RIGHT) # kit -> 1
	tap(KEY_RIGHT) # kit -> 2 (Afterimage)
	tap(KEY_DOWN) # difficulty -> 2 (Hard)
	focus_out()
	var picker_kept: bool = game.choosing and game.from_title and not game.home.visible and game._selection.kit == 2 and game._selection.difficulty == 2
	focus_in()
	# Queue launch via raw press without advancing _physics_process, then lose focus immediately.
	key(KEY_ENTER, true)
	key(KEY_ENTER, false)
	focus_out()
	var launch_cancelled: bool = not game.launching and game.choosing and game.from_title and game.course.clock() == 0
	focus_in()
	if not (picker_kept and launch_cancelled):
		print("FAIL picker focus ", [picker_kept, launch_cancelled, game.choosing, game.from_title, game.home.visible])
		return false

	# 3. Controls remapping cancels listening cleanly on FOCUS_OUT without kicking user out or losing edits.
	tap(KEY_K)
	for i in 4:
		tap(KEY_DOWN) # row 4 = dodge
	tap(KEY_ENTER)
	tap(KEY_Z) # remap dodge -> Z (not yet saved to archive)
	tap(KEY_ENTER) # start listening again
	if not game._selection.get("listening", false):
		print("FAIL not listening")
		return false
	focus_out()
	var text_unfocused := large_text()
	var remap_safe: bool = (
		game.choosing
		and game._selection.has("row")
		and game._selection.row == 4
		and not game._selection.listening
		and game.controls.key("dodge") == KEY_Z
		and "Esc or Start    Cancel" not in text_unfocused
		and "Save and back" in text_unfocused
	)
	focus_in()
	tap(KEY_X) # must NOT remap dodge because listening was cancelled
	var not_captured: bool = game.controls.key("dodge") == KEY_Z
	tap(KEY_ESCAPE) # save controls and return to picker
	var saved_keys: Dictionary = Archive.new().load().get("preferences", {}).get("controls", {}).get("keys_map", {})
	var remap_saved: bool = game.choosing and not game._selection.has("row") and saved_keys.get("dodge", -1) == KEY_Z
	if not (remap_safe and not_captured and remap_saved):
		print("FAIL remap focus ", [remap_safe, not_captured, remap_saved, game._selection, saved_keys.get("dodge", -1)])
		return false

	# 4. Active play at 200%: FOCUS_OUT immediately renders "Run paused" while unfocused, and held key blocks resume.
	tap(KEY_ESCAPE) # return to home
	if not game.home.visible:
		print("FAIL picker did not return home")
		return false
	# Open Quick picker -> cycle through Tutorial (resets Chorus/Assist) to Workshop -> select Civic Pulse/Normal.
	tap(KEY_ENTER)
	for i in 5: # quick -> standard -> daily -> tutorial -> patrol -> workshop
		tap(KEY_TAB)
	tap(KEY_LEFT) # Civic Pulse (kit 0)
	tap(KEY_UP) # Hard (difficulty 2)
	tap(KEY_UP) # Normal (difficulty 1)
	tap(KEY_ENTER)
	advance(1)
	if not game.enlarged or not game.large.visible or game.choosing:
		print("FAIL workshop launch ", [game.enlarged, game.large.visible, game.choosing])
		return false
	key(KEY_W, true)
	advance(5)
	var before_pause: int = game.course.clock()
	focus_out()
	var paused_immediately: bool = game.gate.paused and "Run paused" in large_text()
	focus_in()
	tap(KEY_ESCAPE) # W still held -> must stay paused!
	var held_blocked: bool = game.gate.paused and game.course.clock() == before_pause
	key(KEY_W, false)
	advance(1) # neutral frame
	tap(KEY_ESCAPE) # resume
	advance(2)
	var resumed_cleanly: bool = not game.gate.paused and game.course.clock() > before_pause
	if not (paused_immediately and held_blocked and resumed_cleanly):
		print("FAIL active 200% focus ", [paused_immediately, held_blocked, resumed_cleanly])
		return false

	# 5. Upgrade Offer screen: FOCUS_OUT with held click & Enter preserves offer safely without auto-picking.
	tap(KEY_TAB)
	var was_muted: bool = game.cues.muted
	game.cues.muted = true
	for i in 800:
		if game._offered():
			break
		advance(1)
	game.cues.muted = was_muted
	if not game._offered():
		print("FAIL no offer reached")
		return false
	var offer_tick: int = game.course.clock()
	mouse(true, Vector2(920, 620))
	key(KEY_ENTER, true)
	focus_out()
	var offer_paused: bool = game.gate.paused and not game.confirm and not game.pointer_confirm and game._offered() and "Run paused" in large_text()
	focus_in()
	advance(3)
	var offer_held_safe: bool = game.gate.paused and game._offered() and game.course.clock() == offer_tick
	key(KEY_ENTER, false)
	mouse(false, Vector2(920, 620))
	advance(1) # neutral while paused
	tap(KEY_ESCAPE) # unpause back to offer
	var offer_restored: bool = not game.gate.paused and game._offered() and game.course.clock() == offer_tick
	advance(1) # neutral on offer
	tap(KEY_ENTER) # confirm choice
	var offer_picked: bool = not game._offered() and game.course.state.build.branch != "" and game.course.clock() == offer_tick
	if not (offer_paused and offer_held_safe and offer_restored and offer_picked):
		print("FAIL offer focus ", [offer_paused, offer_held_safe, offer_restored, offer_picked])
		return false
	return true


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS focus modals" if ok else "FAIL focus modals")
	if not game.leaving:
		await game.silence()
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
