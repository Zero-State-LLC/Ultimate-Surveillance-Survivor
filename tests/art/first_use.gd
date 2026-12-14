extends SceneTree
## #28 A02. Title actions through the public Home input boundary.
const Home := preload("res://home.gd")


func _initialize():
	call_deferred("_run")


func press(home: Home, code: int, pad: bool) -> String:
	var event: InputEvent
	if pad:
		event = InputEventJoypadButton.new()
		event.button_index = code
	else:
		event = InputEventKey.new()
		event.keycode = code
	event.pressed = true
	return home.event_action(event)


func check(profile: Dictionary, pad: bool) -> bool:
	var home := Home.new()
	root.add_child(home)
	home.open(profile,"2026-12-13",pad)
	var accept: int = JOY_BUTTON_A if pad else KEY_ENTER
	var back: int = JOY_BUTTON_B if pad else KEY_ESCAPE
	if press(home,accept,pad)!="tutorial":
		return false
	press(home,JOY_BUTTON_DPAD_UP if pad else KEY_UP,pad)
	if press(home,accept,pad)!="":
		return false
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	# Returning to the game must never complete the old confirmation.
	if press(home,accept,pad)!="":
		print("FAIL stale quit confirmation ",pad)
		return false
	press(home,back,pad)
	var valid := press(home,accept,pad)=="" and press(home,accept,pad)=="quit"
	home.free()
	return valid


func _run():
	for profile in [{},{"receipts":[],"unlocks":{}}]:
		for pad in [false,true]:
			if not check(profile,pad):
				print("FAIL first use")
				quit(1)
				return
	print("PASS first use")
	quit()
