extends SceneTree
## Run unmodified against the baseline and the private candidate. Do not retag recordings.
const Route := preload("res://route.gd")
const Receipt := preload("res://receipt.gd")
const Tape := preload("res://tape.gd")
const Playback := preload("res://playback.gd")
const Departure := preload("res://departure.gd")

const GOLDEN := ["SDK historical uss-rules-001 12164 4653bc29bf7a3fb7fd3735d868faec84ecd90026b1335e49ecf58239aeeb634c 6ce81f6227c3317acfc4a0617e3e0c3c2318996dad24273afbe094fa38536746 01dbe7f1c00edba4ecc467df174533f7ea5bf696a335d56e3a06bbbb2784d343", "SDK historical uss-rules-002 11975 947a235f0e5b9461087b21e5dafacda889f5895957c5e035d27998a01c6b8c7e 84ae4dbee719d16180f9fa88adf0377eb9eff57c2e4adab5756f810ec5af7f4d 1cf55df714c0ef509bbb7a2d0dd928c6bee0b576688c93468f5feb32eb356f52"]

func _initialize():
	for dense in [false,true]:
		if not exercise(dense):
			print("FAIL historic operation ",dense)
			quit(1)
			return
	print("PASS SDK historical 001 and 002 operations")
	quit()

func exercise(dense: bool) -> bool:
	var route := Route.new()
	var receipt := Receipt.new()
	var tape := Tape.new()
	var journey := Departure.new()
	if not route.extraction("20261212","chorus","assist",dense) or not receipt.begin(route.state,"2026-12-13"):
		return false
	var saved := [true]
	var observe := func(command,decision):
		if not tape.append(command,decision) or not receipt.observe(route.state,route.events):
			saved[0]=false
	route.accepted.connect(observe)
	for frame in 16000:
		if route.complete():
			break
		if not journey.advance(route,"phoenixSteps"):
			return false
	route.accepted.disconnect(observe)
	if not saved[0] or route.state.terminal!="extracted":
		return false
	var r := receipt.finish(route.kernel.digest())
	var encoded := tape.encode()
	if not r or not Playback.verify(r,encoded):
		return false
	var measured := str("SDK historical ",r.identity.rulesetVersion," ",r.durationTicks," ",r.stateDigest," ",r.eventsDigest," ",encoded.sha256_text())
	if measured!=GOLDEN[int(dense)]:
		return false
	print(measured)
	var f := FileAccess.open("user://"+r.identity.rulesetVersion+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"receipt":r,"tape":encoded}))
	f.close()
	return true
