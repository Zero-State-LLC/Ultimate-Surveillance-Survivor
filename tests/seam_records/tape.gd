extends SceneTree
## #27 A11 A12. The wire keeps command 001 frames. Their envelopes must
## not become admissible to the other replay verifier by changing a label.
const Tape := preload("res://tape.gd")
const STEP := {"tick":1, "moveX":127, "moveZ":0, "choiceId":null,
	"dodge":true, "interact":false, "targetCycle":false}

func check() -> bool:
	var recorder := Tape.new()
	if not recorder.append(STEP,"accept"):
		return false
	var wire := recorder.encode()
	var frame := "fe7f09"
	var legacy := "UT1:" + frame.sha256_text() + ":" + frame
	if not wire.begins_with("UT2:") or not wire.ends_with(":" + frame):
		return false
	return Tape.decode(wire) == [{"command":STEP,"decision":"accept"}] \
		and not Tape.decode(legacy) and not Tape.decode("UT2:" + legacy.substr(4))

func _initialize():
	var ok := check()
	print("PASS Civic tape" if ok else "FAIL Civic tape")
	quit(0 if ok else 1)
