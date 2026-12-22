extends RefCounted
## Capture a verified personal best without reading or writing a profile.
const Tape := preload("res://tape.gd")
const Receipt := preload("res://receipt.gd")
const Playback := preload("res://playback.gd")
var _tape: Tape
var _receipt := Receipt.new()
var _valid := false

func begin(route):
	_tape = Tape.new(Receipt.is_civic(route.state.identity))
	_valid = _receipt.begin(route.state,"2026-12-13")
	route.accepted.connect(_accepted.bind(route))

func _accepted(input: Dictionary, decision: String, route):
	_valid = _valid and _tape.append(input,decision) and _receipt.observe(route.state,route.events)

func finish(route) -> PackedVector3Array:
	route.accepted.disconnect(_accepted.bind(route))
	if not _valid:
		return PackedVector3Array()
	var verified := Playback.verify(_receipt.finish(route.kernel.digest()),_tape.encode())
	return verified.get("positions",PackedVector3Array())
