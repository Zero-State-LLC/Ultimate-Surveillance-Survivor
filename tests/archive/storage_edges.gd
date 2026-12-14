extends SceneTree
## #27 A11. Behavioral regression tests at the Archive public seam:
## old profile preservation, orphan stage cleanup, current() integrity,
## non-directory root fail-closed, old/unknown versions, rapid commits.
const Archive := preload("res://archive.gd")
const ROOT := "user://ultimate-v3"


func _initialize() -> void:
	if DirAccess.dir_exists_absolute(ROOT) or FileAccess.file_exists(ROOT):
		push_error("Archive edge test requires an unused user profile")
		quit(1)
		return
	quit(0 if _exercise() else 1)


func _write(path: String, body: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(body)
	file.flush()
	var err := file.get_error()
	file.close()
	return ok and err == OK


func _groot() -> String:
	return ProjectSettings.globalize_path(ROOT)


func _exercise() -> bool:
	# 1. Preserve sibling legacy profile stores (city-1, city-2).
	var guser := ProjectSettings.globalize_path("user://")
	for legacy in ["city-1", "city-2"]:
		if DirAccess.make_dir_recursive_absolute(guser + legacy) != OK:
			push_error("Could not stage legacy fixture " + legacy)
			return false
		if not _write(guser + legacy + "/save.json", '{"legacy":"' + legacy + '"}'):
			push_error("Could not write legacy fixture " + legacy)
			return false

	# 2. Rapid back-to-back generation commits (no stage collision, strict 2-gen retention).
	var archive := Archive.new()
	var data := archive.load()
	if archive.status != "fresh":
		push_error("Expected fresh status, got " + archive.status)
		return false
	for n in range(1, 26):
		data.preferences["step"] = n
		if not archive.commit(data) or archive.status != "saved":
			push_error("Rapid commit failed at step " + str(n) + " status=" + archive.status)
			return false
	var dirs := Array(DirAccess.get_directories_at(_groot()))
	dirs.sort()
	if dirs != ["generation-24", "generation-25"]:
		push_error("Expected only generation-24 and generation-25, got " + str(dirs))
		return false
	if Archive.new().load() != data:
		push_error("Reload after rapid commits did not match generation 25")
		return false

	# 3. Orphan stage-* cleanup after verified commit without failing on unremovable orphans
	#    or deleting fresh sibling stage directories.
	var self_orphan := _groot() + "/stage-" + str(OS.get_process_id()) + "-1-0"
	var unremovable_self := _groot() + "/stage-" + str(OS.get_process_id()) + "-2-0"
	var fresh_sibling := _groot() + "/stage-999999-12345"
	var non_pid_stage := _groot() + "/stage-active-sibling"
	for path in [self_orphan, unremovable_self + "/extra", fresh_sibling, non_pid_stage]:
		if DirAccess.make_dir_recursive_absolute(path) != OK:
			push_error("Could not create stage fixture " + path)
			return false
	_write(self_orphan + "/profile", "partial")
	_write(unremovable_self + "/profile", "partial")
	_write(fresh_sibling + "/profile", "in-progress")
	_write(non_pid_stage + "/profile", "in-progress")

	data.preferences["step"] = 26
	if not archive.commit(data) or archive.status != "saved":
		push_error("Commit should succeed even when one orphan stage dir cannot be removed")
		return false
	if DirAccess.dir_exists_absolute(self_orphan):
		push_error("Same-PID orphan stage directory was not cleaned after verified commit")
		return false
	if not DirAccess.dir_exists_absolute(fresh_sibling):
		push_error("Fresh sibling stage directory must not be deleted")
		return false
	if not DirAccess.dir_exists_absolute(non_pid_stage):
		push_error("Non-PID sibling stage directory should not be deleted")
		return false
	# Clean up test fixtures so subsequent checks start tidy.
	DirAccess.remove_absolute(unremovable_self + "/extra")
	DirAccess.remove_absolute(unremovable_self + "/profile")
	DirAccess.remove_absolute(unremovable_self)
	DirAccess.remove_absolute(fresh_sibling + "/profile")
	DirAccess.remove_absolute(fresh_sibling)
	DirAccess.remove_absolute(non_pid_stage + "/profile")
	DirAccess.remove_absolute(non_pid_stage)

	# 4. Old/unknown version rejection (uss-save-000, uss-save-002) and deep/overflow JSON rejection.
	var gen26 := _groot() + "/generation-26/profile"
	var valid_gen26 := FileAccess.get_file_as_string(gen26)
	for bad_ver in ["uss-save-000:26", "uss-save-002:26", "uss-save-001:25"]:
		var body := JSON.stringify(data)
		_write(gen26, bad_ver + "\n" + (bad_ver + body).sha256_text() + "\n" + body)
		var check := Archive.new()
		var recovered := check.load()
		if check.status != "recovered" or recovered.get("preferences", {}).get("step") != 25:
			push_error("Expected version/serial mismatch '" + bad_ver + "' to recover gen 25, got status=" + check.status)
			return false
	# Deeply nested JSON (>16 levels) and overflow float with valid SHA-256 must be rejected cleanly.
	var deep := '{"preferences":{"x":' + "[".repeat(64) + "1" + "]".repeat(64) + '},"unlocks":{},"receipts":[],"best_tapes":{}}'
	var overflow := '{"preferences":{"x":1e308},"unlocks":{},"receipts":[],"best_tapes":{}}'
	for malformed in [deep, overflow]:
		var hdr := Archive.VERSION + ":26"
		_write(gen26, hdr + "\n" + (hdr + malformed).sha256_text() + "\n" + malformed)
		var check := Archive.new()
		var recovered := check.load()
		if check.status != "recovered" or recovered.get("preferences", {}).get("step") != 25:
			push_error("Malformed deep/overflow JSON must recover gen 25 cleanly")
			return false
	_write(gen26, valid_gen26)

	# 5. current() must detect in-place corruption of the verified generation.
	var watcher := Archive.new()
	if watcher.load() != data or not watcher.current():
		push_error("Freshly loaded watcher must report current()")
		return false
	_write(gen26, "corrupted-in-place")
	if watcher.current():
		push_error("current() must return false when verified generation is corrupted in place")
		return false
	_write(gen26, valid_gen26)
	if not watcher.current():
		push_error("current() should be true again after restoring verified generation")
		return false

	# 6. Verify legacy sibling stores were completely untouched.
	for legacy in ["city-1", "city-2"]:
		if FileAccess.get_file_as_string(guser + legacy + "/save.json") != '{"legacy":"' + legacy + '"}':
			push_error("Legacy store was mutated: " + legacy)
			return false

	# 7. Non-directory ROOT (regular file at ultimate-v3) must fail closed, never claim "fresh".
	for serial in [25, 26]:
		DirAccess.remove_absolute(_groot() + "/generation-" + str(serial) + "/profile")
		DirAccess.remove_absolute(_groot() + "/generation-" + str(serial))
	DirAccess.remove_absolute(_groot())
	if not _write(_groot(), "not a directory"):
		push_error("Could not replace root with regular file for fail-closed check")
		return false
	var blocked := Archive.new()
	var blocked_data := blocked.load()
	if not blocked_data.is_empty() or blocked.status != "invalid":
		push_error("Regular file at ROOT must fail closed with status=invalid, got status=" + blocked.status)
		return false
	if blocked.commit(data):
		push_error("Commit must fail when ROOT is a regular file")
		return false

	print("PASS storage edges")
	return true
