extends SceneTree
## Todo 15. Verify crash-safe local profile backup (atomic, capped, path-safe) and AccessKit/UIA labels.

const Archive := preload("res://archive.gd")
const Journal := preload("res://journal.gd")
const Home := preload("res://home.gd")
const Options := preload("res://options.gd")
const History := preload("res://history.gd")

var failed := false

func check(ok: bool, reason: String) -> void:
	if not ok:
		print("FAIL ", reason)
		failed = true

func _initialize() -> void:
	call_deferred("_run")

func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	return ev

func _pad(code: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = code
	ev.pressed = true
	return ev

func _run() -> void:
	var root_abs := ProjectSettings.globalize_path(Archive.ROOT)
	_remove_tree(root_abs)

	var store := Archive.new()
	var data := store.load()
	check(store.status == "fresh" and not data.is_empty(), "fresh archive load")
	data.preferences["settings"] = {"enlarged": true, "reduced": false, "captions": true,
		"contrast": true, "ghost": true, "rumble": false, "quality": "high", "mix": [100, 75, 50]}
	data.unlocks["arcLoom"] = true
	check(store.commit(data), "archive commit before backup")

	# Export 7 sequential backups and verify atomic read-back, digest integrity, and BACKUP_CAP (5) pruning.
	var last_res := {}
	for i in 7:
		last_res = store.export_backup(data)
		check(last_res.get("ok", false) and last_res.get("status") == "backed_up", "backup export " + str(i))
		check(not String(last_res.get("name", "")).contains("/"), "backup name has no path separator")
		check(String(last_res.get("digest", "")) == JSON.stringify(data).sha256_text(), "backup digest matches canonical JSON")

	var listed := store.list_backups()
	check(listed.size() == Archive.BACKUP_CAP, "backup cap enforced: got " + str(listed.size()))
	check(listed.back() == last_res.name, "newest backup retained")
	check(store.read_backup(listed.back()) == data, "verified backup round-trip matches profile")

	# Reject traversal / malformed backup names fail-closed.
	for bad_name in ["", "../generation-1", "backup-1-1-1/../../etc", "backup-not-ints", "backup-1-1-0"]:
		check(store.read_backup(bad_name).is_empty(), "rejected unsafe backup name " + bad_name)

	# Reject corrupt backup file fail-closed.
	var corrupt_file: String = root_abs + "/backups/" + str(listed.front()) + "/profile"
	var f := FileAccess.open(corrupt_file, FileAccess.WRITE)
	if f:
		f.store_string("CORRUPTED\n")
		f.close()
	check(store.read_backup(listed.front()).is_empty(), "corrupt backup rejected")
	check(store.read_backup(listed.back()) == data, "valid backup unaffected by corrupt older backup")

	# Journal.backup_profile() works end-to-end.
	var j := Journal.new()
	var jb := j.backup_profile()
	check(jb.get("ok", false), "journal backup_profile succeeded")

	# Verify clock-skew retention: even if 5 existing backups carry future timestamps,
	# export_backup() never deletes its own newly created backup and bumps monotonically.
	var future_dir := root_abs + "/backups/backup-9999999990-000001-1"
	DirAccess.make_dir_recursive_absolute(future_dir)
	var ff := FileAccess.open(future_dir + "/profile", FileAccess.WRITE)
	if ff:
		var fbody := JSON.stringify(data)
		var fhdr := Archive.VERSION + ":1"
		ff.store_string(fhdr + "\n" + (fhdr + fbody).sha256_text() + "\n" + fbody)
		ff.close()
	var skew_res := store.export_backup(data)
	check(skew_res.get("ok", false), "clock-skew export_backup succeeded")
	check(not store.read_backup(String(skew_res.get("name", ""))).is_empty(), "newly exported backup must not be self-pruned under clock skew")

	# Reject malformed data fail-closed.
	check(not store.export_backup({"bad": 1}).get("ok", false), "invalid profile rejected by export_backup")

	# Verify Options backup action (keyboard B, controller X, mouse click), notice clear on browse,
	# zero label overlap at 200% text with max-length 66-char error, and AccessKit/UIA semantic names.
	var opts := Options.new()
	root.add_child(opts)
	var large_prefs := Options.DEFAULTS.duplicate(true)
	large_prefs.enlarged = true
	opts.open(large_prefs, false)
	check(opts.accessibility_name == "Settings", "Options accessibility_name")
	check("Text size: 200%" in opts.accessibility_description, "Options initial accessibility_description")
	check(opts.event_action(_key(KEY_B)) == "backup", "keyboard B triggers backup")
	check(opts.event_action(_pad(JOY_BUTTON_X)) == "backup", "controller X triggers backup")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(1300, 850)
	check(opts.event_action(click) == "backup", "mouse click triggers backup")
	opts.set_notice("Profile backup saved")
	check("Profile backup saved" in opts.accessibility_description, "Options notice exposed in accessibility_description")
	check(_no_label_overlap(opts), "Options 200% text zero overlap with backup notice")
	# Browsing clears stale backup notice so accessibility_description returns to HELP[_row].
	opts.event_action(_key(KEY_DOWN))
	check("Profile backup saved" not in opts.accessibility_description, "stale notice cleared on browse")
	# Max-length 66-char multi-word error at 200% text must never overlap backup button.
	opts.set_error("Could not save settings on this device while archive path is busy.")
	check(_no_label_overlap(opts), "Options 200% text zero overlap with 66-char error")
	opts.free()

	# Verify Home semantic AccessKit/UIA rows and live description updates.
	var home := Home.new()
	root.add_child(home)
	home.open(data, "2026-12-14", false)
	check(home.accessibility_name == "Ultimate Surveillance Survivor Title Menu", "Home accessibility_name")
	check("Field training" in home.accessibility_description, "Home initial selection exposed")
	check(home.get_child_count() == Home.OPTIONS.size(), "Home exposes 7 semantic menu rows")
	check(home.get_child(0).accessibility_name == "Field training", "Home row 0 accessible name")
	home.event_action(_key(KEY_DOWN))
	check("Quick" in home.accessibility_description, "Home updated selection exposed")
	# The Content shortcut follows the active device, like the painted hint.
	check("Press C for Content" in home.accessibility_description and not "gamepad" in home.accessibility_description,
		"Home keyboard description names only the keyboard shortcut")
	home.open(data, "2026-12-14", true)
	check("Press X for Content" in home.accessibility_description and not "Press C" in home.accessibility_description,
		"Home gamepad description names only the gamepad shortcut")
	home.free()

	# Verify History semantic AccessKit/UIA labels (empty vs unreadable record).
	var hist := History.new()
	root.add_child(hist)
	hist.present([], 0, false, false)
	check(hist.accessibility_name == "Run history", "History accessibility_name")
	check(hist.accessibility_description == "No saved runs", "History empty accessibility_description")
	hist.present([{"bad": true}], 0, false, false)
	check(hist.accessibility_description == "Unreadable run", "History unreadable row must not say No saved runs")
	hist.free()

	_remove_tree(root_abs)
	if not failed:
		print("PASS archive backup and a11y")
	quit(int(failed))

func _no_label_overlap(view: Control) -> bool:
	var rects: Array[Rect2] = []
	for child in view.find_children("*", "Label", true, false):
		if not child.is_visible_in_tree():
			continue
		var r: Rect2 = child.get_global_rect()
		for prev in rects:
			if r.intersects(prev):
				return false
		rects.append(r)
	return true

func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_remove_tree(path + "/" + sub)
	for file_name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + file_name)
	DirAccess.remove_absolute(path)
