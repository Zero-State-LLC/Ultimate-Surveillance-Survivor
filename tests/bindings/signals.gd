extends SceneTree


func _initialize() -> void:
	var run := preload("res://route.gd").new()
	if not run.contracts("20261212", "chorus", "assist"):
		push_error("Contract fixture unavailable")
		quit(1)
		return
	var hud = preload("res://signals.gd").new()
	root.add_child(hud)
	var frame := run.state
	hud.present(frame, [], false, false)
	if "WASD" not in hud.captions().get("hints", ""):
		push_error("Movement hints must be available to the HUD")
		quit(1)
		return
	var remaps := {"up": KEY_I, "interact": KEY_K, "target": KEY_T, "accept": KEY_H, "decline": KEY_G, "exit": KEY_O}
	for action in remaps:
		var event := InputEventKey.new()
		event.pressed = true
		event.physical_keycode = remaps[action]
		hud.bindings.capture(action, event)
	var text: Dictionary = hud.captions()
	if "IASD" not in text.hints or "T / LMB" not in text.hints or "Hold K" not in text.action \
			or "K + T / LMB" not in text.action or "H   Accept" not in text.side or "G   Decline" not in text.side:
		push_error("Keyboard prompts disagree with the active bindings")
		quit(1)
		return
	var route := {"kind": "roof", "required": 120, "pressure": 1}
	# Fixtures can use a boolean, while an actual route uses an empty ID.
	for inactive in [false,""]:
		frame.extraction = {"routes": [route, route], "active": inactive}
		if "O   Switch guide" not in hud.captions().get("policy",""):
			push_error("Exit guide ignores the assigned key")
			quit(1)
			return
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_RIGHT_SHOULDER
	button.pressed = true
	hud.bindings.capture("target", button)
	hud.present(frame, [], true, false)
	text = hud.captions()
	if "RB   Cycle" not in text.hints or "Hold X" not in text.action or "X + RB" not in text.action \
			or "LB   Switch guide" not in text.get("policy","") or "L3   Accept" not in text.side:
		push_error("Controller prompts must reflect both sides of a conflict swap")
		quit(1)
		return
	print("PASS binding signals")
	quit()
