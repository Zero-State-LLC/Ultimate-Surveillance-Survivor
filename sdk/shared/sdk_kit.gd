extends RefCounted
## Shared by Studio, the CLI, the title manager, playtest and replay.
const Wire := preload("res://sdk_wire.gd")
const City := preload("res://sdk_city.gd")
const Actor := preload("res://sdk_actor.gd")
const SLOTS := ["city","player","enemy","boss"]
const NAMES := {"harbor":"Rain Harbor","standard":"Slate Junction","compact":"East Basin",
	"player":"Breakwater Courier","enemy":"Tide Vendor","boss":"Harbor Magistrate"}

static func template(kind: String) -> Dictionary:
	if not NAMES.has(kind):
		return {}
	var city := kind in ["harbor","standard","compact"]
	return {"manifest":{"schema":"uss-kit-001","id":"local.harbor."+kind,"version":"1.0.0",
		"type":"city" if city else "character","name":NAMES[kind],"author":"Harbor Workshop",
		"license":"original","source":"Creator Studio "+kind+" recipe 001","scope":"private",
		"sdk":"0.1","rules":"uss-rules-001","dependencies":[]},
		"declaration":City.template(kind) if city else Actor.template(kind)}

static func sha(obj: Variant) -> String:
	return JSON.stringify(obj).sha256_text()

static func pin(project: Dictionary) -> Dictionary:
	return {"id":project.manifest.id,"version":project.manifest.version,"sha256":sha(project)}

static func diagnostic(result: Dictionary) -> String:
	if result.get("ok",false):
		return "Ready"
	var e: Dictionary = result.get("error",{})
	return "%s  ·  %s  ·  %s" % [e.get("code","invalid"),e.get("path","kit"),e.get("message","Check the highlighted field.")]

static func check(project: Dictionary) -> Dictionary:
	if not Wire.fields(project,["manifest","declaration"]) or not project.get("declaration") is Dictionary:
		return Wire.fail("structure","project","Open a complete city or character project.")
	var status := Wire.manifest(project.manifest)
	if not status.ok:
		return status
	var d: Dictionary = project.declaration
	var city: bool = project.manifest.type == "city"
	status = City.check(d) if city else Actor.check(d)
	if not status.ok:
		var e: Dictionary = status.error
		return Wire.fail(e.code,e.path,e.get("message","Review the highlighted field."))
	if not city and d.parts and project.manifest.source.begins_with("Creator Studio "):
		return Wire.fail("provenance","manifest.source","Credit the original GLB or its licensed source.")
	var hash := sha(project)
	if JSON.stringify({"project":project,"sha256":hash}).to_utf8_buffer().size()>Wire.LIMIT:
		return Wire.fail("size","project","Reduce the cooked project to 256 KiB.")
	return {"ok":true,"slot":"city" if city else d.role,"sha256":hash}

static func load_project(path: String) -> Dictionary:
	var r := Wire.read_file(path,false)
	if not r.ok:
		return r
	# Editable out-of-grid work may be reopened. Do not build UI from arbitrary shapes.
	var project: Dictionary = r.data
	if not Wire.fields(project,["manifest","declaration"]) or not project.manifest is Dictionary or not project.declaration is Dictionary:
		return Wire.fail("structure","project","Choose a Creator Studio project.")
	if not Wire.fields(project.manifest,Wire.FIELDS) or project.manifest.get("type") not in ["city","character"]:
		return Wire.fail("manifest","project","Choose a complete saved project.")
	for k in Wire.FIELDS:
		if k=="dependencies":
			if not project.manifest[k] is Array or not project.manifest[k].all(Wire.pin):
				return Wire.fail("structure","dependencies","Fix the project dependency list.")
		elif not project.manifest[k] is String:
			return Wire.fail("structure",k,"Use a text field.")
	var d: Dictionary = project.declaration
	if project.manifest.type=="character":
		var result := Actor.check(d)
		if not result.ok:
			return result
	else:
		if not Wire.fields(d,["layout","theme","districts"]) or not d.layout is String or not d.theme is String or not d.districts is Array or d.districts.size()!=7:
			return Wire.fail("structure","districts","Use the seven-district template.")
		var sample: Dictionary = City.template("harbor").districts[0]
		for row in d.districts:
			if not Wire.fields(row,sample.keys()):
				return Wire.fail("fields","districts","Restore district fields.")
			for k in sample:
				if typeof(row[k]) != typeof(sample[k]) or (row[k] is int and absi(row[k])>100):
					return Wire.fail("type","districts."+k,"Restore the district field.")
	return {"ok":true,"project":project}

static func save_project(project: Dictionary, path: String) -> bool:
	return path.get_extension().to_lower()=="json" and Wire.write_file(path,project)

