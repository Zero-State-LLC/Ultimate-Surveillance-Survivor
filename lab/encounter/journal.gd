extends RefCounted
## Private records for the isolated operations. The simulation has no file access.
const Archive := preload("res://archive.gd")
const Tape := preload("res://tape.gd")
const Receipt := preload("res://receipt.gd")
const Playback := preload("res://playback.gd")
var eligible := false
var positions := PackedVector3Array()
var court := -1
var message := ""
var last := {}
var _store := Archive.new()
var _data := {}
var _observer: RefCounted
var _tape: RefCounted
var _key := ""
var _entry := {}
var _job := ""
var _worker := Thread.new()
var _stop := Semaphore.new()
var _candidate := {}
var _pending := {}
var _connection := Callable()

func begin(route, date: String, scored := false):
	eligible = scored
	last = {}
	message = ""
	_data = _store.load()
	if not _data:
		message = "Archive unavailable"
		return
	_observer = Receipt.new()
	if not _observer.begin(route.state,date):
		_observer = null
		message = "Invalid run date"
		return
	_key = JSON.stringify(route.state.identity).sha256_text()
	_tape = Tape.new()
	_connection = _observe.bind(route)
	route.accepted.connect(_connection)
	var previous: Dictionary = _data.best_tapes.get(_key,{})
	if not previous.is_empty():
		_start("load",previous)

func _observe(command: Dictionary, decision: String, route):
	if not _observer:
		return
	if not _observer.observe(route.state,route.events):
		_observer = null
		message = "Recording interrupted"
		return
	if _tape and not _tape.append(command,decision):
		_tape = null
	if route.complete():
		_finish(route,false)

func _finish(route, abandoned: bool):
	last = _observer.finish(route.kernel.digest(),abandoned)
	_observer = null
	if not last or not _tape:
		message = "Session only"
		return
	_data.receipts.append(last)
	while _data.receipts.size()>50:
		_data.receipts.pop_front()
	if not _store.commit(_data):
		message = "Receipt unsaved"
		return
	message = "Receipt saved"
	if last.outcome=="extracted":
		var candidate := {"receipt":last,"ticks":last.durationTicks,"tape":_tape.encode()}
		if _job=="load" and busy():
			_pending = candidate
		else:
			_start("win",candidate)

func leave(route):
	if _connection.is_valid() and route.accepted.is_connected(_connection):
		route.accepted.disconnect(_connection)
	_connection = Callable()
	if _observer and route.clock()>0:
		_finish(route,true)
	_observer = null
	_tape = null
	_cancel()
	positions = PackedVector3Array()
	court = -1
	_entry = {}
	_data = {}
	message = ""

func busy() -> bool:
	return _worker.is_started()

func _cancel():
	if busy():
		_stop.post()
		_worker.wait_to_finish()
	_job = ""
	_candidate = {}
	_pending = {}

func _start(job: String, entry: Dictionary):
	if busy() or not entry.get("receipt") is Dictionary or not entry.get("tape") is String:
		return
	if JSON.stringify(entry.receipt.get("identity")).sha256_text()!=_key or entry.get("ticks")!=entry.receipt.get("durationTicks"):
		return
	_candidate = entry
	_job = job
	_stop = Semaphore.new()
	var task := Playback.verify.bind(entry.receipt,entry.tape,_stop.try_wait)
	if job=="court":
		task = Playback.resume_court.bind(entry.receipt,entry.tape,court,_stop.try_wait)
	if _worker.start(task,Thread.PRIORITY_LOW)!=OK:
		message = "Replay unavailable"

func rehearse():
	if court>=0 and not busy():
		_start("court",_entry)

func _publish_best() -> bool:
	var records: Dictionary = _data.best_tapes
	records[_key] = _candidate
	# Keep newer dates when the number of routes or total file size reaches its cap.
	while records.size()>64 or not _store.verify(_data):
		var victim := ""
		var oldest := ""
		for key in records:
			if key==_key:
				continue
			var receipt: Variant = records[key].get("receipt")
			var date: String = str(receipt.get("date","")) if receipt is Dictionary else ""
			if not victim or date<oldest or (date==oldest and key<victim):
				victim = key
				oldest = date
		if not victim:
			return false
		records.erase(victim)
	return _store.commit(_data)

func poll() -> Variant:
	if not busy() or _worker.is_alive():
		return null
	var result: Variant = _worker.wait_to_finish()
	if not _store.current():
		_pending = {}
		message = "Profile changed"
		return null
	if _job=="court":
		if not result:
			message = "Rehearsal unavailable"
		return result
	if not result:
		message = "Replay rejected"
	elif _job=="win":
		var before: Dictionary = _data.unlocks
		_data.unlocks = preload("res://awards.gd").after_verified(before,_candidate.receipt,eligible)
		if _entry and _entry.ticks<=_candidate.ticks:
			if before!=_data.unlocks and not _store.commit(_data):
				message = "Awards unsaved"
		elif not _publish_best():
			message = "Best unsaved"
		else:
			positions = result.positions
			court = result.court
			_entry = _candidate
			message = "New local best"
	else:
		positions = result.positions
		court = result.court
		_entry = _candidate
	if _pending:
		var next := _pending
		_pending = {}
		_start("win",next)
	return null

func status(pad: bool) -> String:
	if busy():
		return "Preparing Court…" if _job=="court" else "Verifying replay…"
	if court>=0:
		return ("L3" if pad else "J")+"   Rehearse Court     •     Best %.2f s" % (_entry.ticks/60.0)
	return message


func save_preference(key: String, settings: Dictionary) -> bool:
	if key not in ["settings","controls"]:
		return false
	var profile := _data if _data else _store.load()
	if not profile:
		return false
	profile.preferences[key] = settings
	return _store.commit(profile)
