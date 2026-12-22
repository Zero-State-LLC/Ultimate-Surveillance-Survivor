extends RefCounted
## A disposable or recorded Custom operation. The same Route accepts live and UT1 input.
const Kit := preload("res://sdk_kit.gd")
const Wire := preload("res://sdk_wire.gd")
const Library := preload("res://sdk_library.gd")
const Receipt := preload("res://receipt.gd")
const Tape := preload("res://tape.gd")
const Calendar := preload("res://calendar.gd")
var watching := false
var verified := false
var message := ""
var last := {}
var _db: Library
var _lock := {}
var _receipt: Receipt
var _tape: Tape
var _frames := []
var _index := 0
var _expected := {}
var _connection := Callable()
var _temporary := false

func start(db: Library, selection: Dictionary, route, mode: String, seed: String, kit: String, difficulty: String, date: String, temporary := false) -> bool:
	if db.in_use or not selection.get("ok",false) or mode not in ["quick","standard"] or not Calendar.seed(date):
		return false
	if not route.custom_operation(mode,seed,kit,difficulty,selection.slots.get("city",{})):
		return false
	_receipt = Receipt.new()
	if not _receipt.begin(route.state,date):
		_receipt = null
		return false
	_db = db
	_db.in_use = true
	_temporary = temporary
	_lock = selection.lock.duplicate(true)
	_tape = Tape.new()
	_connection = _accept.bind(route)
	route.accepted.connect(_connection)
	watching = false
	verified = false
	last = {}
	message = "Studio test   /   Unsaved" if temporary else "Custom   /   Local only"
	return true

func _accept(cmd: Dictionary, decision: String, route):
	if not _receipt:
		return
	if not _receipt.observe(route.state,route.events) or not _tape.append(cmd,decision):
		message = "Recording interrupted"
		_receipt = null
	elif route.complete():
		_finish(route,false)

func _finish(route,abandoned: bool):
	var r := _receipt.finish(route.kernel.digest(),abandoned)
	_receipt = null
	if not r:
		message = "Recording interrupted"
		return
	last = {"schema":"uss-custom-run-001","lock":_lock,"receipt":r,"tape":_tape.encode()}
	if _temporary:
		message = "Studio test   /   "+r.outcome.capitalize()
	elif _db.record(last):
		message = "Saved to Custom history"
	else:
		message = "Custom run unsaved"

func leave(route):
	if _connection.is_valid() and route.accepted.is_connected(_connection):
		route.accepted.disconnect(_connection)
	if _receipt and not watching and route.clock()>0:
		_finish(route,true)
	_receipt = null
	_connection = Callable()
	_tape = null
	watching = false
	_expected = {}
	_frames = []
	if _db:
		_db.in_use = false
	_db = null

static func prepare(db: Library, entry: Dictionary) -> Dictionary:
	if not db.data or entry.get("schema")!="uss-custom-run-001" or not entry.get("lock") is Dictionary:
		return Wire.fail("unavailable","history","This Custom recording is incompatible.")
	var context := Kit.restore(db.data.catalog,entry.lock)
	if not context.ok:
		return context
	var r: Variant = entry.get("receipt")
	if not r is Dictionary or r.get("schema")!=Receipt.SCHEMA or not r.get("identity") is Dictionary or not entry.get("tape") is String:
		return Wire.fail("receipt","history","This summary has no playable recording.")
	for k in ["mode","seed","difficulty","loadout"]:
		if not r.identity.get(k) is String:
			return Wire.fail("identity",k,"This recording has an incomplete identity.")
	if not r.get("date") is String or not Calendar.seed(r.date) or r.identity.mode not in ["quick","standard"]:
		return Wire.fail("mode","history","This recording requires a different edition.")
	var frames := Tape.decode(entry.tape)
	# A choice is recorded against the upcoming tick without advancing it.
	var elapsed := 0
	if frames:
		var last_command: Dictionary = frames.back().command
		elapsed = last_command.tick-int(last_command.choiceId!=null)
	if not frames or elapsed!=r.get("durationTicks"):
		return Wire.fail("tape","history","Inputs are damaged or only the summary was retained.")
	return {"ok":true,"selection":context,"receipt":r.duplicate(true),"frames":frames}

func replay(db: Library, playback: Dictionary, route) -> bool:
	if db.in_use or not playback.get("ok",false):
		return false
	var id: Dictionary = playback.receipt.identity
	var city: Dictionary = playback.selection.slots.get("city",{})
	if not route.custom_operation(id.mode,id.seed,id.loadout,id.difficulty,city) or route.state.identity!=id:
		message = "Replay unavailable   /   World identity changed"
		return false
	_receipt = Receipt.new()
	if not _receipt.begin(route.state,playback.receipt.date):
		_receipt = null
		return false
	_db = db
	_db.in_use = true
	watching = true
	verified = false
	_expected = playback.receipt
	_frames = playback.frames
	_index = 0
	message = "Local replay   /   Home to exit"
	return true

func step(route) -> bool:
	if not watching:
		return false
	var frame: Dictionary = _frames[_index]
	_index += 1
	if route.move(frame.command,frame.decision) and _receipt.observe(route.state,route.events):
		if _index < _frames.size() and not route.complete():
			return true
		var record := _receipt.finish(route.kernel.digest(),_expected.outcome=="abandoned")
		verified = _index==_frames.size() and not record.is_empty() and record==_expected
	watching = false
	_receipt = null
	message = "Replay verified   /   Home to exit" if verified else "Replay mismatch   /   Home to exit"
	return verified
