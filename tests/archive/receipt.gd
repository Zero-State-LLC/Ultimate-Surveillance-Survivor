extends SceneTree
## #27 U-18 / A11 A12. Accepted input only, with the existing U-14 tape as oracle.
const Receipt := preload("res://receipt.gd")
const Route := preload("res://route.gd")
const DATE := "2026-12-13"


func abandoned() -> bool:
	var route := Route.new()
	var logbook := Receipt.new()
	if not route.extraction("123456789","civicPulse","normal"):
		return false
	if Receipt.new().begin({"tick":0,"extraction":{}},DATE) or Receipt.new().begin({"tick":0,"extraction":{},"identity":"bad"},DATE):
		return false
	if logbook.begin(route.state,"2026-02-29") or not logbook.begin(route.state,DATE):
		return false
	var digest := route.kernel.digest()
	if logbook.finish(digest) or logbook.finish("bogus",true):
		return false
	var record := logbook.finish(digest,true)
	return record.schema == "uss-receipt-001" and record.identity == route.state.identity \
		and record.date == DATE and record.durationTicks == 0 and record.outcome == "abandoned" \
		and record.eventsDigest == "".sha256_text() and record.stateDigest == digest \
		and route.kernel.digest() == digest


func operation() -> bool:
	var route := Route.new()
	var logbook := Receipt.new()
	var tape := preload("res://departure.gd").new()
	if not route.extraction("20261212","chorus","assist") or not logbook.begin(route.state,DATE):
		return false
	var peak := 0
	var damage := 0
	while not route.complete() and route.clock() < 12164:
		if not tape.advance(route,"phoenixSteps"):
			return false
		if not logbook.observe(route.state,route.events) or logbook.observe(route.state,route.events):
			return false
		peak = maxi(peak,route.state.contact.exposure)
		for event in route.events:
			if event.eventType == "damage" and event.secondaryId == route.state.player.id:
				damage += event.payload.amount
	var digest := route.kernel.digest()
	if logbook.finish(digest,true):
		return false
	var record := logbook.finish(digest)
	if not record or record.durationTicks != 12164 or record.outcome != "extracted":
		return false
	if record.eventsDigest != "6ce81f6227c3317acfc4a0617e3e0c3c2318996dad24273afbe094fa38536746" \
			or record.stateDigest != "4653bc29bf7a3fb7fd3735d868faec84ecd90026b1335e49ecf58239aeeb634c":
		return false
	var total := 0
	for amount in record.damageCauses.values():
		total += amount
	return Receipt.share(record) == "Standard · Extracted · 2026-12-13 · 3:22 · Peak Hunted" \
		and damage == 103 and total == damage and record.counters.damageTaken == damage \
		and record.contracts.cleared == ["cache","pulse","disrupt"] and record.contracts.history.size() == 3 \
		and record.cameras.total == 14 and record.upgrades.branch == "signalJammer" \
		and record.upgrades.milestones == 2 and record.peakExposure == peak \
		and record.finalExposure == route.state.contact.exposure and not logbook.finish(digest)


func privacy() -> bool:
	var route := Route.new()
	var logbook := Receipt.new()
	if not route.extraction("18446744073709551615","arcLoom","hard") or not logbook.begin(route.state,DATE):
		return false
	var record := logbook.finish(route.kernel.digest(),true)
	record.device = "PRIVATE"
	record.commands = [{"secret":"PRIVATE"}]
	record.medals = ["PRIVATE"]
	record.localId = "PRIVATE_LOCAL_ID"
	record.telemetry = {"host":"PRIVATE_HOST"}
	var expected := "Standard · Abandoned · 2026-12-13 · 0:00 · Peak Hidden"
	var shared := Receipt.share(record)
	if shared != expected or "PRIVATE" in shared or "18446744073709551615" in shared or record.stateDigest in shared or record.eventsDigest in shared:
		return false
	var spoofed_schema := record.duplicate(true)
	spoofed_schema.schema = &"uss-receipt-001"
	if Receipt.share(spoofed_schema) != "":
		return false
	for key in ["date","outcome","highestDetection","durationTicks","identity","schema"]:
		var bad := record.duplicate(true)
		bad[key] = "PRIVATE"
		if Receipt.share(bad) != "":
			return false
	record.identity.mode = "standard\nPRIVATE"
	if Receipt.share(record) != "":
		return false
	record.identity.mode = "standard"
	record.durationTicks = 3661
	record.cameras.blackout = "PRIVATE"
	return Receipt.share(record) == "Standard · Abandoned · 2026-12-13 · 1:01 · Peak Hidden"


func _initialize():
	var ok := privacy() and abandoned() and operation()
	print("PASS archive receipt" if ok else "FAIL archive receipt")
	quit(0 if ok else 1)
