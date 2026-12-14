extends SceneTree

const Bindings := preload("res://bindings.gd")


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _button(code: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	event.device = 3
	return event


func _initialize() -> void:
	var bindings := Bindings.new()
	if bindings.action_for(_key(KEY_SPACE)) != "dodge" or bindings.action_for(_button(JOY_BUTTON_A)) != "dodge":
		push_error("Both default dodge buttons must work on a fresh install")
		quit(1)
		return
	var physical := _key(KEY_E)
	physical.keycode = KEY_F
	if not bindings.capture("dodge", physical) or bindings.action_for(physical) != "dodge" \
			or bindings.action_for(_key(KEY_SPACE)) != "interact" or bindings.button("dodge") != JOY_BUTTON_A:
		push_error("A physical key conflict must swap both actions on keyboard only")
		quit(1)
		return
	if not bindings.capture("exit", _button(JOY_BUTTON_DPAD_UP)) \
			or bindings.action_for(_button(JOY_BUTTON_LEFT_SHOULDER)) != "up" \
			or bindings.label("exit", true) != "D-Up" or bindings.key("exit") != KEY_V:
		push_error("Controller swap must preserve keyboard and report current labels")
		quit(1)
		return
	var release := _key(KEY_E)
	release.pressed = false
	var echo := _key(KEY_E)
	echo.echo = true
	for reserved in [_key(KEY_ESCAPE), _key(KEY_ENTER), _key(KEY_R), _key(KEY_Q),
			_key(KEY_P), _key(KEY_UP), _key(KEY_M), _key(KEY_N), _button(JOY_BUTTON_START),
			_button(JOY_BUTTON_Y), _button(JOY_BUTTON_BACK), _button(JOY_BUTTON_RIGHT_STICK),
			InputEventMouseButton.new(), release, echo]:
		if bindings.capture("dodge", reserved) or bindings.action_for(reserved) != "":
			push_error("Recovery controls, releases and repeats must never remap")
			quit(1)
			return
	if bindings.capture("pause", _key(KEY_G)) or not bindings.capture("interact", _key(KEY_G)) \
			or bindings.action_for(_key(KEY_G)) != "interact" or bindings.label("interact", false) != "G":
		push_error("Capture must accept unused keys only for known gameplay actions")
		quit(1)
		return
	var prefs := bindings.preferences()
	bindings.reset()
	if bindings.key("dodge") != KEY_SPACE or bindings.button("exit") != JOY_BUTTON_LEFT_SHOULDER \
			or not bindings.restore(JSON.parse_string(JSON.stringify(prefs))) or bindings.preferences() != prefs:
		push_error("Controls must survive reset and a serialized settings round trip")
		quit(1)
		return
	var wrong := prefs.duplicate(true)
	wrong.keys_map.up = KEY_Z
	for malformed in [JOY_BUTTON_START, JOY_BUTTON_A, -1, true, 3.25, "4", null]:
		wrong.pad_map.target = malformed
		if bindings.restore(wrong) or bindings.preferences() != prefs:
			push_error("Invalid pad map must not partially apply a keyboard layout")
			quit(1)
			return
	wrong = prefs.duplicate(true)
	wrong.keys_map.erase("dodge")
	if bindings.restore(wrong) or bindings.restore({}) or bindings.preferences() != prefs:
		push_error("Incomplete mappings should be ignored")
		quit(1)
		return
	prefs.keys_map.up = KEY_K
	if bindings.key("up") != KEY_W:
		push_error("Stored controls should be isolated from live mapping")
		quit(1)
		return
	var press := _key(KEY_G)
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	if not bindings.held("interact") or bindings.held("interact", 3):
		push_error("Keyboard hold must sample the new physical key only")
		quit(1)
		return
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	var pad := _button(JOY_BUTTON_A)
	bindings.capture("left", pad)
	Input.parse_input_event(pad)
	Input.flush_buffered_events()
	if bindings.held("interact") or bindings.axes(3) != Vector2i(-127, 0) \
			or bindings.axes(3, true) != Vector2i.ZERO or bindings.axes(1) != Vector2i.ZERO:
		push_error("A remapped confirm must not leak into movement or another device")
		quit(1)
		return
	pad = pad.duplicate()
	pad.pressed = false
	Input.parse_input_event(pad)
	Input.flush_buffered_events()
	print("PASS bindings")
	quit()
