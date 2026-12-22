extends RefCounted
## Local profile storage only. Playback and best promotion require separate verification.
const ROOT := "user://ultimate-v3"
const VERSION := preload("res://movement.gd").VERSIONS.profileVersion
const CIVIC_ROOT := "user://ultimate-v3-civic"
const CIVIC_VERSION := preload("res://movement.gd").VERSIONS_CIVIC.profileVersion
const Receipt := preload("res://receipt.gd")
const FILE := "/profile"
const BODY_LIMIT := 16 * 1024 * 1024
const STRING_LIMIT := 4 * 1024 * 1024
const MAX_SAFE_INTEGER := 9007199254740991
const STAGE_STALE_SECONDS := 60
const BACKUPS_DIR := "backups"
const BACKUP_CAP := 5
static var _writer := Mutex.new()
static var _stage_seq := 0
static var _backup_seq := 0
var _civic := Receipt.Calendar.civic_enabled()
var _verified := 0
var status := ""
var _revision := -1


func _format_version() -> String:
	return VERSION


func _user_path() -> String:
	return ProjectSettings.globalize_path("user://")


func _root_path() -> String:
	return ProjectSettings.globalize_path(CIVIC_ROOT if _civic else ROOT)


func _header(serial: int) -> String:
	# Subclasses (the SDK library) own their format through _format_version().
	return (CIVIC_VERSION if _civic else _format_version()) + ":" + str(serial)


func _root_accessible(user_dir: DirAccess, root_path: String) -> bool:
	return user_dir != null and not user_dir.is_link(root_path) and not FileAccess.file_exists(root_path)


func load() -> Dictionary:
	_verified = 0
	_revision = -1
	var user_dir := DirAccess.open(_user_path())
	var root_path := _root_path()
	if not _root_accessible(user_dir, root_path):
		status = "invalid"
		return {}
	if not DirAccess.dir_exists_absolute(root_path):
		status = "fresh"
		_revision = 0
		return {"preferences": {}, "unlocks": {}, "receipts": [], "best_tapes": {}}
	if DirAccess.open(root_path) == null:
		status = "invalid"
		return {}
	var generations := _generations()
	if generations.is_empty():
		status = "fresh"
		_revision = 0
		return {"preferences": {}, "unlocks": {}, "receipts": [], "best_tapes": {}}
	var newest: int = generations.back()
	for i in mini(2, generations.size()):
		var serial: int = generations[-1 - i]
		var data := _read(_path(serial), serial)
		if not data.is_empty():
			status = "loaded" if i == 0 else "recovered"
			_revision = newest
			_verified = serial
			return data
	status = "invalid"
	return {}


func current() -> bool:
	if _revision < 0:
		return false
	var user_dir := DirAccess.open(_user_path())
	var root_path := _root_path()
	if not _root_accessible(user_dir, root_path):
		return false
	if DirAccess.dir_exists_absolute(root_path) and DirAccess.open(root_path) == null:
		return false
	var generations := _generations()
	if _revision != (0 if generations.is_empty() else generations.back()):
		return false
	return _verified == 0 or not _read(_path(_verified), _verified).is_empty()


func commit(data: Dictionary) -> bool:
	if not _writer.try_lock():
		status = "busy"
		return false
	var saved := _save(data)
	_writer.unlock()
	return saved


func _save(data: Dictionary) -> bool:
	if _revision < 0 or _revision >= MAX_SAFE_INTEGER or not verify(data):
		status = "invalid"
		return false
	status = "io_error"
	var user_dir := DirAccess.open(_user_path())
	var root_path := _root_path()
	if not _root_accessible(user_dir, root_path) or DirAccess.make_dir_recursive_absolute(root_path) != OK:
		return false
	if user_dir.is_link(root_path) or DirAccess.open(root_path) == null:
		return false
	_stage_seq += 1
	var stage := root_path + "/stage-" + str(OS.get_process_id(), "-", Time.get_ticks_usec(), "-", _stage_seq)
	if DirAccess.make_dir_absolute(stage) != OK:
		return false
	if _publish(stage, data):
		return true
	if DirAccess.dir_exists_absolute(stage):
		DirAccess.remove_absolute(stage + FILE)
		DirAccess.remove_absolute(stage)
	return false


