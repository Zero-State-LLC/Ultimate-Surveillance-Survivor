extends SceneTree
## U-18. Verify strict input recording, then replay through a fresh kernel twice.
const Tape := preload("res://tape.gd")
const Route := preload("res://route.gd")
const Choices := preload("res://choices.gd")
const STEP := {"tick":1,"moveX":127,"moveZ":-127,"interact":true,"targetCycle":false,"dodge":true,"choiceId":null}
const PICK := {"tick":2,"moveX":0,"moveZ":0,"interact":false,"targetCycle":false,"dodge":false,"choiceId":"heal"}


class Capture extends "res://route.gd":
	var recorded := Tape.new()

	func move(command: Dictionary, decision := "") -> bool:
		var input := command.duplicate()
		input["tick"] = clock()+1
		return super.move(command,decision) and recorded.append(input,decision)


func envelope(payload: String) -> String:
	return "UT1:"+payload.sha256_text()+":"+payload


func codec() -> bool:
	var tape := Tape.new()
	if tape.encode() or not tape.append(STEP,"decline"):
		return false
	# X+127=254, Z+127=0, decline + interact + dodge = 21.
	var text := envelope("fe0015")
	if tape.encode()!=text or Tape.decode(text)!=[{"command":STEP,"decision":"decline"}]:
		return false
	for malformed in ["",text.left(-1),text+"000000",text.replace("UT1","UT2"),text.replace("fe0015","fe0016")]:
		if Tape.decode(malformed):
			return false
	# Even with a recomputed checksum, reject unknown codes, invalid axes,
	# noncanonical encodings, movement during a pick and too many picks.
	for payload in ["","fe","FE0015","-e0015","xx0015","ff0000","00ff00","000018","00001f",
			"7f7f20","fe00157f7f30","fe00157e7f20","fe0015"+"7f7f20".repeat(8)]:
		if Tape.decode(envelope(payload)):
			return false
	for patch in [{"tick":1},{"tick":3},{"tick":2.0},{"moveX":128},{"moveZ":-128},{"moveX":true},
			{"interact":1},{"targetCycle":"yes"},{"dodge":null},{"extra":0},{"choiceId":0},
			{"choiceId":"unknown"},{"choiceId":"heal"}]:
		var invalid := STEP.duplicate()
		invalid.tick = 2
		invalid.merge(patch,true)
		if tape.append(invalid,""):
			return false
	if tape.append(PICK,"accept") or tape.append(PICK,"maybe") or tape.encode()!=text:
		return false
	var choices := Choices.PERKS + Choices.PATHS.keys() + ["heal"]
	for options in Choices.PATHS.values():
		choices.append_array(options)
	for pick in choices:
		var one := Tape.new()
		var select := PICK.duplicate()
		select.choiceId = pick
		var next := STEP.duplicate()
		next.tick = 2
		next.targetCycle = true
		if not one.append(STEP,"") or not one.append(select,"") or not one.append(next,"accept"):
			return false
		if Tape.decode(one.encode())!=[{"command":STEP,"decision":""},{"command":select,"decision":""},{"command":next,"decision":"accept"}]:
			return false
	return true


func capacity() -> bool:
	var tape := Tape.new()
	var cmd := STEP.duplicate()
	if not tape.append(cmd,""):
		return false
	for i in 7:
		if not tape.append(PICK,""):
			return false
	if tape.append(PICK,""):
		return false
	for tick in range(2,216001):
		cmd.tick = tick
		if not tape.append(cmd,""):
			return false
	cmd.tick = 216001
	if tape.append(cmd,""):
		return false
	var text := tape.encode()
	if text.length()!=1296111 or text.length()>4194304 or Tape.decode(text+"000000"):
		return false
	var frames := Tape.decode(text)
	return frames.size()==216007 and frames.back().command.tick==216000


func extraction() -> bool:
	var source := Capture.new()
	var path := preload("res://departure.gd").new()
	if not source.operation("standard","20261212","chorus","assist"):
		return false
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	for i in 12200:
		if source.complete():
			break
		if not path.sidestep(source):
			return false
		trace.update(JSON.stringify(source.events).to_utf8_buffer())
	if source.state.terminal!="extracted" or source.clock()!=12164:
		return false
	var text := source.recorded.encode()
	var frames := Tape.decode(text)
	if frames.size()!=source.clock()+7:
		return false
	var expected := trace.finish()
	for i in 2:
		var replay := Route.new()
		if not replay.operation("standard","20261212","chorus","assist"):
			return false
		trace.start(HashingContext.HASH_SHA256)
		for frame in frames:
			var reply := replay.kernel.step(frame.command,frame.decision)
			if not reply.ok:
				return false
			trace.update(JSON.stringify(reply.events).to_utf8_buffer())
		if trace.finish()!=expected or replay.kernel.digest()!=source.kernel.digest():
			return false
	print("PASS archive tape ",text.length()," bytes ",frames.size()," inputs x3 ",expected.hex_encode()," ",source.kernel.digest())
	return true


func _initialize():
	for test in [codec,capacity,extraction]:
		if not test.call():
			print("FAIL archive tape ",test.get_method())
			quit(1)
			return
	quit()
