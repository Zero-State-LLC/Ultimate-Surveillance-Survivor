extends SceneTree
## #27 A11 A13. Independent observer inputs, never submitted for promotion.
## Digest placeholders here describe shapes only. The journal test uses real runs.
const Receipt := preload("res://receipt.gd")
const Archive := preload("res://archive.gd")
const History := preload("res://history.gd")
const Awards := preload("res://awards.gd")
const DATE := "2026-12-13"
const ID := {
	"rulesetVersion":"uss-rules-003", "contentVersion":"uss-content-003",
	"arenaVersion":"uss-civic-seam-002", "generatorVersion":"uss-worldgen-002",
	"commandVersion":"uss-command-001", "replayVersion":"uss-replay-002",
	"profileVersion":"uss-save-002", "mode":"daily", "difficulty":"normal",
	"loadout":"chorus", "seed":"7690812252781183953",
	"recipeDigest":"0000000000000000000000000000000000000000000000000000000000000000"
}

func snapshot() -> Dictionary:
	return {"tick":0, "identity":ID.duplicate(), "terminal":"", "checkpoint":{},
		"player":{"id":"124"}, "extraction":{"active":"", "hold":0}, "gates":[],
		"contact":{"exposure":0, "detection":"hidden"},
		"nodes":{"activeCameras":14, "totalCameras":14, "destroyedCameras":0, "blackout":false},
		"contracts":{"core":"cache","cleared":[],"history":{},"side":"token","sideState":"available"},
		"build":{"branch":"", "specialization":"", "perks":[], "milestones":0}}

func edition() -> bool:
	var observer := Receipt.new()
	var state := snapshot()
	for field in ID:
		if field.ends_with("Version"):
			var stale := snapshot()
			stale.identity[field] = "obsolete"
			if observer.begin(stale,DATE):
				return false
	var wrong := snapshot()
	wrong.identity.difficulty = "assist"
	if observer.begin(wrong,DATE) or observer.begin(state,"2026-12-14") or not observer.begin(state,DATE):
		return false
	var record := observer.finish("0".repeat(64),true)
	if record.get("schema") != "uss-receipt-002" or Receipt.share(record) != "Daily · Abandoned · 2026-12-13 · 0:00 · Peak Hidden":
		return false
	var archive := Archive.new()
	var data := {"preferences":{}, "unlocks":{}, "receipts":[record], "best_tapes":{}}
	if not archive.verify(data):
		return false
	record.schema = "uss-receipt-001"
	if Receipt.share(record) or archive.verify(data):
		return false
	record.schema = "uss-receipt-002"
	record.identity.replayVersion = "uss-replay-001"
	return not Receipt.share(record) and not archive.verify(data)

func incident() -> bool:
	var observer := Receipt.new()
	var state := snapshot()
	if not observer.begin(state,DATE):
		return false
	# A delivered copy and a blocked copy of the next report coexist.
	# The fatal impact must retain its own warning, even with other warnings in flight.
	var events := {
		34:[["alertEmitted","71","71",{"source":"71","sequence":1,"emittedTick":34}]],
		46:[["alertDelivered","71","73",{"source":"71","sequence":1,"emittedTick":34}]],
		58:[["alertDelivered","73","76",{"source":"71","sequence":1,"emittedTick":34}]],
		60:[["alertDropped","71","73",{"source":"71","sequence":2,"emittedTick":59}]],
		70:[["transitPriority","205","74",{"stripId":"west","until":190}]],
		154:[["warning","206","124",{"id":"400"}]],
		190:[["nodeRestored","74","124",{}],
			["damage","206","124",{"kind":"sutroSignalWitch","amount":8,"id":"400"}]]
	}
	for tick in range(1,191):
		state.tick = tick
		if tick == 190:
			state.terminal = "death"
		var frame := []
		for e in events.get(tick,[]):
			frame.append({"eventType":e[0],"tick":tick,"ordinal":frame.size(),"primaryId":e[1],
				"secondaryId":e[2],"payload":e[3]})
		if not observer.observe(state,frame):
			return false
	var record := observer.finish("0".repeat(64))
	if not record.has("incident"):
		return false
	var brief := Receipt.incident(record)
	if not brief or "Witch" not in brief.chain or "0.60" not in brief.chain or "8 HP" not in brief.chain:
		return false
	for word in ["71","76","2 delivered","1 cut"]:
		if word not in brief.network:
			return false
	if "205" not in brief.priority or "74" not in brief.priority or "restored" not in brief.priority:
		return false
	if "Witch" not in brief.tip or not brief.verdict or "Witch" in Receipt.share(record):
		return false
	for large in [false,true]:
		if not history(record,brief,large):
			return false
	record.incident.hit.kind = "PRIVATE"
	return Receipt.incident(record).is_empty()

func history(record: Dictionary, brief: Dictionary, large: bool) -> bool:
	var view := History.new()
	root.add_child(view)
	view.present([record],0,false,large)
	var names := []
	var boxes := []
	for line in view.get_children():
		if not line.visible:
			continue
		var px: int = line.get_theme_font_size("font_size")
		var width: float = line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var box: Rect2 = line.get_rect()
		if width > box.size.x or not Rect2(0,0,1920,1080).encloses(box) or px < (36 if large else 18):
			print("FAIL history layout ", line.text, " ", width, " ",box)
			view.free()
			return false
		for other in boxes:
			if other.intersects(box):
				print("FAIL overlap ",line.text," ",box," ",other)
				view.free()
				return false
		names.append(line.text)
		boxes.append(box)
	var ok: bool = view.summary == Receipt.share(record) and brief.chain in names and brief.tip in names \
		and brief.network in names and brief.priority in names
	view.free()
	return ok

func awards() -> bool:
	# A projection fixture only. Journal exercises promotion with a real verified win.
	var state := snapshot()
	var observer := Receipt.new()
	if not observer.begin(state,DATE):
		return false
	state.tick = 1
	state.gates = ["daemon","moderate"]
	state.contracts.core = "done"
	state.contracts.cleared = ["cache","pulse","disrupt"]
	state.terminal = "extracted"
	state.extraction.active = "phoenixSteps"
	state.extraction.hold = 300
	if not observer.observe(state,[]):
		return false
	var record := observer.finish("0".repeat(64))
	if Awards.medals(record) != ["Daily Dispatch","Unscathed"] or Awards.after_verified({},record,false):
		return false
	if "Phoenix Steps held 5.0 s" not in Receipt.incident(record).chain:
		return false
	record.identity.seed = "2921657041927289805"
	return not Awards.medals(record)

func _initialize():
	check.call_deferred()

func check():
	var ok := edition() and incident() and awards()
	print("PASS Civic receipt" if ok else "FAIL Civic receipt")
	quit(0 if ok else 1)