static func read(path: String) -> Dictionary:
	if path.get_extension().to_lower()!="usskit":
		return Wire.fail("extension","file","Choose a .usskit file.")
	var r := Wire.read_file(path,true)
	if not r.ok:
		return r
	var data: Dictionary = r.data
	if not Wire.fields(data,["project","sha256"]) or not data.project is Dictionary or not data.sha256 is String or data.sha256!=sha(data.project):
		return Wire.fail("checksum","sha256","This package has changed. Export or obtain an intact copy.")
	var result := check(data.project)
	if result.ok:
		result.project = data.project
	return result

static func pack(project: Dictionary, path: String) -> Dictionary:
	var r := check(project)
	if not r.ok:
		return r
	if path.get_extension().to_lower()!="usskit":
		return Wire.fail("extension","file","Use the .usskit extension.")
	if not Wire.write_file(path,{"project":project,"sha256":r.sha256}):
		return Wire.fail("write","file","Choose a writable local folder.")
	return read(path)

static func _visit(hash: String, catalog: Dictionary, seen: Dictionary, stack: Array, slots: Dictionary) -> Dictionary:
	if hash in stack:
		return Wire.fail("cycle","dependencies","Remove the circular reference.")
	if not catalog.has(hash) or not catalog[hash] is Dictionary:
		return Wire.fail("unavailable","dependencies","Install the exact kit with digest "+hash.left(12)+".")
	var p: Dictionary = catalog[hash]
	var result := check(p)
	if not result.ok:
		return result
	if hash!=result.sha256:
		return Wire.fail("checksum","selection","Reinstall the exact saved version.")
	var id: String = p.manifest.id
	if seen.has(id):
		if seen[id].sha256!=hash:
			return Wire.fail("conflict",id,"Select one version of this kit.")
		return {"ok":true}
	if slots.has(result.slot):
		return Wire.fail("occupied",result.slot,"Choose one kit for this slot.")
	slots[result.slot] = p.declaration.duplicate(true)
	seen[id] = pin(p)
	stack.append(hash)
	for dep in p.manifest.dependencies:
		var r := _visit(dep.sha256,catalog,seen,stack,slots)
		if not r.ok:
			if r.error.code=="unavailable" and r.error.path=="dependencies":
				r.error.path=dep.id+" "+dep.version
			return r
		if seen.get(dep.id)!=dep:
			return Wire.fail("pin",dep.id,"Check the dependency ID, version and digest.")
	stack.pop_back()
	return {"ok":true}

static func resolve(catalog: Dictionary, selected: Array) -> Dictionary:
	if selected.size()>4:
		return Wire.fail("count","selection","Choose up to four kits.")
	var sorted := selected.duplicate()
	for hash in sorted:
		if not Wire.matches(hash,"[0-9a-f]{64}") or sorted.count(hash)!=1:
			return Wire.fail("selection","selection","Select each kit once by its exact digest.")
	sorted.sort()
	var seen := {}
	var slots := {}
	for hash in sorted:
		var r := _visit(hash,catalog,seen,[],slots)
		if not r.ok:
			return r
	var ids := seen.keys()
	ids.sort()
	var pins := []
	for id in ids:
		pins.append(seen[id])
	var world: Variant = City.authority(slots.city) if slots.has("city") else "uss-civic-seam-001"
	var visuals := slots.duplicate(true)
	if visuals.has("city"):
		var c: Dictionary = visuals.city
		visuals.city = {"theme":c.theme,"districts":c.districts.map(func(d):return [d.name,d.facade])}
	var lock := {"schema":"uss-lock-001","rules":"uss-rules-001","game":"uss-content-001",
		"compiler":"uss-kit-worldgen-001" if slots.has("city") else "uss-worldgen-001",
		"packages":pins,"set":sha(pins),"authority":sha(["uss-rules-001","uss-content-001",world]),"presentation":sha(visuals)}
	return {"ok":true,"slots":slots,"lock":lock}

static func restore(catalog: Dictionary, lock: Dictionary) -> Dictionary:
	var pins: Variant = lock.get("packages")
	if not pins is Array or pins.size()>4 or not pins.all(Wire.pin):
		return Wire.fail("lock","history","The saved package list is damaged.")
	var result := resolve(catalog,pins.map(func(p):return p.sha256))
	if not result.ok:
		if result.error.code=="unavailable":
			for dep in pins:
				if not catalog.has(dep.sha256):
					result.error.path=dep.id+" "+dep.version
					result.error.message="Install the exact kit with digest "+dep.sha256.left(12)+"."
					break
		return result
	if result.lock != lock:
		return Wire.fail("incompatible","history","This recording requires another build or kit revision.")
	return result
