extends SceneTree
## #27 U-18 A11 A12. Original U-14 route, including frozen choice frames.
const Playback := preload("res://playback.gd")
const Tape := preload("res://tape.gd")
const Receipt := preload("res://receipt.gd")
const Departure := preload("res://departure.gd")


class Recording extends "res://route.gd":
	var tape := Tape.new()
	var receipt := Receipt.new()
	var court := -1
	var court_digest := ""

	func move(command: Dictionary, decision := "") -> bool:
		var input := command.duplicate()
		input["tick"] = clock()+1
		if not super.move(command,decision):
			return false
		if court < 0 and state.player.surface == "26":
			court = clock()
			court_digest = kernel.digest()
		return tape.append(input,decision) and receipt.observe(state,events)


var polls := 0


func cancelled() -> bool:
	polls += 1
	return polls >= 3


func rejection(record: Dictionary, text: String) -> bool:
	if Playback.verify({},text) or Playback.verify(record,"") or Playback.verify(record,text.left(-1)):
		return false
	# A fresh UT1 checksum cannot make a side-job decision legal twice.
	var payload := text.substr(Tape.HEADER)
	payload = "fe7f08fe7f08" + payload.substr(12)
	if Playback.verify(record,"UT1:" + payload.sha256_text() + ":" + payload):
		return false
	for field in ["schema","durationTicks","date","identity","outcome"]:
		var bad := record.duplicate(true)
		bad[field] = []
		if Playback.verify(bad,text):
			return false
	for version_key in ["replayVersion","rulesetVersion","contentVersion","profileVersion"]:
		var stale := record.duplicate(true)
		stale.identity[version_key] = "obsolete"
		if Playback.verify(stale,text):
			return false
	var stale := record.duplicate(true)
	stale.identity.seed = 42
	if Playback.verify(stale,text):
		return false
	if Playback.verify(record,text,cancelled) or polls != 3:
		return false
	# Replacing a private statistic must fail even with untouched final hashes.
	stale = record.duplicate(true)
	stale.counters.shots = float(record.counters.shots)
	return Playback.verify(stale,text).is_empty()


func trial() -> bool:
	var run := Recording.new()
	if not run.extraction("20261212","chorus","assist") or not run.receipt.begin(run.state,"2026-12-13"):
		return false
	var driver := Departure.new()
	while not run.complete() and run.clock() < 12164:
		if not driver.advance(run,"phoenixSteps"):
			return false
	var record := run.receipt.finish(run.kernel.digest())
	var text := run.tape.encode()
	if not record or record.outcome != "extracted" or run.court <= 0:
		return false
	if not rejection(record,text):
		return false
	var worker := Thread.new()
	if worker.start(Playback.verify.bind(record,text)) != OK:
		return false
	var result: Dictionary = worker.wait_to_finish()
	if not result or result.court != run.court or result.positions.size() != 12165:
		return false
	if result.positions[0] != Vector3(-72,0,0) or result.positions[run.court].y != 4:
		return false
	if Playback.resume_court(record,text,-1) != null:
		return false
	var rehearsal: Variant = Playback.resume_court(record,text,run.court)
	if rehearsal == null or rehearsal.clock() != run.court or rehearsal.kernel.digest() != run.court_digest:
		return false
	if not Departure.new().advance(rehearsal,"phoenixSteps") or rehearsal.clock() != run.court+1:
		return false
	if run.kernel.digest() != record.stateDigest:
		return false
	var p: Dictionary = run.state.player
	return result.positions[12164] == Vector3(p.x,p.y,p.z)/256


func _initialize():
	var ok := trial()
	print("PASS archive playback" if ok else "FAIL archive playback")
	quit(0 if ok else 1)
