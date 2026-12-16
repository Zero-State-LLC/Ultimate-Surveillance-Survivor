extends RefCounted
## Gameplay bindings only. Pause, recovery and menu navigation stay with the shell.
const KEYS := {
	"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D,
	"dodge": KEY_SPACE, "target": KEY_TAB, "interact": KEY_E,
	"accept": KEY_Y, "decline": KEY_J, "exit": KEY_V,
}
const ACTIONS := ["up", "down", "left", "right", "dodge", "target", "interact", "accept", "decline", "exit"]
const BUTTONS := {
	"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
	"dodge": JOY_BUTTON_A, "target": JOY_BUTTON_X, "interact": JOY_BUTTON_RIGHT_SHOULDER,
	"accept": JOY_BUTTON_LEFT_STICK, "decline": JOY_BUTTON_B, "exit": JOY_BUTTON_LEFT_SHOULDER,
}
const LABELS := {
	JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_LEFT_STICK: "L3",
}
var _keys := KEYS.duplicate()
var _buttons := BUTTONS.duplicate()


func key(action: String) -> int:
	return _keys.get(action, KEY_NONE)


func button(action: String) -> int:
	return _buttons.get(action, JOY_BUTTON_INVALID)


func label(action: String, pad: bool) -> String:
	if pad:
		return LABELS.get(button(action), "")
	if action not in _keys:
		return ""
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(key(action))
	var layout := DisplayServer.keyboard_get_keycode_from_physical(key(action))
	return OS.get_keycode_string(layout if layout else key(action))


func movement(pad: bool) -> String:
	if pad:
		return "Stick"
	var layout := "".join(["up","left","down","right"].map(func(action): return label(action,false)))
	return layout if layout.length()==4 else "Arrows"


func _code(event: InputEvent) -> int:
	if not event or not event.is_pressed() or event.is_echo():
		return -1
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode else event.keycode
	if event is InputEventJoypadButton:
		return event.button_index
	return -1


func action_for(event: InputEvent) -> String:
	var mapping := _buttons if event is InputEventJoypadButton else _keys
	var action: Variant = mapping.find_key(_code(event))
	return action if action != null else ""


func _allowed(code: int, pad: bool) -> bool:
	if pad:
		return code in LABELS
	if code in [KEY_Q, KEY_R, KEY_P, KEY_N, KEY_M]:
		return false
	return (KEY_A <= code and code <= KEY_Z) or (KEY_0 <= code and code <= KEY_9) or code in [
		KEY_TAB, KEY_SPACE, KEY_SHIFT, KEY_CTRL, KEY_COMMA, KEY_PERIOD,
		KEY_SLASH, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_MINUS, KEY_EQUAL,
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH,
	]


func capture(action: String, event: InputEvent) -> bool:
	var mapping := _buttons if event is InputEventJoypadButton else _keys
	if action not in mapping or not _allowed(_code(event), event is InputEventJoypadButton):
		return false
	var previous := action_for(event)
	if previous:
		mapping[previous] = mapping[action]
	mapping[action] = _code(event)
	return true


func reset() -> void:
	_keys = KEYS.duplicate()
	_buttons = BUTTONS.duplicate()


func preferences() -> Dictionary:
	return {"keys_map": _keys.duplicate(), "pad_map": _buttons.duplicate()}


func _checked(raw: Variant, pad: bool) -> Dictionary:
	if not raw is Dictionary or raw.size() != ACTIONS.size():
		return {}
	var result := {}
	for action in ACTIONS:
		var code: Variant = raw.get(action)
		# JSON returns floats. Only exact, allowlisted button and key numbers survive.
		if not (code is int or code is float) or not (0 <= code and code <= 0xffffff) or int(code) != code:
			return {}
		if not _allowed(int(code), pad) or result.find_key(int(code)) != null:
			return {}
		result[action] = int(code)
	return result


func restore(data: Dictionary) -> bool:
	var keys := _checked(data.get("keys_map"), false)
	var buttons := _checked(data.get("pad_map"), true)
	if keys.is_empty() or buttons.is_empty() or data.size() != 2:
		return false
	_keys = keys
	_buttons = buttons
	return true


const ARROWS := {"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT}


func held(action: String, device: int = -1, ignore_a: bool = false) -> bool:
	if action not in _keys:
		return false
	if device < 0:
		return Input.is_physical_key_pressed(key(action)) or (action in ARROWS and Input.is_key_pressed(ARROWS[action]))
	var code := button(action)
	return not (ignore_a and code == JOY_BUTTON_A) and Input.is_joy_button_pressed(device, code)


func axes(device: int = -1, ignore_a: bool = false) -> Vector2i:
	var x := int(held("right", device, ignore_a)) - int(held("left", device, ignore_a))
	var z := int(held("down", device, ignore_a)) - int(held("up", device, ignore_a))
	if x or z or device < 0:
		return Vector2i(x, z) * 127
	var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	if stick.length() <= 0.18:
		return Vector2i.ZERO
	return Vector2i((stick.normalized() * minf(1.0, (stick.length() - 0.18) / 0.82) * 127).round())
