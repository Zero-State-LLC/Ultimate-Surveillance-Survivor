extends SceneTree
## #26/#28 A01/A02. Fresh-profile shell journey covering Field training (2x),
## Quick Hard defeat + hazard retry tip + same-seed retry, Quick Hard abandon +
## restart receipt persistence, Daily locked Normal + UTC midnight rollover, and
## critical cue survival under 200% text, high contrast, reduced motion, mute
## and captions.
const Calendar := preload("res://calendar.gd")
const Info := preload("res://overlay.gd")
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


func advance(count := 1):
	for i in count:
		game._physics_process(1.0 / 60)


func large_text() -> String:
	var out := ""
	for child in game.large.find_children("*", "Label", true, false):
		if child.is_visible_in_tree():
			out += child.text + "\n"
	return out


func check() -> bool:
	if not game.home.visible or not game.home.profile.get("receipts", []).is_empty():
		print("FAIL fresh home")
		return false

	# 1. Field training twice on fresh profile (never writes receipts).
	tap(KEY_ENTER) # row 0 = Field training
	tap(KEY_ENTER) # launch
	advance(1)
	if game.operation != "tutorial" or game.course.state.identity.loadout != "chorus":
		print("FAIL tutorial launch 1")
		return false
	key(KEY_W, true)
	advance(48)
	key(KEY_W, false)
	var saw_contact: bool = game.info.lesson.contains("Camera contact")
	key(KEY_S, true)
	advance(50)
	key(KEY_S, false)
	var broke_contact: bool = game.info.lesson.contains("Contact broken")
	# Retry -> 2nd Field training run on same fresh profile.
	tap(KEY_R)
	advance(1)
	var tut_retry: bool = game.operation == "tutorial" and game.course.clock() <= 1 and not DirAccess.dir_exists_absolute("user://ultimate-v3")
	if not (saw_contact and broke_contact and tut_retry):
		print("FAIL tutorial 2x ", [saw_contact, broke_contact, tut_retry])
		return false
	tap(KEY_ESCAPE)
	tap(KEY_HOME)

	# 2. Configure 200% text, reduced motion, captions ON, high contrast, Master 0% (muted).
	for i in 5:
		tap(KEY_DOWN) # Settings
	tap(KEY_ENTER)
	tap(KEY_ENTER) # row 0: Text size -> 200%
	tap(KEY_DOWN)
	tap(KEY_ENTER) # row 1: Reduced motion -> On
	tap(KEY_DOWN) # row 2: Captions (already On)
	tap(KEY_DOWN)
	tap(KEY_ENTER) # row 3: High contrast -> On
	for i in 4:
		tap(KEY_DOWN) # row 7: Master volume
	for i in 4:
		tap(KEY_LEFT) # 100 -> 0%
	tap(KEY_ESCAPE) # save and return to Home
	if not game.home.visible or not (game.enlarged and game.reduced and game.captions and game.info.contrast and game.mix[0] == 0):
		print("FAIL settings apply ", [game.enlarged, game.reduced, game.captions, game.info.contrast, game.mix])
		return false

	# 3. Quick Hard defeat + critical cues survive 200% / contrast / reduced / muted / captions + same-seed retry.
	for i in 4:
		tap(KEY_UP) # row 1 = Quick
	tap(KEY_ENTER)
	tap(KEY_LEFT) # Chorus (1) -> Civic Pulse (0)
	tap(KEY_DOWN) # Assist (0) -> Normal (1)
	tap(KEY_DOWN) # Normal (1) -> Hard (2)
	var quick_seed: String = game._selection.seed
	tap(KEY_ENTER) # launch Quick Hard
	advance(1)
	if game.course.state.identity.loadout != "civicPulse" or game.course.state.identity.difficulty != "hard":
		print("FAIL quick hard setup ", game.course.state.identity)
		return false
	tap(KEY_M) # explicit mute toggle on top of Master 0%
	var saw_caption := false
	var saw_warning := false
	var saw_hud_cues := false
	key(KEY_W, true)
	for tick in 50:
		advance(1)
		var hud := large_text()
		if game.cues.caption() != "" and game.cues.caption() in hud:
			saw_caption = true
		if "HP" in hud and "Exposure " in hud and "Confidence " in hud:
			saw_hud_cues = true
	key(KEY_W, false)
	for tick in 1500:
		advance(1)
		var hud := large_text()
		if game.cues.caption() != "" and game.cues.caption() in hud:
			saw_caption = true
		if "HP" in hud and "Exposure " in hud and "Confidence " in hud:
			saw_hud_cues = true
		if "−" in hud and "HP" in hud and (" s" in hud or "NOW" in hud):
			saw_warning = true
		if game.course.complete():
			break
	if game.course.state.terminal != "death":
		print("FAIL expected defeat got ", game.course.state.terminal, " at ", game.course.clock())
		return false
	var defeat_hud := large_text()
	var hit: Dictionary = game.course.state.pulse.lastDamage
	var tip := Info.retry_hint(hit.kind)
	var defeat_ok: bool = (
		saw_caption
		and saw_hud_cues
		and saw_warning
		and "Courier down" in defeat_hud
		and ("dealt the final %d damage" % hit.amount) in defeat_hud
		and tip in defeat_hud
		and "Muted" in defeat_hud
	)
	if not defeat_ok:
		print("FAIL defeat cues ", [saw_caption, saw_hud_cues, saw_warning, tip, defeat_hud])
		return false
	# Retry keeps identical seed and resets clock cleanly.
	tap(KEY_R)
	advance(1)
	if game.course.state.identity.seed != quick_seed or game.course.state.terminal != "":
		print("FAIL same-seed retry ", [game.course.state.identity.seed, quick_seed, game.course.state.terminal])
		return false

	# 4. Abandon after movement -> return to Home -> restart fresh instance -> verify receipts & settings persist.
	key(KEY_W, true)
	advance(5)
	key(KEY_W, false)
	tap(KEY_ESCAPE)
	tap(KEY_HOME)
	if not game.home.visible:
		print("FAIL return home after abandon")
		return false
	await game.silence()
	game.queue_free()
	await process_frame

	# Simulated fresh restart on same profile.
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var restarted_settings: bool = (
		game.home.visible
		and game.enlarged
		and game.reduced
		and game.captions
		and game.info.contrast
		and game.mix[0] == 0
	)
	var receipts: Array = game.home.profile.get("receipts", [])
	if not restarted_settings or receipts.size() != 2:
		print("FAIL restart persistence ", [restarted_settings, receipts.size()])
		return false
	# Browse Run history: newest is Abandoned, second is Defeat.
	for i in 4:
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	var newest_abandoned: bool = game.history.visible and "Abandoned" in game.history.summary and quick_seed not in game.history.summary
	tap(KEY_DOWN)
	var older_defeat: bool = "Death" in game.history.summary and quick_seed not in game.history.summary
	tap(KEY_ESCAPE)
	if not (newest_abandoned and older_defeat and game.home.visible):
		print("FAIL history check ", [newest_abandoned, older_defeat, game.history.summary])
		return false

	# 5. Daily locked Normal difficulty + UTC midnight rollover (retry preserves day; new launch rolls day).
	var day := ["2026-12-13"]
	game.utc = func(): return day[0]
	tap(KEY_UP) # row 3 = Daily
	tap(KEY_ENTER)
	tap(KEY_UP) # must NOT change difficulty off Normal (1)
	tap(KEY_DOWN)
	if game._selection.mode != "daily" or game._selection.difficulty != 1:
		print("FAIL daily lock ", game._selection)
		return false
	tap(KEY_ENTER)
	advance(1)
	var day1_seed := Calendar.seed("2026-12-13")
	var day2_seed := Calendar.seed("2026-12-14")
	if game.course.state.identity.difficulty != "normal" or game.course.state.identity.seed != day1_seed:
		print("FAIL daily day1 ", game.course.state.identity)
		return false
	# Cross UTC midnight, retry MUST keep day 1 seed.
	day[0] = "2026-12-14"
	tap(KEY_R)
	advance(1)
	if game.course.state.identity.seed != day1_seed:
		print("FAIL daily midnight retry changed seed")
		return false
	# Fresh Daily via Setup Picker MUST sample day 2 seed.
	tap(KEY_P)
	tap(KEY_ENTER)
	advance(1)
	if game.course.state.identity.seed != day2_seed or game.course.state.identity.difficulty != "normal":
		print("FAIL daily rollover ", game.course.state.identity)
		return false
	return true


func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := await check()
	print("PASS journey a01 a02" if ok else "FAIL journey a01 a02")
	if not game.leaving:
		await game.silence()
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
