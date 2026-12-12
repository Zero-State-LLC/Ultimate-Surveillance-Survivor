extends SceneTree
## U-14 / A09, A10, A12. Entry ticks measured on the all-jobs Court tape.
const Route := preload("res://route.gd")
const Departure := preload("res://departure.gd")
const EXITS := {
	"phoenixSteps":{"entry":11865,"required":300,"pressure":3},
	"serviceGate":{"entry":13675,"required":360,"pressure":2},
	"transitExit":{"entry":14317,"required":420,"pressure":1},
}
var route := Route.new()
var armed := 0
var ended := 0
var arrivals := 0
var warnings := {}
var last := 0
var attacks := 0
var actors := []
var balance := 0

func tokens() -> int:
	var total := 0
	for bank in route.state.director.districts.values():
		total += bank.tokens
	return total


func check_events() -> bool:
	for event in route.events:
		match event.eventType:
			"extractionArmed":
				armed += 1
				if route.state.contracts.history != {"token":"complete","restore":"complete","rescue":"complete"}:
					return false
				var candidates := {}
				for pad in route.state.extraction.routes:
					if pad.kind not in EXITS or pad.kind in candidates or pad.radius != 512:
						return false
					if pad.required != EXITS[pad.kind].required or pad.pressure != EXITS[pad.kind].pressure:
						return false
					candidates[pad.kind] = true
				if candidates.size() != EXITS.size():
					return false
			"studyEnded":
				ended += 1
				if event.payload.result != "extracted" or not route.complete():
					return false
			"warning":
				if event.primaryId in actors:
					attacks += 1
			"arrivalWarning", "reinforcement", "arrivalCancelled":
				if not route.state.extraction.active:
					continue
				if event.eventType == "arrivalCancelled":
					warnings.erase(event.primaryId)
					continue
				var slot: Dictionary = event.payload
				var kind: String = {"phoenixSteps":"sutroSignalWitch","serviceGate":"fogAnalyticsCloud","transitExit":"interceptorDrone"}[route.state.extraction.active]
				if not slot.get("summoned",false) or slot.kind != kind or slot.cost!=(5 if kind=="interceptorDrone" else 6):
					return false
				if event.eventType == "arrivalWarning":
					if slot.dueTick != route.clock()+60:
						return false
					warnings[event.primaryId] = slot
				else:
					if warnings.get(event.primaryId) != slot or slot.dueTick != route.clock():
						return false
					warnings.erase(event.primaryId)
					if route.clock()-last<120 or balance-tokens()!=slot.cost:
						return false
					last = route.clock()
					actors.append(event.secondaryId)
					arrivals += 1
	return true


func trial(kind: String) -> bool:
	var tape := Departure.new()
	if not route.extraction("20261212","chorus","assist"):
		return false
	var expected: Dictionary = EXITS[kind]
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	while route.clock() < expected.entry + expected.required - 1:
		balance = tokens()
		if not tape.advance(route,kind) or not check_events():
			return false
		trace.update(JSON.stringify(route.events).to_utf8_buffer())
		var status: Dictionary = route.state.extraction
		if not armed and status.routes:
			return false
		var hold := maxi(0,route.clock()-expected.entry+1)
		if status.hold != hold or status.active != (kind if hold else ""):
			return false
		if status.won != (hold == expected.required):
			return false
	if armed != 1 or ended != 1 or route.state.terminal != "extracted" or route.state.pulse.hp <= 0:
		return false
	if (kind=="phoenixSteps" and attacks<1) or arrivals < 1 or arrivals > expected.pressure:
		return false
	print("PASS Extraction ",kind," ",route.clock()," ",trace.finish().hex_encode()," ",route.kernel.digest())
	return true


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in EXITS or not trial(args[0]):
		print("FAIL Extraction ",args," ",route.clock()," ",route.state.get("terminal")," arrivals ",arrivals)
		quit(1)
		return
	quit()
