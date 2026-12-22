extends "res://archive.gd"
## Reuse checked atomic generations with a separate header, data shape and root.
const Kit := preload("res://sdk_kit.gd")
const Wire := preload("res://sdk_wire.gd")
const MAX_KITS := 32
const HISTORY_LIMIT := 50
var data := {}
var in_use := false

func _root_path() -> String:
	return ProjectSettings.globalize_path("user://uss-custom-v1")

func _format_version() -> String:
	return "uss-library-001"

func fresh() -> Dictionary:
	return {"catalog":{},"selected":[],"history":[]}

func refresh() -> bool:
	if in_use:
		return false
	var saved: Dictionary = super.load()
	data = fresh() if status=="fresh" else saved
	return not data.is_empty()

func verify(d: Dictionary) -> bool:
	if not Wire.fields(d,["catalog","selected","history"]) or not d.catalog is Dictionary or d.catalog.size()>MAX_KITS:
		return false
	if not d.selected is Array or not d.history is Array or d.history.size()>HISTORY_LIMIT:
		return false
	if not _bounded(d,0,[BODY_LIMIT,500000]):
		return false
	var revisions := {}
	for key in d.catalog:
		var p: Variant = d.catalog[key]
		if not p is Dictionary or not Kit.check(p).ok or key!=Kit.sha(p):
			return false
		var tag: String = p.manifest.id+"@"+p.manifest.version
		if revisions.has(tag):
			return false
		revisions[tag] = true
	if not Kit.resolve(d.catalog,d.selected).ok:
		return false
	for entry in d.history:
		if not Wire.fields(entry,["schema","lock","receipt","tape"]) or entry.schema!="uss-custom-run-001":
			return false
		if not entry.lock is Dictionary or not entry.lock.get("packages") is Array or entry.lock.packages.size()>4 or not entry.lock.packages.all(Wire.pin):
			return false
		if not entry.tape is String or entry.tape.length()>preload("res://tape.gd").MAX_BYTES:
			return false
		var r: Variant = entry.receipt
		if not r is Dictionary or not r.get("durationTicks") is int or not r.get("identity") is Dictionary:
			return false
		if r.get("outcome") not in ["death","extracted","abandoned","invalid","lockdown"] or not r.get("date") is String:
			return false
		if r.identity.get("mode") not in ["quick","standard"] or not r.identity.get("seed") is String:
			return false
	return JSON.stringify(d).to_utf8_buffer().size()<=BODY_LIMIT

func _change(d: Dictionary, record := false) -> Dictionary:
	if in_use and not record:
		return Wire.fail("busy","session","End the run before changing kits.")
	if not commit(d):
		return Wire.fail(status,"library","Reopen Content and check free disk space. Your last verified save is retained.")
	data = d
	return {"ok":true}

func selection() -> Dictionary:
	if not data:
		return Wire.fail("library","save","The Custom library is unavailable. Return to the title.")
	return Kit.resolve(data.catalog,data.selected)

func preflight(p: Dictionary) -> Dictionary:
	var checked := Kit.check(p)
	if not checked.ok:
		return checked
	if not data:
		return selection()
	if data.catalog.has(checked.sha256):
		return checked
	for existing in data.catalog.values():
		if existing.manifest.id==p.manifest.id and existing.manifest.version==p.manifest.version:
			return Wire.fail("revision",p.manifest.id,"Different content already uses that version. Increase the version in Studio.")
	if data.catalog.size()>=MAX_KITS:
		return Wire.fail("full","library","Remove an unused kit before installing another.")
	return checked

func install(p: Dictionary) -> Dictionary:
	var checked := preflight(p)
	if not checked.ok or data.catalog.has(checked.sha256):
		return checked
	var next := data.duplicate(true)
	next.catalog[checked.sha256] = p.duplicate(true)
	var result := _change(next)
	return checked if result.ok else result

func preview(hash: String, incoming := {}) -> Dictionary:
	if not data:
		return Wire.fail("missing","library","Refresh installed kits.")
	var catalog: Dictionary = data.catalog
	if incoming:
		var checked := preflight(incoming)
		if not checked.ok:
			return checked
		if checked.sha256 != hash:
			return Wire.fail("checksum","selection","Inspect this version again.")
		catalog = catalog.duplicate()
		catalog[hash] = incoming
	elif not catalog.has(hash):
		return Wire.fail("missing","library","Refresh installed kits.")
	var slot: String = Kit.check(catalog[hash]).slot
	var picks: Array = data.selected.filter(func(h): return Kit.check(data.catalog[h]).slot!=slot)
	picks.append(hash)
	var r := Kit.resolve(catalog,picks)
	if r.ok:
		r.selected = picks
	return r

func enable(hash: String) -> Dictionary:
	var result := preview(hash)
	if not result.ok:
		return result
	var next := data.duplicate(true)
	next.selected = result.selected
	return _change(next)

func affected(hash: String) -> int:
	var count := 0
	for record in data.history:
		if record.lock.packages.any(func(p):return p.sha256==hash):
			count += 1
	return count

func references(hash: String) -> Array:
	# Include disabled kits and indirect pins, even when another dependency is missing.
	var needed := [hash]
	var index := 0
	while index<needed.size():
		var h: String = needed[index]
		index+=1
		for key in data.catalog:
			if key not in needed and data.catalog[key].manifest.dependencies.any(func(d):return d.sha256==h):
				needed.append(key)
	needed.pop_front()
	return needed

func dependents(hash: String) -> Array:
	var roots := []
	for h in data.selected:
		var result := Kit.resolve(data.catalog,[h])
		if result.ok and result.lock.packages.any(func(p):return p.sha256==hash):
			roots.append(h)
	return roots

func disable(hash: String, uninstall := false) -> Dictionary:
	if not data or not data.catalog.has(hash):
		return Wire.fail("missing","library","Refresh installed kits.")
	var next := data.duplicate(true)
	for h in dependents(hash):
		next.selected.erase(h)
	if uninstall:
		next.catalog.erase(hash)
	return _change(next)

func remove(hash: String) -> Dictionary:
	return disable(hash,true)

func record(entry: Dictionary) -> bool:
	if not data:
		return false
	var next := data.duplicate(true)
	next.history.push_front(entry.duplicate(true))
	if next.history.size()>HISTORY_LIMIT:
		next.history.pop_back()
	# Retain summaries after the oldest replay budgets expire.
	var bytes := 0
	for item in next.history:
		bytes += item.tape.length()
		if bytes>6*1024*1024:
			item.tape = ""
	return _change(next,true).ok

func clear_selection() -> Dictionary:
	if not data:
		return selection()
	var next := data.duplicate(true)
	next.selected = []
	return _change(next)
