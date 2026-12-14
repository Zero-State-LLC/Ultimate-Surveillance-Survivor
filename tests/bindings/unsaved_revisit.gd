extends SceneTree
## #28 A02. Controls remapping on an unavailable profile must require two Back
## presses with a Session-only notice on every visit and after any new edit.
var game


func _initialize():
	call_deferred("_run")


func tap(code: Key):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0 / 60)


func check() -> bool:
	if not game.home.visible:
		return false
	tap(KEY_DOWN) # Quick
	tap(KEY_ENTER)
	if not game.choosing:
		return false
	# First visit: 1st Esc warns, 2nd Esc leaves.
	tap(KEY_K)
	tap(KEY_ESCAPE)
	var first_warn: bool = game._selection.has("row") and "Session only" in game._selection.get("notice", "")
	tap(KEY_ESCAPE)
	var first_left: bool = game.choosing and not game._selection.has("row")
	# Revisit: unsaved flag must be cleared so 1st Esc warns again!
	tap(KEY_K)
	tap(KEY_ESCAPE)
	var revisit_warn: bool = game._selection.has("row") and "Session only" in game._selection.get("notice", "")
	# Editing a binding resets unsaved so next Esc retries saving & warns again.
	tap(KEY_ENTER)
	tap(KEY_Z)
	tap(KEY_ESCAPE)
	var after_edit_warn: bool = game._selection.has("row") and "Session only" in game._selection.get("notice", "") and game.controls.key("up") == KEY_Z
	tap(KEY_ESCAPE)
	var second_left: bool = game.choosing and not game._selection.has("row")
	return first_warn and first_left and revisit_warn and after_edit_warn and second_left


func _run():
	if DirAccess.dir_exists_absolute("user://ultimate-v3") or DirAccess.make_dir_recursive_absolute("user://ultimate-v3/generation-1") != OK:
		quit(2)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS bindings unsaved revisit" if ok else "FAIL bindings unsaved revisit")
	if not game.leaving:
		await game.silence()
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
