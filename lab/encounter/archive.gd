extends RefCounted
## Local profile storage only. Playback and best promotion require separate verification.
const ROOT := "user://ultimate-v3"
const VERSION := preload("res://movement.gd").VERSIONS.profileVersion
const FILE := "/profile"
const BODY_LIMIT := 16 * 1024 * 1024
const STRING_LIMIT := 4 * 1024 * 1024
const MAX_SAFE_INTEGER := 9007199254740991
static var _writer := Mutex.new()
var _verified := 0
var status := ""
var _revision := -1


func load() -> Dictionary:
	_verified = 0
	_revision = -1
	if DirAccess.open("user://").is_link(ROOT):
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
	var generations := _generations()
	return _revision == (0 if generations.is_empty() else generations.back())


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
	if DirAccess.open("user://").is_link(ROOT) or DirAccess.make_dir_recursive_absolute(ROOT) != OK:
		return false
	var stage := ROOT + "/stage-" + str(OS.get_process_id(), "-", Time.get_ticks_usec())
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
	var header := VERSION + ":" + str(next)
	var file := FileAccess.open(stage + FILE, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(header + "\n" + (header + body).sha256_text() + "\n" + body)
	file.close()
	if _read(stage, next) != data:
		return false
	var prior := _generations()
	var current: int = prior.back() if not prior.is_empty() else 0
	if current != _revision or (_verified and _read(_path(_verified), _verified).is_empty()):
		status = "stale"
		return false
	# Only one process can rename a nonempty directory into this generation.
	# Never rename over a valid prior generation, even when repairing corruption.
	if DirAccess.rename_absolute(stage, _path(next)) != OK:
		status = "stale" if DirAccess.dir_exists_absolute(_path(next)) else "io_error"
		return false
	var committed := _generations()
	if committed.is_empty() or committed.back() != next:
		status = "stale"
		return false
	if _read(_path(next), next) != data:
		return false
	for serial in prior:
		if serial != _verified and not DirAccess.open(ROOT).is_link(_path(serial)):
			DirAccess.remove_absolute(_path(serial) + FILE)
			DirAccess.remove_absolute(_path(serial))
	_verified = next
	_revision = next
	status = "saved"
	return true


func _read(path: String, serial: int) -> Dictionary:
	var directory := DirAccess.open(ROOT)
	if not directory or directory.is_link(path) or directory.is_link(path + FILE):
		return {}
	var file := FileAccess.open(path + FILE, FileAccess.READ)
	if file == null or file.get_length() > BODY_LIMIT + 128:
		return {}
	var parts := file.get_as_text().split("\n", true, 2)
	if parts.size() != 3 or parts[0] != VERSION + ":" + str(serial):
		return {}
	if (parts[0] + parts[2]).sha256_text() != parts[1]:
		return {}
	var data: Variant = JSON.parse_string(parts[2])
	if not data is Dictionary:
		return {}
	_restore_numbers(data)
	if not verify(data) or JSON.stringify(data) != parts[2]:
		return {}
	return data


func _restore_numbers(container: Variant) -> void:
	for key in (container.keys() if container is Dictionary else range(container.size())):
		var value: Variant = container[key]
		if value is float:
			container[key] = int(value)
		elif value is Dictionary or value is Array:
			_restore_numbers(value)


func _path(serial: int) -> String:
	return ROOT + "/generation-" + str(serial)


func _generations() -> Array[int]:
	var result: Array[int] = []
	if DirAccess.dir_exists_absolute(ROOT):
		# A parent segment in XDG_DATA_HOME can send a user:// directory
		# listing to the process cwd. Enumerate the same physical root as I/O.
		for name in DirAccess.get_directories_at(ProjectSettings.globalize_path(ROOT)):
			var suffix := name.trim_prefix("generation-")
			if name.begins_with("generation-") and suffix.is_valid_int() and str(int(suffix)) == suffix and int(suffix) > 0:
				result.append(int(suffix))
	result.sort()
	return result


func verify(data: Dictionary) -> bool:
	if data.size() != 4 or not data.get("preferences") is Dictionary or not data.get("unlocks") is Dictionary:
		return false
	if not data.get("receipts") is Array or data.receipts.size() > 50:
		return false
	for receipt in data.receipts:
		if not receipt is Dictionary:
			return false
	if not data.get("best_tapes") is Dictionary or data.best_tapes.size() > 64:
		return false
	for tape in data.best_tapes.values():
		if not tape is Dictionary or not tape.get("ticks") is int or tape.ticks < 0 or tape.ticks > 216000:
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