func _publish(stage: String, data: Dictionary) -> bool:
	var next := _revision + 1
	var body := JSON.stringify(data)
	var header := _header(next)
	var file := FileAccess.open(stage + FILE, FileAccess.WRITE)
	if file == null:
		return false
	var wrote := file.store_string(header + "\n" + (header + body).sha256_text() + "\n" + body)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if not wrote or write_error != OK:
		return false
	if _read(stage, next) != data:
		return false
	var prior := _generations()
	var latest: int = prior.back() if not prior.is_empty() else 0
	if latest != _revision or (_verified and _read(_path(_verified), _verified).is_empty()):
		status = "stale"
		return false
	# Only one process can rename a nonempty directory into this generation.
	# Never rename over a valid prior generation, even when repairing corruption.
	var target := _path(next)
	if DirAccess.rename_absolute(stage, target) != OK:
		status = "stale" if DirAccess.dir_exists_absolute(target) else "io_error"
		return false
	var committed := _generations()
	if committed.is_empty() or committed.back() != next:
		status = "stale"
		return false
	if _read(target, next) != data:
		return false
	var root_dir := DirAccess.open(_root_path())
	if root_dir != null:
		for serial in prior:
			if serial != _verified:
				var old := _path(serial)
				if not root_dir.is_link(old):
					if not root_dir.is_link(old + FILE):
						DirAccess.remove_absolute(old + FILE)
					DirAccess.remove_absolute(old)
		_cleanup_orphan_stages(root_dir)
	_verified = next
	_revision = next
	status = "saved"
	return true


func _cleanup_orphan_stages(root_dir: DirAccess, target_root := "") -> void:
	var root_path := _root_path() if target_root.is_empty() else target_root
	var self_prefix := "stage-" + str(OS.get_process_id(), "-")
	var now := int(Time.get_unix_time_from_system())
	for name in DirAccess.get_directories_at(root_path):
		if not name.begins_with("stage-"):
			continue
		var orphan := root_path + "/" + name
		if root_dir.is_link(orphan):
			continue
		var profile_link := root_dir.is_link(orphan + FILE)
		if not name.begins_with(self_prefix):
			var touched := FileAccess.get_modified_time(orphan)
			if not profile_link and FileAccess.file_exists(orphan + FILE):
				touched = maxi(touched, FileAccess.get_modified_time(orphan + FILE))
			if touched <= 0 or now <= touched or now - touched < STAGE_STALE_SECONDS:
				continue
		if not profile_link:
			DirAccess.remove_absolute(orphan + FILE)
		DirAccess.remove_absolute(orphan)


