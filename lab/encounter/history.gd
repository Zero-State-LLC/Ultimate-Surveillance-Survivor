extends Control
## Local run history. Only summary is suitable for an explicit copy request.
const Receipt := preload("res://receipt.gd")
const Info := preload("res://overlay.gd")
const Arsenal := preload("res://arsenal.gd")
const Palette := preload("res://large.gd")
const SLATE := Color("0d2333")
const DIM := Color("b1c6d3")
var summary := ""
var _used := 0
var _large := false
var _active := -1
var _peak := 0
var _civic := false


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1920,1080)
	accessibility_name = "Run history"
	accessibility_live = AccessibilityServer.LIVE_POLITE
	hide()


func _line(x: int, y: int, width: int, value: String, tint := Color.WHITE, px := 26,
		align := HORIZONTAL_ALIGNMENT_LEFT):
	if _used == get_child_count():
		var child := Label.new()
		child.mouse_filter = MOUSE_FILTER_IGNORE
		child.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(child)
	var label: Label = get_child(_used)
	_used += 1
	label.text = value
	label.accessibility_name = value
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", maxi(px,36) if _large else px)
	label.add_theme_color_override("font_color", tint)
	label.position = Vector2(x,y)
	label.size = Vector2(width,80 if px > 40 else 56)
	label.show()


func _draw():
	draw_rect(Rect2(0,0,1920,1080), Palette.INK)
	draw_rect(Rect2(64,146,1792,2), Palette.MINT)
	draw_rect(Rect2(64,936,1792,2), SLATE)
	if _active >= 0:
		draw_rect(Rect2(64,188+_active*144,596,128), Palette.MINT)
		draw_rect(Rect2(704,188,1152,704), SLATE)
		if summary:
			draw_rect(Rect2(746,388,1068,8),Palette.INK)
			draw_rect(Rect2(746,388,1068*_peak/1000.0,8),Palette.GOLD)
			if not _civic:
				draw_rect(Rect2(1280,440,2,399),Palette.INK)


func mouse_action(event: InputEventMouseButton, index: int, count: int) -> Dictionary:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		return {"key":KEY_UP,"index":index}
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		return {"key":KEY_DOWN,"index":index}
	if event.button_index != MOUSE_BUTTON_LEFT:
		return {"key":KEY_NONE,"index":index}
	if Rect2(1420,942,436,96).has_point(event.position):
		return {"key":KEY_ESCAPE,"index":index}
	if summary and Rect2(700,942,660,96).has_point(event.position):
		return {"key":KEY_C,"index":index}
	if _active >= 0:
		for row in mini(5,count):
			if Rect2(64,188+row*144,596,128).has_point(event.position):
				return {"key":KEY_NONE,"index":index-_active+row}
	return {"key":KEY_NONE,"index":index}

