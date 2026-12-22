extends RefCounted
## A bounded undo history of complete, editable projects. Camera and selection
## are workspace state. Neither can change the kit identity.
const Kit := preload("res://sdk_kit.gd")
const Wire := preload("res://sdk_wire.gd")
const City := preload("res://sdk_city.gd")
const Stream := preload("res://world_rng.gd")
const HISTORY := 64
const DRAFT := "user://studio-draft.json"
const PRIOR := "user://studio-previous.json"
const RECENT := "user://studio-recent.json"

var project := {}
var _past: Array[Dictionary] = []
var _future: Array[Dictionary] = []
var _typing := ""
var _saved := ""
var _reviewed := {}
var path := ""
var seed := "2107"
var mode := "quick"


func start(kind: String) -> void:
	_replace(Kit.template(kind), "")


func _replace(content: Dictionary, file: String) -> void:
	project = content
	path = file
	_saved = Kit.sha(project)
	_past.clear()
	_future.clear()
	end_typing()


func end_typing() -> void:
	_typing = ""


func edit(fields: Dictionary, key: String, value: Variant, typing := "") -> void:
	if fields[key] == value:
		return
	if not typing or typing != _typing:
		_past.push_back(project.duplicate(true))
		if _past.size() > HISTORY:
			_past.pop_front()
	_typing = typing
	_future.clear()
	fields[key] = value


func can_step(forward: bool) -> bool:
	return not (_future if forward else _past).is_empty()


func step(forward: bool) -> void:
	if not can_step(forward):
		return
	end_typing()
	var source := _future if forward else _past
	var destination := _past if forward else _future
	destination.push_back(project)
	project = source.pop_back()


func dirty() -> bool:
	return not project.is_empty() and _saved != Kit.sha(project)


# Compatibility and layout tags have no editable control. Keep the active
# document when those tags are unsupported. Field errors can still be fixed.
func _editable(file: String) -> Dictionary:
	var result := Kit.load_project(file)
	if not result.ok:
		return result
	var p: Dictionary = result.project
	var expected: Dictionary = Kit.template("harbor").manifest
	for key in ["schema", "sdk", "scope", "rules"]:
		if p.manifest[key] != expected[key]:
			return Wire.fail("compatibility", "manifest." + key, "Open a private Creator Studio project for SDK " + expected.sdk + ".")
	if p.manifest.type == "city" and City.template(p.declaration.layout).is_empty():
		return Wire.fail("layout", "declaration.layout", "Open a city made from a supported layout.")
	return result


func open(file: String) -> Dictionary:
	var package := file.get_extension().to_lower() == "usskit"
	if not package and file.get_extension().to_lower() != "json":
		return Wire.fail("extension", "file", "Select a .json project or a .usskit package.")
	var result := Kit.read(file) if package else _editable(file)
	if result.ok:
		_replace(result.project, "" if package else file)
		_remember(file)
	return result


func save(file: String) -> Dictionary:
	if not Kit.save_project(project, file):
		return Wire.fail("save", "file", "Choose a writable .json file for the editable project.")
	path = file
	_saved = Kit.sha(project)
	_remember(file)
	return {"ok": true}


func checkpoint() -> bool:
	var previous := _editable(DRAFT)
	if previous.ok:
		if previous.project == project:
			return true
		if not Kit.save_project(previous.project, PRIOR):
			return false
	return Kit.save_project(project, DRAFT)


func recovery() -> Dictionary:
	var saved := _editable(DRAFT)
	if saved.ok:
		return saved
	var backup := _editable(PRIOR)
	backup.fallback = true
	return backup


func recover() -> Dictionary:
	var saved := recovery()
	if saved.ok:
		_replace(saved.project, "")
		_saved = ""
	return saved


func recent() -> Array:
	var result := Wire.read_file(RECENT, true)
	if not result.ok or not result.data.get("files") is Array:
		return []
	return result.data.files.slice(0, 4).filter(func(f): return f is String and f.is_absolute_path())


func _remember(file: String) -> void:
	var files := recent()
	files.erase(file)
	files.push_front(file)
	Wire.write_file(RECENT, {"files": files.slice(0, 4)})


func check() -> Dictionary:
	var valid := Kit.check(project)
	if not valid.ok:
		return valid
	if project.manifest.dependencies:
		var slots := _review_slots(project.manifest.dependencies)
		if not slots.ok:
			return slots
		valid.unverified = slots.unverified
	if not Stream.valid_seed(seed):
		return Wire.fail("seed", "request.seed", "Use a decimal seed from 0 to %s without leading zeroes." % Stream.MAX_SEED)
	if valid.slot == "city":
		var city := City.compile(project.declaration, seed, mode)
		if not city.ok:
			return city
		valid.recipe = city.recipe
		valid.recipeDigest = city.recipeDigest
	return valid


