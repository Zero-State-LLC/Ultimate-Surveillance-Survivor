extends SceneTree

const Options := preload("res://options.gd")
var failed := false


func check(ok: bool, problem: String):
	if not ok:
		print("FAIL ", problem)
		failed = true


func _initialize():
	call_deferred("_test")


func _test():
	var defaults := Options.checked(null)
	check(defaults == {"enlarged":false,"reduced":false,"captions":true,"contrast":false,
		"ghost":true,"rumble":false,"quality":"performance","mix":[100,100,100]}, "fresh settings")
	var custom := defaults.duplicate(true)
	custom.merge({"captions":false,"rumble":true,"quality":"high","mix":[75,50,0]},true)
	check(Options.checked(JSON.parse_string(JSON.stringify(custom))) == custom,"settings round trip")
	var isolated := Options.checked(custom)
	isolated.mix[0] = 25
	check(custom.mix[0] == 75,"caller mix aliased")
	for change in [{"mix": [0,0]}, {"mix":[-25,0,0]}, {"mix":[100,112,0]}, {"mix":[true,0,0]},
			{"mix":[0,0,25.2]}, {"rumble":1}, {"ghost":null}, {"quality":"ultra"}, {"unknown": 1}]:
		var bad := custom.duplicate(true)
		bad.merge(change,true)
		check(Options.checked(bad) == defaults, "malformed preference "+str(change))
	custom.erase("contrast")
	check(Options.checked(custom) == defaults, "incomplete preference")
	var keyboard := Options.new()
	var controller := Options.new()
	root.add_child(keyboard)
	root.add_child(controller)
	check(not keyboard.visible and not controller.visible, "closed initially")
	keyboard.open(defaults,false)
	controller.open(defaults,true)
	for row in 10:
		check(keyboard.event_action(_key(KEY_ENTER)) == "changed","keyboard confirm")
		check(controller.event_action(_pad(JOY_BUTTON_A)) == "changed","pad confirm")
		check(keyboard.values == controller.values,"device parity")
		check(keyboard.event_action(_key(KEY_DOWN)) == "", "keyboard browse")
		check(controller.event_action(_pad(JOY_BUTTON_DPAD_DOWN)) == "", "controller browse")
	check(keyboard.values == {"enlarged":true,"reduced":true,"captions":false,"contrast":true,
		"ghost":false,"rumble":true,"quality":"high","mix":[75,75,75]}, "each row changes independently")
	check(defaults.mix == [100,100,100], "live preview changed saved mix")
	keyboard.event_action(_key(KEY_UP))
	controller.event_action(_pad(JOY_BUTTON_DPAD_UP))
	keyboard.event_action(_key(KEY_LEFT))
	controller.event_action(_pad(JOY_BUTTON_DPAD_LEFT))
	check(keyboard.values.mix == [75,75,50] and controller.values == keyboard.values, "wrap and decrease")
	for i in 3:
		keyboard.event_action(_key(KEY_RIGHT))
		controller.event_action(_pad(JOY_BUTTON_DPAD_RIGHT))
	check(keyboard.values.mix == [75,75,100] and controller.values == keyboard.values, "cap volume")
	var echo := _key(KEY_ENTER)
	echo.echo = true
	var release := _pad(JOY_BUTTON_A)
	release.pressed = false
	check(keyboard.event_action(echo) == "" and controller.event_action(release) == "", "repeat or release")
	check(keyboard.event_action(_key(KEY_ESCAPE)) == "save", "keyboard return")
	check(controller.event_action(_pad(JOY_BUTTON_B)) == "save", "pad return")
	for large in [false,true]:
		var saved := defaults.duplicate(true)
		saved.enlarged = large
		keyboard.open(saved,false)
		var initial := screen(keyboard,large)
		# A zero-width first layout previously hid this help in the exported build.
		check(Options.HELP[0] in initial.replace("\n"," "), "initial description")
		for word in ["Text size","Reduced motion","Captions","High contrast","Personal best","Gamepad rumble",
				"Performance","Master","Effects","Music","Esc","Save"]:
			check(word in initial,"missing "+word)
		for row in 10:
			keyboard.event_action(_pad(JOY_BUTTON_DPAD_DOWN))
			check("D-pad" in screen(keyboard,large),"controller hints")
			if row < 9:
				keyboard.event_action(_key(KEY_ENTER))
				screen(keyboard,large)
		keyboard.set_error("Profile unavailable")
		check("Profile unavailable" in screen(keyboard,large),"save failure")
		keyboard.open(saved,true)
		check("Profile unavailable" not in screen(keyboard,large),"stale failure")
	print("FAIL access options" if failed else "PASS access options")
	quit(1 if failed else 0)


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func _pad(code: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	return event


func screen(view: Control, large: bool) -> String:
	var text := ""
	var occupied := []
	for line in view.find_children("*","Label",true,false):
		if not line.is_visible_in_tree():
			continue
		var bounds: Rect2 = line.get_global_rect()
		var px: int = line.get_theme_font_size("font_size")
		var font: Font = line.get_theme_font("font")
		if not line.text.is_empty():
			if bounds.position.x==1200 and bounds.position.y>=392 and bounds.position.y<920:
				check(line.autowrap_mode==TextServer.AUTOWRAP_OFF and font.get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=bounds.size.x, "help must fit its drawn row")
			check(line.get_visible_line_count()>0,"no visible lines "+line.text)
		var measured := font.get_multiline_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,bounds.size.x,px)
		check(px >= (36 if large else 18),"small text "+line.text)
		check(measured.x <= bounds.size.x and measured.y <= bounds.size.y,"clipped "+line.text)
		check(Rect2(0,0,1920,1080).encloses(bounds),"outside "+line.text)
		for previous in occupied:
			check(not bounds.intersects(previous),"overlap "+line.text)
		occupied.append(bounds)
		text += line.text+"\n"
	return text
