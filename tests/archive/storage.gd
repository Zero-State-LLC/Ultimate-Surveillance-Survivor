extends SceneTree

const Archive := preload("res://archive.gd")
const ROOT := "user://ultimate-v3"


func _initialize() -> void:
	if DirAccess.dir_exists_absolute(ROOT):
		push_error("Archive test requires an unused user profile")
		quit(1)
		return
	quit(0 if _exercise() else 1)


func _exercise() -> bool:
	var archive := Archive.new()
	var data := archive.load()
	if data != {"preferences": {}, "unlocks": {}, "receipts": [], "best_tapes": {}}:
		push_error("Fresh profile must have separate empty sections")
		return false
	data.preferences["music"] = 42
	data.unlocks["exit"] = true
	data.receipts.append({"name": "Café", "attempt": 1})
	data.best_tapes["daily"] = {"ticks": 216000}
	if not archive.commit(data) or Archive.new().load() != data:
		push_error("Archive failed to persist a complete generation")
		return false
	for n in 49:
		data.receipts.append({"attempt": n + 2})
	if not archive.verify(data):
		push_error("History should admit exactly fifty receipts")
		return false
	for invalid in [
		{"receipts": data.receipts + [{}]}, {"receipts": [false]},
		{"best_tapes": {"daily": {"ticks": 216001}}},
		{"best_tapes": {"daily": {"ticks": -1}}},
		{"best_tapes": {"daily": {}}}, {"extra": {}},
		{"preferences": {"volume": 0.5}}, {"preferences": {"x": 9007199254740993}},
		{"preferences": {"x": "a".repeat(4194305)}}, {"unlocks": {1: true}}
	]:
		var bad := data.duplicate(true)
		bad.merge(invalid, true)
		if archive.verify(bad) or archive.commit(bad):
			push_error("Archive accepted malformed or oversized data")
			return false
	var stale := Archive.new()
	stale.load()
	if not archive.commit(data) or stale.commit(data) or stale.status != "stale":
		push_error("A stale profile overwrote a newer generation")
		return false
	if Archive.new().commit(data):
		push_error("A writer must load its base generation before saving")
		return false
	data.preferences.music = 43
	if not archive.commit(data) or DirAccess.dir_exists_absolute(ROOT + "/generation-1"):
		push_error("Archive should keep only the two latest verified generations")
		return false
	DirAccess.make_dir_recursive_absolute(ROOT + "/stage-interrupted")
	_write(ROOT + "/stage-interrupted/profile", "partial")
	if Archive.new().load() != data:
		push_error("An interrupted write displaced a committed profile")
		return false
	var backup := ROOT + "/generation-2/profile"
	var intact := FileAccess.get_file_as_string(backup)
	_write(backup, "garbage")
	if Archive.new().load() != data:
		push_error("Bad backup displaced a healthy primary")
		return false
	_write(backup, intact)
	var primary := ROOT + "/generation-3/profile"
	_write(primary, FileAccess.get_file_as_string(primary).replace('"music":43', '"music":44'))
	var rescue := Archive.new()
	var older := rescue.load()
	if rescue.status != "recovered" or older.get("preferences", {}).get("music") != 42:
		push_error("Expected recovery of last verified backup")
		return false
	if not rescue.commit(data) or Archive.new().load() != data:
		push_error("Could not replace damaged generation after recovery")
		return false
	var header := "uss-save-002:4"
	var body := JSON.stringify(data)
	_write(ROOT + "/generation-4/profile", header + "\n" + (header + body).sha256_text() + "\n" + body)
	if Archive.new().load() != older:
		push_error("Previously verified backup was lost after repairing the primary")
		return false
	_write(ROOT + "/generation-2/profile", "garbage")
	if not rescue.load().is_empty() or rescue.status != "invalid" or rescue.commit(data):
		push_error("Two damaged generations must fail closed")
		return false
	print("PASS storage")
	return true


func _write(path: String, body: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(body)
	file.close()