func _read(path: String, serial: int, parent_path := "") -> Dictionary:
	var check_root := _root_path() if parent_path.is_empty() else parent_path
	var directory := DirAccess.open(check_root)
	if directory == null or directory.is_link(path) or directory.is_link(path + FILE):
		return {}
	var file := FileAccess.open(path + FILE, FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > BODY_LIMIT + 128:
		file.close()
		return {}
	var text := file.get_as_text()
	file.close()
	var parts := text.split("\n", true, 2)
	if parts.size() != 3 or parts[0] != _header(serial):
		return {}
	if (parts[0] + parts[2]).sha256_text() != parts[1]:
		return {}
	var data: Variant = JSON.parse_string(parts[2])
	if not data is Dictionary:
		return {}
	if not _restore_numbers(data, 0):
		return {}
	if not verify(data) or JSON.stringify(data) != parts[2]:
		return {}
	return data


func _backups_path() -> String:
	return _root_path() + "/" + BACKUPS_DIR


func _all_digits(text: String) -> bool:
	if text.is_empty():
		return false
	for ch in text:
		if ch < "0" or ch > "9":
			return false
	return true


func _backup_serial(name: String) -> int:
	if not name.begins_with("backup-"):
		return -1
	var parts := name.split("-")
	if parts.size() != 4:
		return -1
	if parts[1].length() != 10 or not _all_digits(parts[1]):
		return -1
	if parts[2].length() != 6 or not _all_digits(parts[2]):
		return -1
	if not parts[3].is_valid_int() or str(int(parts[3])) != parts[3]:
		return -1
	var serial := int(parts[3])
	return serial if serial > 0 else -1


func list_backups() -> Array[String]:
	var result: Array[String] = []
	var user_dir := DirAccess.open(_user_path())
	var root_path := _root_path()
	if not _root_accessible(user_dir, root_path) or not DirAccess.dir_exists_absolute(root_path):
		return result
	var root_dir := DirAccess.open(root_path)
	var bpath := _backups_path()
	if root_dir == null or root_dir.is_link(bpath) or FileAccess.file_exists(bpath) or not DirAccess.dir_exists_absolute(bpath):
		return result
	var bdir := DirAccess.open(bpath)
	if bdir == null:
		return result
	for name in DirAccess.get_directories_at(bpath):
		if _backup_serial(name) > 0 and not bdir.is_link(bpath + "/" + name):
			result.append(name)
	result.sort()
	return result


func read_backup(name: String) -> Dictionary:
	var serial := _backup_serial(name)
	if serial <= 0 or "/" in name or "\\" in name or ".." in name:
		return {}
	var user_dir := DirAccess.open(_user_path())
	var root_path := _root_path()
	if not _root_accessible(user_dir, root_path):
		return {}
	var root_dir := DirAccess.open(root_path)
	var bpath := _backups_path()
	if root_dir == null or root_dir.is_link(bpath) or FileAccess.file_exists(bpath):
		return {}
	return _read(bpath + "/" + name, serial, bpath)


func export_backup(data: Dictionary) -> Dictionary:
	if not _writer.try_lock():
		return {"ok": false, "status": "busy"}
	var result := _export_backup_locked(data)
	_writer.unlock()
	return result


func _export_backup_locked(data: Dictionary) -> Dictionary:
	if not verify(data):
		return {"ok": false, "status": "invalid"}
	var user_dir := DirAccess.open(_user_path())
	var root_path := _root_path()
	if not _root_accessible(user_dir, root_path) or DirAccess.make_dir_recursive_absolute(root_path) != OK:
		return {"ok": false, "status": "io_error"}
	var root_dir := DirAccess.open(root_path)
	var bpath := _backups_path()
	if root_dir == null or root_dir.is_link(bpath) or FileAccess.file_exists(bpath):
		return {"ok": false, "status": "invalid"}
	if DirAccess.make_dir_recursive_absolute(bpath) != OK:
		return {"ok": false, "status": "io_error"}
	var bdir := DirAccess.open(bpath)
	if bdir == null or root_dir.is_link(bpath):
		return {"ok": false, "status": "io_error"}
	_stage_seq += 1
	var serial := maxi(1, _revision)
	var prior_backups := list_backups()
	var max_stamp := clampi(int(Time.get_unix_time_from_system()), 0, 9999999999)
	var max_seq := _backup_seq
	for existing_name in prior_backups:
		var parts := existing_name.split("-")
		var ex_stamp := int(parts[1])
		var ex_seq := int(parts[2])
		if ex_stamp > max_stamp:
			max_stamp = ex_stamp
			max_seq = ex_seq
		elif ex_stamp == max_stamp:
			max_seq = maxi(max_seq, ex_seq)
	_backup_seq = mini(999999, max_seq + 1)
	if max_seq >= 999999 and max_stamp < 9999999999:
		max_stamp += 1
		_backup_seq = 1
	var name := "backup-%010d-%06d-%d" % [max_stamp, _backup_seq, serial]
	var stage := bpath + "/stage-" + str(OS.get_process_id(), "-", Time.get_ticks_usec(), "-", _stage_seq)
	var target := bpath + "/" + name
	if DirAccess.make_dir_absolute(stage) != OK:
		return {"ok": false, "status": "io_error"}
	var body := JSON.stringify(data)
	var header := _header(serial)
	var file := FileAccess.open(stage + FILE, FileAccess.WRITE)
	if file == null:
		DirAccess.remove_absolute(stage)
		return {"ok": false, "status": "io_error"}
	var wrote := file.store_string(header + "\n" + (header + body).sha256_text() + "\n" + body)
	file.flush()
	var write_err := file.get_error()
	file.close()
	if not wrote or write_err != OK or _read(stage, serial, bpath) != data:
		DirAccess.remove_absolute(stage + FILE)
		DirAccess.remove_absolute(stage)
		return {"ok": false, "status": "io_error"}
	if DirAccess.rename_absolute(stage, target) != OK:
		DirAccess.remove_absolute(stage + FILE)
		DirAccess.remove_absolute(stage)
		return {"ok": false, "status": "io_error"}
	if _read(target, serial, bpath) != data:
		if not bdir.is_link(target):
			if not bdir.is_link(target + FILE):
				DirAccess.remove_absolute(target + FILE)
			DirAccess.remove_absolute(target)
		return {"ok": false, "status": "io_error"}
	var existing := list_backups()
	while existing.size() > BACKUP_CAP:
		var oldest: String = existing.pop_front()
		if oldest == name:
			continue
		var old_path := bpath + "/" + oldest
		if not bdir.is_link(old_path):
			if not bdir.is_link(old_path + FILE):
				DirAccess.remove_absolute(old_path + FILE)
			DirAccess.remove_absolute(old_path)
	_cleanup_orphan_stages(bdir, bpath)
	return {"ok": true, "status": "backed_up", "name": name, "serial": serial, "digest": body.sha256_text()}


func _restore_numbers(container: Variant, depth: int) -> bool:
	if depth > 16:
		return false
	for key in (container.keys() if container is Dictionary else range(container.size())):
		var value: Variant = container[key]
		if value is float:
			if not is_finite(value) or value < -MAX_SAFE_INTEGER or value > MAX_SAFE_INTEGER or floor(value) != value:
				return false
			container[key] = int(value)
		elif value is Dictionary or value is Array:
			if not _restore_numbers(value, depth + 1):
				return false
	return true


func _path(serial: int) -> String:
	return _root_path() + "/generation-" + str(serial)


func _generations() -> Array[int]:
	var result: Array[int] = []
	var root_path := _root_path()
	if DirAccess.dir_exists_absolute(root_path):
		# A parent segment in XDG_DATA_HOME or APPDATA can send a user://
		# listing to cwd or fail. Enumerate the same physical root as I/O.
		for name in DirAccess.get_directories_at(root_path):
			var suffix := name.trim_prefix("generation-")
			if name.begins_with("generation-") and suffix.is_valid_int() and str(int(suffix)) == suffix and int(suffix) > 0:
				result.append(int(suffix))
	result.sort()
	return result


func _belongs(record: Dictionary) -> bool:
	if _civic:
		return Receipt.civic_record(record)
	# Historical saves can include incomplete rows. Keep them readable.
	return record.get("schema") != Receipt.CIVIC_SCHEMA \
		and not (record.get("identity") is Dictionary and Receipt.is_civic(record.identity))


func verify(data: Dictionary) -> bool:
	if data.size() != 4 or not data.get("preferences") is Dictionary or not data.get("unlocks") is Dictionary:
		return false
	if not data.get("receipts") is Array or data.receipts.size() > 50:
		return false
	for receipt in data.receipts:
		if not receipt is Dictionary or not _belongs(receipt):
			return false
	if not data.get("best_tapes") is Dictionary or data.best_tapes.size() > 64:
		return false
	for tape in data.best_tapes.values():
		if not tape is Dictionary or not tape.get("ticks") is int or tape.ticks < 0 or tape.ticks > 216000:
			return false
		if tape.get("receipt") is Dictionary:
			if not _belongs(tape.receipt):
				return false
		elif _civic:
			return false
	return _bounded(data, 0, [BODY_LIMIT, 500000]) and JSON.stringify(data).to_utf8_buffer().size() <= BODY_LIMIT


# Only lossless JSON data. Cap aliases and cycles before serializing caller input.
func _bounded(value: Variant, depth: int, budget: Array) -> bool:
	budget[1] -= 1
	if depth > 16 or budget[1] < 0:
		return false
	match typeof(value):
		TYPE_NIL, TYPE_BOOL:
			return true
		TYPE_INT:
			return value >= -MAX_SAFE_INTEGER and value <= MAX_SAFE_INTEGER
		TYPE_STRING:
			if value.length() > STRING_LIMIT:
				return false
			var size: int = value.to_utf8_buffer().size()
			budget[0] -= size
			return size <= STRING_LIMIT and budget[0] >= 0
		TYPE_ARRAY:
			for item in value:
				if not _bounded(item, depth + 1, budget):
					return false
		TYPE_DICTIONARY:
			for key in value:
				if not key is String or not _bounded(key, depth + 1, budget):
					return false
				if not _bounded(value[key], depth + 1, budget):
					return false
		_:
			return false
	return true
