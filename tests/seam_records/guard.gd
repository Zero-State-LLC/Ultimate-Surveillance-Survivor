extends SceneTree
## #27 A11 A13. A legacy operation in a Civic process must not record a
## receipt, start verification or publish a ghost in the experimental profile.
const Journal := preload("res://journal.gd")
const Route := preload("res://route.gd")
const Archive := preload("res://archive.gd")

func check() -> bool:
	var archive := Archive.new()
	if not archive.load() or archive.status != "fresh":
		return false
	for density in [false,true]:
		var legacy := Route.new()
		if not legacy.operation("standard","42","chorus","assist",density):
			return false
		var journal := Journal.new()
		journal.begin(legacy,"2026-12-13",true)
		if not journal.message or journal.eligible or journal.busy() or journal.positions:
			return false
		journal.leave(legacy)
	return archive.load().receipts.is_empty() and archive.status == "fresh"

func _initialize():
	var ok := check()
	print("PASS Civic profile guard" if ok else "FAIL Civic profile guard")
	quit(0 if ok else 1)