func pack(file: String) -> Dictionary:
	var result := check()
	return Kit.pack(project, file) if result.ok else result


func pin(file: String) -> Dictionary:
	var kit := Kit.read(file)
	if not kit.ok:
		return kit
	var m: Dictionary = project.manifest
	var list: Array = m.dependencies.duplicate(true)
	var companion := Kit.pin(kit.project)
	# A saved pin carries an exact identity, but no slot. Re-selecting the file
	# restores its slot evidence for this session without editing the project.
	_reviewed[kit.sha256] = {"slot":kit.slot, "pin":companion, "pins":kit.project.manifest.dependencies}
	if list.has(companion):
		var verified := _review_slots(list)
		verified.unchanged = true
		return verified
	if list.any(func(p): return not _reviewed.has(p.sha256)):
		return Wire.fail("unverified", "dependencies", "Select each existing companion file again before adding one, or clear the list.")
	if m.id == companion.id or list.any(func(other): return other.id == companion.id):
		return Wire.fail("duplicate", "dependencies", "Use a different ID, or clear the pins to replace an existing one.")
	if list.size() >= 3:
		return Wire.fail("count", "dependencies", "A project can require at most three other kits.")
	list.append(companion)
	var status := _review_slots(list)
	if not status.ok:
		return status
	list.sort_custom(func(a,b): return a.id < b.id)
	edit(m, "dependencies", list)
	return {"ok":true}


# Preview only what is known from selected files. The game owns the library
# and checks the complete installed composition through Kit.resolve.
func _review_slots(pins: Array) -> Dictionary:
	var own: String = "city" if project.manifest.type == "city" else project.declaration.role
	var taken := {own: true}
	var ids := {}
	var queue := pins.duplicate()
	var unknown := false
	while queue:
		var p: Dictionary = queue.pop_back()
		if p.id == project.manifest.id or (ids.has(p.id) and ids[p.id] != p):
			return Wire.fail("conflict", "manifest.dependencies", "Resolve conflicting versions or circular pins for " + p.id + ".")
		if ids.has(p.id):
			continue
		ids[p.id] = p
		if not _reviewed.has(p.sha256):
			unknown = true
			continue
		var known: Dictionary = _reviewed[p.sha256]
		if known.pin != p:
			return Wire.fail("pin", "manifest.dependencies", "Clear the list and select each companion file again.")
		if taken.has(known.slot):
			return Wire.fail("occupied", "manifest.dependencies", "Choose only one " + known.slot + " kit. Clear the pins to replace a companion.")
		taken[known.slot] = true
		queue.append_array(known.pins)
	return {"ok":true, "unverified":unknown}


# Ticket and project hash prevent stale results from being attributed to an edit.
func report_message(response: Dictionary, session: Dictionary) -> String:
	if response.get("project")!=session.project or not response.get("outcome") is String:
		return ""
	if response.outcome=="rejected":
		return "Rejected. "+str(response.get("reason","Check the kit and its companion versions."))
	if response.outcome not in ["started","extracted","death","abandoned","lockdown","invalid"] or not response.get("ticks") is int or not Wire.matches(response.get("recipe"),"[0-9a-f]{64}"):
		return ""
	return "%s   /   %d ticks   /   recipe %s   /   events %s" % [response.outcome.capitalize(),response.ticks,response.recipe.left(12),str(response.get("events","pending")).left(12)]


func result_for(session: Dictionary) -> String:
	var base := OS.get_user_data_dir().get_base_dir().path_join("ultimate-encounter-test")
	var path := base.path_join("studio-"+session.ticket+".json")
	var read := Wire.read_file(path,true)
	if not read.ok:
		return ""
	var description := report_message(read.data,session)
	if description and not DirAccess.open(base).is_link(path):
		DirAccess.remove_absolute(path)
	return description


func playtest(probe := false) -> Dictionary:
	var executable := OS.get_executable_path().get_base_dir().path_join("CivicPulse.exe")
	if not FileAccess.file_exists(executable):
		return Wire.fail("game", "playtest", "Keep Creator Studio beside CivicPulse.exe in the extracted game folder.")
	var ticket := Crypto.new().generate_random_bytes(16).hex_encode()
	var file := ProjectSettings.globalize_path("user://playtest-"+ticket+".usskit")
	var result := pack(file)
	if not result.ok:
		return result
	var args := PackedStringArray(["--","--sdk-test",file,"--seed",seed,"--mode",mode,"--studio-ticket",ticket])
	if probe:
		args.insert(0,"--headless")
		args.append("--probe")
	var pid := OS.create_process(executable,args)
	if pid <= 0:
		return Wire.fail("launch", "playtest", "CivicPulse.exe could not start. Check the extracted game folder.")
	return {"ok":true,"pid":pid,"file":file,"hash":FileAccess.get_sha256(file),"ticket":ticket,"project":result.sha256}
