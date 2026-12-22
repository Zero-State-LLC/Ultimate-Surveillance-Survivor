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
var _missed := {}
var _job := ""
var _worker := Thread.new()
var _stop := Semaphore.new()
var _candidate := {}
var _pending := {}
var _connection := Callable()
var _route: WeakRef

func _detach(route = null):
	var target: Variant = route if route != null else (_route.get_ref() if _route else null)
	if target != null and _connection.is_valid() and target.accepted.is_connected(_connection):
		target.accepted.disconnect(_connection)
	_connection = Callable()
	_route = null

func begin(route, date: String, scored := false):
	_detach()
	_cancel()
	positions = PackedVector3Array()
	court = -1
	_entry = {}
	_key = ""
	_observer = null
	_tape = null
	_data = {}
	eligible = false
	last = {}
	message = ""
	var civic := Receipt.is_civic(route.state.identity)
	if civic != Receipt.Calendar.civic_enabled():
		message = "Incompatible run"
		return
	_data = _store.load()
	if not _data:
		message = "Archive unavailable"
		return
	_observer = Receipt.new()
	if not _observer.begin(route.state,date):
		_observer = null
		_data = {}
		message = "Invalid run date"
		return
	eligible = scored
	_key = JSON.stringify(route.state.identity).sha256_text()
	_tape = Tape.new(civic)
	_route = weakref(route)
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
	var next := _data.duplicate(true)
	next.receipts.append(last.duplicate(true))
	while next.receipts.size()>50:
		next.receipts.pop_front()
	if not _store.commit(next):
		message = "Receipt unsaved"
		return
	_data = next
	message = "Receipt saved"
	if last.outcome!="extracted" and not Playback.can_practice(last):
		return
	var candidate := {"receipt":last.duplicate(true),"ticks":last.durationTicks,"tape":_tape.encode()}
	if last.outcome=="death":
		# A paused Court request may still be running if play resumed before defeat.
		if _job=="court":
			_cancel()
		# Failed commands stay in memory and never enter the best-tape queue.
		_missed = candidate
	else:
		if _job=="load" and busy():
			_pending = candidate
		else:
			_start("win",candidate)

func leave(route):
	_detach(route)
	if _observer and route.clock()>0:
		_finish(route,true)
	_observer = null
	_tape = null
	_cancel()
	eligible = false
	positions = PackedVector3Array()
	court = -1
	_entry = {}
	_key = ""
	_data = {}
	message = ""

func busy() -> bool:
	return _worker.is_started()

func _cancel():
	if busy():
		_stop.post()
		_worker.wait_to_finish()
	_missed = {}
	_job = ""
	_candidate = {}
	_pending = {}

func _start(job: String, entry: Dictionary):
	if busy() or not entry.get("receipt") is Dictionary or not entry.get("tape") is String:
		return
	if not entry.get("ticks") is int or entry.ticks < 1:
		return
	if JSON.stringify(entry.receipt.get("identity")).sha256_text()!=_key or entry.ticks!=entry.receipt.get("durationTicks"):
		return
	_candidate = entry
	_job = job
	_stop = Semaphore.new()
	var receipt_copy: Dictionary = entry.receipt.duplicate(true)
	var task := Playback.verify.bind(receipt_copy,entry.tape,_stop.try_wait)
	if job=="court":
		task = Playback.resume_court.bind(receipt_copy,entry.tape,court,_stop.try_wait)
	elif job=="warning":
		task = Playback.resume_warning.bind(receipt_copy,entry.tape,_stop.try_wait)
	elif job=="missed":
		task = Playback.resume_missed.bind(receipt_copy,entry.tape,_stop.try_wait)
	if _worker.start(task,Thread.PRIORITY_LOW)!=OK:
		_job = ""
		_candidate = {}
		_missed = {}
		message = "Replay unavailable"

func has_missed_fight() -> bool:
	return not _missed.is_empty()

func rehearse(short_run := false):
	if busy():
		return
	if _missed:
		_start("warning" if short_run else "missed",_missed)
	elif court>=0:
		_start("court",_entry)

func _publish_best(next_data: Dictionary, candidate: Dictionary) -> bool:
	var records: Dictionary = next_data.best_tapes
	records[_key] = candidate
	# Keep newer dates when the number of routes or total file size reaches its cap.
	while records.size()>64 or not _store.verify(next_data):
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
	return _store.commit(next_data)

func poll() -> Variant:
	if not busy() or _worker.is_alive():
		return null
	var result: Variant = _worker.wait_to_finish()
	var job := _job
	var candidate := _candidate
	_job = ""
	_candidate = {}
	if not _store.current():
		_pending = {}
		_missed = {}
		positions = PackedVector3Array()
		court = -1
		_entry = {}
		message = "Profile changed"
		return null
	if job in ["court","missed","warning"]:
		if not result:
			_missed = {}
			message = "Rehearsal unavailable"
		return result
	if not result:
		message = "Replay rejected"
	elif job=="win":
		var next := _data.duplicate(true)
		var before: Dictionary = next.unlocks
		next.unlocks = preload("res://awards.gd").after_verified(before,candidate.receipt,eligible)
		if _entry and _entry.ticks<=candidate.ticks:
			if before!=next.unlocks:
				if _store.commit(next):
					_data = next
				else:
					message = "Awards unsaved"
		elif not _publish_best(next,candidate):
			message = "Best unsaved"
		else:
			_data = next
			positions = result.positions
			court = result.court
			_entry = candidate
			message = "New local best"
	else:
		positions = result.positions
		court = result.court
		_entry = candidate
	if _pending:
		var next_win := _pending
		_pending = {}
		_start("win",next_win)
	return null

func status(pad: bool) -> String:
	if busy():
		if _job in ["missed","warning"]:
			return "Preparing practice…"
		return "Preparing Court…" if _job=="court" else "Verifying replay…"
	if _missed:
		return ("L3" if pad else "J")+"  Practice last fight    "+("X" if pad else "F5")+"  Last warning    •    Unranked"
	# A later failure takes priority. A stale generation cannot serve a rehearsal.
	if court>=0 and message in ["","Receipt saved","New local best"]:
		return ("L3" if pad else "J")+"   Rehearse Court     •     Best %.2f s" % (_entry.ticks/60.0)
	return message


func save_preference(key: String, settings: Dictionary) -> bool:
	if key not in ["settings","controls"]:
		return false
	var active := not _data.is_empty()
	var profile := _data if active else _store.load()
	if not profile:
		return false
	var next := profile.duplicate(true)
	next.preferences[key] = settings.duplicate(true)
	if not _store.commit(next):
		return false
	if active:
		_data = next
	return true


func backup_profile() -> Dictionary:
	var active := not _data.is_empty()
	var profile := _data if active else _store.load()
	if not profile:
		return {"ok": false, "status": "invalid"}
	return _store.export_backup(profile)