func present(receipts: Array, index: int, pad: bool, large: bool) -> void:
	_used = 0
	_large = large
	_active = -1
	_civic = false
	summary = ""
	var count := mini(50,receipts.size())
	accessibility_description = "No saved runs" if count == 0 else "Unreadable run"
	_line(64,40,850,"Run history",Palette.MINT,56)
	_line(940,52,916,"PRIVATE   /   ON THIS DEVICE",DIM,24,HORIZONTAL_ALIGNMENT_RIGHT)
	if count == 0:
		_line(260,390,1400,"No saved runs",Palette.MINT,52,HORIZONTAL_ALIGNMENT_CENTER)
		_line(260,490,1400,"Saved Quick, Standard and Daily runs appear here.",DIM,30,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_list(receipts,clampi(index,0,count-1),count)
		_line(64,962,620,"D-pad   Browse" if pad else "↑ ↓   Browse",Palette.BLUE)
	if summary:
		_line(700,962,660,("X" if pad else "C")+"   Copy summary",Palette.MINT)
	_line(1420,962,436,("B" if pad else "Esc")+"   Back",DIM,26,HORIZONTAL_ALIGNMENT_RIGHT)
	if summary:
		accessibility_description = summary
	for i in range(_used,get_child_count()):
		var unused: Label = get_child(i)
		unused.accessibility_name = ""
		unused.hide()
	queue_redraw()
	show()


func _list(receipts: Array, index: int, count: int):
	var first := clampi(index-2,0,maxi(0,count-5))
	_active = index-first
	for row in mini(5,count):
		var receipt: Variant = receipts[-1-first-row]
		var share := _validated_summary(receipt)
		var y := 196+row*144
		var tint := Palette.INK if row == _active else DIM
		if not share:
			var density: bool = receipt is Dictionary and receipt.get("identity") is Dictionary \
				and receipt.identity.get("rulesetVersion") == Info.Study.Density.VERSIONS_DENSITY.rulesetVersion
			_line(84,y+32,556,"Density run" if density else "Unreadable run",tint,28)
			if row == _active:
				_line(746,240,1068,"Run details unavailable",Palette.GOLD,46)
				if density:
					accessibility_description = "Density runs are unavailable in Run history."
					_line(746,350,1068,accessibility_description,DIM)
					_line(746,430,1068,"Play without density mode to earn awards.",DIM)
				else:
					_line(746,350,1068,"This local record is incomplete or incompatible.",DIM)
			continue
		_line(84,y,556,receipt.date+"   /   "+receipt.identity.mode.capitalize(),tint,24)
		_line(84,y+56,350,receipt.outcome.capitalize(),tint,32)
		_line(440,y+56,192,share.split(" · ")[3],tint,32,HORIZONTAL_ALIGNMENT_RIGHT)
		if row == _active:
			summary = share
			_details(receipt,index,count)


func _details(record: Dictionary, index: int, count: int):
	var id: Dictionary = record.identity
	_line(746,214,638,record.outcome.capitalize(),Palette.MINT,52)
	_line(1410,226,402,"Run %d / %d" % [index+1,count],DIM,26,HORIZONTAL_ALIGNMENT_RIGHT)
	var weapon: String = Info.NAMES[Arsenal.LOADOUTS.find(id.loadout)]
	var build: Dictionary = record.upgrades
	var path: String = build.specialization if build.specialization else build.branch
	var loadout: String = weapon+"   /   "+id.difficulty.capitalize()
	if path:
		loadout += "   /   "+Choices.title(path)
	_line(746,306,1068,loadout,Palette.BLUE,32)
	_peak = record.peakExposure
	var stats: Dictionary = record.counters
	var cameras: Dictionary = record.cameras
	_civic = Receipt.is_civic(id)
	if _civic:
		var brief := Receipt.incident(record)
		_line(746,420,1068,brief.verdict,Palette.GOLD,32)
		_line(746,482,1068,brief.chain,Color.WHITE,30)
		_line(746,544,1068,brief.tip,Palette.MINT,30)
		_line(746,606,1068,brief.network,Palette.BLUE,28)
		var nodes := "%d live Cameras  ·  %d destroyed" % [cameras.active,cameras.destroyed]
		_line(746,668,1068,brief.priority if brief.priority else nodes,Palette.BLUE,28)
		_line(746,730,1068,"Peak %s  ·  Exposure %d peak, %d final" % [
			record.highestDetection.capitalize(),_peak,record.finalExposure],DIM)
		_line(746,792,1068,"Damage %d  ·  %d defeated  ·  Sync spent %d" % [
			stats.damageTaken,stats.defeated,stats.syncSpent],DIM)
		return
	_stat(746,0,"Peak detection",record.highestDetection.capitalize(),Palette.GOLD)
	_stat(746,1,"Peak Exposure",str(_peak),Palette.GOLD)
	_stat(746,2,"Final Exposure",str(record.finalExposure))
	_stat(746,3,"Live Cameras","%d / %d" % [cameras.active,cameras.total])
	_stat(746,4,"Core contracts","%d / 3" % record.contracts.cleared.size())
	_stat(746,5,"Side jobs","%d / 3" % record.contracts.history.values().count("complete"))
	_stat(1320,0,"Damage taken",str(stats.damageTaken),Palette.ALERT)
	_stat(1320,1,"Damage dealt",str(stats.damageDealt))
	_stat(1320,2,"Defeated",str(stats.defeated))
	_stat(1320,3,"Auto-fire shots",str(stats.shots))
	_stat(1320,4,"Dodges",str(stats.dodges))
	_stat(1320,5,"Sync spent",str(stats.syncSpent))


func _stat(x: int, row: int, name_text: String, value: String, tint := Palette.MINT):
	var y := 432+row*72
	_line(x,y,276,name_text,DIM,27)
	_line(x+280,y,214,value,tint,34,HORIZONTAL_ALIGNMENT_RIGHT)


const Movement := preload("res://movement.gd")
const Choices := preload("res://choices.gd")
const Contracts := preload("res://contracts.gd")
const Extraction := preload("res://extraction.gd")


func _digest(value: Variant) -> bool:
	if not value is String or value.length() != 64:
		return false
	for character in value:
		if character not in "0123456789abcdef":
			return false
	return true


func _count(value: Variant, maximum: int = 99999999) -> bool:
	return value is int and value >= 0 and value <= maximum


func _build_ok(build: Dictionary) -> bool:
	if not build.get("perks") is Array or build.perks.size() > 7 or not _count(build.get("milestones"),7):
		return false
	for perk in build.perks:
		if perk not in Choices.PERKS:
			return false
	var branch: Variant = build.get("branch")
	var spec: Variant = build.get("specialization")
	if not branch is String or not spec is String:
		return false
	return (branch == "" or branch in Choices.PATHS) and (spec == "" or spec in Choices.PATHS.get(branch,[]))


func _contracts_ok(jobs: Dictionary) -> bool:
	const CORES := ["cache","pulse","disrupt","done"]
	if not jobs.get("cleared") is Array or jobs.cleared.size() > 3 or not jobs.get("history") is Dictionary:
		return false
	if not jobs.get("core") is String or jobs.core != CORES[jobs.cleared.size()] or jobs.cleared != CORES.slice(0,jobs.cleared.size()):
		return false
	if not jobs.get("exit") is String or (jobs.exit != "" and jobs.exit not in Extraction.PRESSURE):
		return false
	if jobs.get("side") not in Contracts.SIDES + [""] or jobs.get("sideState") not in ["available","active","complete","declined","failed"]:
		return false
	for side in jobs.history:
		if side not in Contracts.SIDES or jobs.history[side] not in ["complete","declined","failed"]:
			return false
	return jobs.get("daemon") is bool and jobs.get("moderate") is bool


# Validate the private fields independently of the public projection. This
# checks display safety only. It never promotes a run, tape or score.
func _validated_summary(record: Variant) -> String:
	if not record is Dictionary or not record.get("schema") is String:
		return ""
	var share := Receipt.share(record)
	if not share or record.durationTicks > 216000:
		return ""
	var id: Dictionary = record.identity
	if Receipt.is_civic(id):
		if not Receipt.incident(record):
			return ""
	else:
		for field in Movement.VERSIONS:
			if not id.get(field) is String or id[field] != Movement.VERSIONS[field]:
				return ""
	if id.get("loadout") not in Arsenal.LOADOUTS or id.get("difficulty") not in ["assist","normal","hard"]:
		return ""
	if not preload("res://world_rng.gd").valid_seed(id.get("seed")) or not _digest(id.get("recipeDigest")):
		return ""
	if not _digest(record.get("stateDigest")) or not _digest(record.get("eventsDigest")):
		return ""
	if not _count(record.get("peakExposure"),1000) or not _count(record.get("finalExposure"),record.peakExposure):
		return ""
	for section in ["upgrades","contracts","cameras","counters","damageCauses"]:
		if not record.get(section) is Dictionary:
			return ""
	if not _build_ok(record.upgrades) or not _contracts_ok(record.contracts):
		return ""
	var cameras: Dictionary = record.cameras
	for key in ["total","active","destroyed","suppressed"]:
		if not _count(cameras.get(key),999):
			return ""
	if not cameras.get("blackout") is bool or cameras.active + cameras.destroyed + cameras.suppressed != cameras.total:
		return ""
	for key in ["damageDealt","damageTaken","shots","defeated","dodges","syncSpent"]:
		if not _count(record.counters.get(key)):
			return ""
	var damage := 0
	for kind in record.damageCauses:
		if kind not in Info.TYPES or not _count(record.damageCauses[kind]):
			return ""
		damage += record.damageCauses[kind]
	return share if damage == record.counters.damageTaken else ""
