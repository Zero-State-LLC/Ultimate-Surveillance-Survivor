extends RefCounted
## A single JSON value. Never interpret filenames, scripts or resource identifiers from data.
const LIMIT := 262144
const FIELDS := ["schema","id","version","type","name","author","license","source","scope","sdk","rules","dependencies"]
const PINS := ["id","version","sha256"]

static func fail(code: String, path: String, message: String) -> Dictionary:
	return {"ok":false,"error":{"code":code,"severity":"error","path":path,"message":message}}

static func fields(d: Variant, keys: Array) -> bool:
	if not d is Dictionary or d.size() != keys.size():
		return false
	for k in keys:
		if not d.has(k):
			return false
	return true

static func matches(s: Variant, pattern: String) -> bool:
	return s is String and s.length() <= 96 and RegEx.create_from_string("\\A(?:"+pattern+")\\z").search(s) != null

static func label(s: Variant, limit: int = 40) -> bool:
	if not s is String or s.is_empty() or s.length() > limit or s.strip_edges() != s:
		return false
	for i in s.length():
		var ch: int = s.unicode_at(i)
		if ch < 32 or (ch >= 127 and ch <= 159) or ch in [8232,8233,65279] or (ch >= 8234 and ch <= 8238) or (ch >= 8294 and ch <= 8297):
			return false
	return true

static func valid_id(s: Variant) -> bool:
	return matches(s,"[a-z][a-z0-9-]{0,19}(?:\\.[a-z][a-z0-9-]{0,19}){1,3}") and s.get_slice(".",0) not in ["uss","official","builtin"]

static func version(s: Variant) -> bool:
	return matches(s,"(?:0|[1-9][0-9]{0,3})(?:\\.(?:0|[1-9][0-9]{0,3})){2}")

static func pin(p: Variant) -> bool:
	return fields(p,PINS) and valid_id(p.id) and version(p.version) and matches(p.sha256,"[0-9a-f]{64}")

static func manifest(m: Variant) -> Dictionary:
	if not m is Dictionary:
		return fail("manifest","manifest","Choose a Creator SDK project.")
	for k in FIELDS:
		if not m.has(k):
			return fail("missing","manifest."+k,"Restore the required field.")
	if not fields(m,FIELDS):
		return fail("unknown","manifest","Remove unsupported fields.")
	if not valid_id(m.id):
		return fail("id","manifest.id","Use a lowercase ID like studio.harbor.")
	if not version(m.version):
		return fail("version","manifest.version","Use three numbers, for example 1.2.0.")
	for k in ["name","author","source"]:
		if not label(m[k],96 if k=="source" else 40):
			return fail("text","manifest."+k,"Enter a short name or source without control characters or outer spaces.")
	for k in ["schema","type","sdk","rules","license","scope"]:
		var allowed: Dictionary = {"schema":["uss-kit-001"],"type":["city","character"],"sdk":["0.1"],
			"rules":["uss-rules-001"],"license":["original","licensed"],"scope":["private"]}
		if not m[k] is String or m[k] not in allowed[k]:
			return fail(k,"manifest."+k,"Expected "+", ".join(allowed[k])+".")
	if not m.dependencies is Array or m.dependencies.size()>3:
		return fail("dependencies","manifest.dependencies","Pin up to three companion kits.")
	var prior := ""
	for dep in m.dependencies:
		if not pin(dep) or dep.id <= prior or dep.id == m.id:
			return fail("dependency","manifest.dependencies","Use unique, sorted IDs and exact versions and digests. Exclude this kit.")
		prior = dep.id
	return {"ok":true}

# Bound nesting before the engine's JSON parser. Canonical re-encoding also rejects
# duplicates, alternate number spellings, trailing commas and ignored characters.
static func _bounded(s: String) -> bool:
	var quoted := false
	var escape := false
	var depth := 0
	var count := 0
	for c in s:
		if escape:
			escape = false
		elif c == "\\" and quoted:
			escape = true
		elif c == '"':
			quoted = not quoted
		elif not quoted:
			if c == "{" or c == "[":
				depth += 1
				if depth > 12:
					return false
			elif c == "}" or c == "]":
				depth -= 1
				if depth < 0:
					return false
			elif c == ",":
				count += 1
				if count > 8192:
					return false
	return not quoted and depth == 0

static func _numbers(d: Variant) -> bool:
	if d.size()>2048:
		return false
	for k in (d.keys() if d is Dictionary else range(d.size())):
		var v: Variant = d[k]
		if v is float:
			if not is_finite(v) or v != floor(v) or absf(v)>2147483647:
				return false
			d[k] = int(v)
		elif v is Dictionary or v is Array:
			if not _numbers(v):
				return false
		elif not v is String or v.length()>1024:
			return false
	return true

static func decode(s: String, strict: bool) -> Dictionary:
	if s.length()>LIMIT or s.to_utf8_buffer().size()>LIMIT or not _bounded(s):
		return fail("limit","file","Use one project under 256 KiB with bounded arrays and depth.")
	var parser := JSON.new()
	if parser.parse(s) != OK or not parser.data is Dictionary or not _numbers(parser.data):
		return fail("format","file","Open a JSON object with text and integer fields.")
	if strict and JSON.stringify(parser.data) != s:
		return fail("canonical","file","Export the file again from Creator Studio.")
	return {"ok":true,"data":parser.data}

static func read_file(path: String, strict: bool) -> Dictionary:
	if not FileAccess.file_exists(path):
		return fail("missing","file","Locate the original local file.")
	var f := FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<=0 or f.get_length()>LIMIT:
		return fail("size","file","Choose a readable file between 1 byte and 256 KiB.")
	var size := f.get_length()
	var buffer := f.get_buffer(size)
	f.close()
	var s := buffer.get_string_from_utf8()
	if buffer.size()!=size or s.to_utf8_buffer()!=buffer:
		return fail("encoding","file","Save UTF-8 without a byte order mark.")
	return decode(s,strict)

static func write_file(path: String, data: Dictionary) -> bool:
	var s := JSON.stringify(data)
	if not decode(s,true).ok or path.begins_with("res://"):
		return false
	var target := ProjectSettings.globalize_path(path)
	var dir := DirAccess.open(target.get_base_dir())
	if not dir or dir.is_link(target):
		return false
	var stage := target+".pending-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if FileAccess.file_exists(stage) or dir.is_link(stage):
		return false
	var f := FileAccess.open(stage, FileAccess.WRITE)
	if not f:
		return false
	var wrote := f.store_string(s)
	f.flush()
	var error := f.get_error()
	f.close()
	if wrote and error==OK and FileAccess.get_sha256(stage)==s.sha256_text() and DirAccess.rename_absolute(stage,target)==OK:
		return true
	DirAccess.remove_absolute(stage)
	return false
