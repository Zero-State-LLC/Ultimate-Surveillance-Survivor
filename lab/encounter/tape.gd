extends RefCounted
## U-18. Accepted inputs only. Identity, pending offers and terminal verification
## belong to the enclosing receipt and the replaying authority.
const Calendar := preload("res://calendar.gd")
const MAX_TICKS := 216000
# Branch, specialization, two milestones and up to three optional rewards.
const MAX_PICKS := 7
const HEADER := 69
const MAX_BYTES := HEADER + 6 * (MAX_TICKS + MAX_PICKS)
const DECISIONS := ["", "accept", "decline"]
# Command 001 preserves frame order and bounds across both replay envelopes.
const PICKS := ["signalJammer", "ricochetPulse", "ghostStep", "deadAir", "shortMemory",
	"longWire", "closedCircuit", "longFade", "slipstream", "vitality", "quickRecovery",
	"fieldDiscipline", "kineticCadence", "breachGuard", "tacticalReserve", "heal"]
var _bytes := PackedByteArray()
var _ticks := 0
var _picks := 0
var _civic: bool


func _init(civic: bool = Calendar.civic_enabled()):
	_civic = civic


func append(command: Dictionary, decision: String) -> bool:
	if command.size()!=7 or not command.has("choiceId") or decision not in DECISIONS:
		return false
	for key in command:
		if typeof(key)!=TYPE_STRING:
			return false
	if typeof(command.get("tick"))!=TYPE_INT or command.tick!=_ticks+1 or _ticks>=MAX_TICKS:
		return false
	for axis in ["moveX","moveZ"]:
		if typeof(command.get(axis))!=TYPE_INT or command[axis] < -127 or command[axis] > 127:
			return false
	for button in ["dodge","targetCycle","interact"]:
		if typeof(command.get(button))!=TYPE_BOOL:
			return false
	# Active frames use three button bits and a side-job decision. A choice
	# occupies its own frame at the next tick without advancing the clock.
	var code := int(command.dodge) | int(command.targetCycle)<<1 | int(command.interact)<<2 | DECISIONS.find(decision)<<3
	if command.choiceId == null:
		_ticks += 1
	else:
		if typeof(command.choiceId)!=TYPE_STRING or command.choiceId not in PICKS:
			return false
		if code or command.moveX or command.moveZ or not _ticks or _picks>=MAX_PICKS:
			return false
		code = 32 + PICKS.find(command.choiceId)
		_picks += 1
	_bytes.append(command.moveX+127)
	_bytes.append(command.moveZ+127)
	_bytes.append(code)
	return true


func encode() -> String:
	if _bytes.is_empty():
		return ""
	var payload := _bytes.hex_encode()
	return ("UT2:" if _civic else "UT1:") + _checksum(payload,_civic) + ":" + payload


static func _checksum(payload: String, civic: bool) -> String:
	return ("UT2:" + payload).sha256_text() if civic else payload.sha256_text()


static func decode(text: String, civic: bool = Calendar.civic_enabled()) -> Array:
	if text.length()>MAX_BYTES or text.length()<=HEADER or (text.length()-HEADER)%6:
		return []
	if not text.begins_with("UT2:" if civic else "UT1:") or text[HEADER-1]!=":":
		return []
	var payload := text.substr(HEADER)
	if payload[0] in ["+","-"] or _checksum(payload,civic)!=text.substr(4,64) or not payload.is_valid_hex_number(false):
		return []
	var data := payload.hex_decode()
	if data.hex_encode()!=payload:
		return []
	var frames := []
	var ticks := 0
	var picks := 0
	for offset in range(0,data.size(),3):
		var x := data[offset]-127
		var z := data[offset+1]-127
		var code := data[offset+2]
		if ticks>=MAX_TICKS or x>127 or z>127:
			return []
		var command := {"tick":ticks+1,"moveX":x,"moveZ":z,"choiceId":null,
			"dodge":false,"targetCycle":false,"interact":false}
		var decision := ""
		if code>=32:
			if x or z or code>=32+PICKS.size() or not ticks or picks>=MAX_PICKS:
				return []
			command.choiceId = PICKS[code-32]
			picks += 1
		else:
			if code>>3 >= DECISIONS.size():
				return []
			decision = DECISIONS[code>>3]
			command.dodge = bool(code & 1)
			command.targetCycle = bool(code & 2)
			command.interact = bool(code & 4)
			ticks += 1
		frames.append({"command":command,"decision":decision})
	return frames
