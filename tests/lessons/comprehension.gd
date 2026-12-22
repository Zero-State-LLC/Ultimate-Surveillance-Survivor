extends SceneTree
## #26/#28 A01/A02. Field training gives truthful guidance on Lockdown vs Death
## and Numpad Enter matches main Enter across Title, Setup, Controls and Pause.
const Lessons := preload("res://lessons.gd")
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


func check_lessons() -> bool:
	var coach := Lessons.new()
	var base := {
		"tick": 500, "terminal": "lockdown",
		"player": {"cooldownTicks": 0},
		"contact": {"cameras": [{"contact": true}], "exposure": 900},
		"pulse": {"hp": 100, "sync": false},
		"build": {"pending": "", "branch": ""},
		"extraction": {"active": "", "routes": []},
		"contracts": {"core": "cache", "hold": 0, "waves": 0},
		"gates": ["open", "quick"],
	}
	for exposure in [900, 950]:
		base.contact.exposure = exposure
		for pad in [false, true]:
			var copy := coach.hint(base, pad)
			var lines := copy.split("\n")
			if copy.contains("Out of HP") or not copy.contains("Exposure") or not copy.contains(str(exposure)) or copy.contains("1000"):
				print("FAIL lockdown lesson misleading: ", copy)
				return false
			if lines.size() > 2 or lines[0].length() > 46 or lines[-1].length() > 46:
				print("FAIL lockdown lesson oversize: ", copy)
				return false
	base.terminal = "death"
	base.pulse.hp = 0
	if not coach.hint(base, false).contains("Out of HP"):
		print("FAIL death lesson changed: ", coach.hint(base, false))
		return false
	return true


func check_civic_lessons() -> bool:
	var route := preload("res://route.gd").new()
	if not route.operation("quick","20261212","chorus","assist",false,true):
		return false
	var coach := Lessons.new()
	var s := route.state
	s.tick = 1200
	s.contracts.core = "pulse"
	# Quick may skip Transit. The Plaza strip must teach the same crossing.
	for strip in s.strips:
		s.player.merge({"surface":strip.surface,"x":strip.x0,"y":strip.y,"z":strip.z},true)
		coach.observe(s,[])
		var hint := coach.hint(s,false)
		for phrase in ["Cable Car","strip","Sidestep",strip.reader]:
			if phrase not in hint:
				print("FAIL crossing lesson ",strip.id," ",hint)
				return false
		for line in hint.split("\n"):
			if line.length()>46 or ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x>720:
				print("FAIL crossing lesson width ",line)
				return false
		var reader: Dictionary = s.nodes.nodes.filter(func(n): return n.id==strip.reader).front()
		reader.status = "suppressed"
		if "Cable Car" in coach.hint(s,false):
			print("FAIL teaching a shut reader")
			return false
		reader.status = "active"
	# The Plaza Relay lies in the overlap. Leaving one lens still leaves
	# another with contact. Never announce a break at the first edge.
	s.player.merge({"surface":"23","x":0,"z":1536},true)
	var pair: Array = s.contact.cameras.filter(func(c): return c.surface=="23")
	for camera in pair:
		camera.contact = true
	coach.observe(s,[])
	if "both" not in coach.hint(s,true) or "Camera contact" not in coach.hint(s,false):
		print("FAIL overlap lesson ",coach.hint(s,false))
		return false
	s.player.x = 769
	pair[0].contact = false
	coach.observe(s,[])
	if "Camera contact" not in coach.hint(s,false) or "both" in coach.hint(s,true):
		print("FAIL first edge ",coach.hint(s,false))
		return false
	s.player.z = 1793
	pair[1].contact = false
	coach.observe(s,[])
	if "Contact broken" not in coach.hint(s,false):
		print("FAIL last edge ",coach.hint(s,false))
		return false
	return true


func check_kp_enter() -> bool:
	if not game.home.visible:
		print("FAIL not on home")
		return false
	# Title row 0 (Field training) accepts Numpad Enter.
	tap(KEY_KP_ENTER)
	if not game.choosing or game.info.selection.get("mode") != "tutorial":
		print("FAIL home KP_ENTER ", [game.choosing, game.info.selection])
		return false
	# Controls remapping accepts Numpad Enter to start capture.
	tap(KEY_K)
	tap(KEY_KP_ENTER)
	if not game._selection.get("listening", false):
		print("FAIL controls KP_ENTER")
		return false
	tap(KEY_ESCAPE) # cancel listening
	tap(KEY_ESCAPE) # save & back to picker
	# Picker accepts Numpad Enter to launch.
	tap(KEY_KP_ENTER)
	game._physics_process(1.0 / 60)
	if game.choosing or game.operation != "tutorial":
		print("FAIL picker KP_ENTER ", [game.choosing, game.operation])
		return false
	# Pause and resume with Numpad Enter.
	tap(KEY_ESCAPE)
	if not game.gate.paused:
		print("FAIL did not pause")
		return false
	game._physics_process(1.0 / 60) # neutral frame
	tap(KEY_KP_ENTER)
	return not game.gate.paused


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check_lessons() and check_civic_lessons() and check_kp_enter()
	print("PASS lesson comprehension and kp_enter" if ok else "FAIL lesson comprehension and kp_enter")
	if not game.leaving:
		await game.silence()
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
