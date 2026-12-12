extends SceneTree
## Inspect the v4 unsigned, unencrypted PCK produced by the pinned Godot export.
## Compare the actual files and the decoded GDScript tokens separately.

func _initialize():
	if not inspect():
		print("FAIL relay inventory")
		quit(1)
		return
	quit(0)

func inspect() -> bool:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		return false
	var f := FileAccess.open(args[0], FileAccess.READ)
	if not f or f.get_length() < 112 or f.get_buffer(4).get_string_from_ascii() != "GDPC":
		return false
	if f.get_32() != 4:
		return false
	f.seek(20)
	if f.get_32() != 2:
		return false
	var base := f.get_64()
	var start := f.get_64()
	if base != 112 or start < base or start >= f.get_length():
		return false
	f.seek(start)
	var count := f.get_32()
	if count < 1 or count > 512:
		return false
	var index := {}
	for i in count:
		var length := f.get_32()
		if length < 1 or length > 1024:
			return false
		var path := f.get_buffer(length).get_string_from_utf8()
		var offset := base+f.get_64()
		var size := f.get_64()
		f.get_buffer(16)
		if f.get_32() != 0 or offset < base or size <= 0 or size > start-offset or index.has(path):
			return false
		index[path] = [offset,size]
	if f.get_position() != f.get_length():
		return false
	var entries := {}
	for path in index:
		f.seek(index[path][0])
		var payload := f.get_buffer(index[path][1])
		var raw := sha(payload)
		if path.ends_with(".gdc"):
			if payload.size()<12 or payload.slice(0,4).get_string_from_ascii() != "GDSC":
				return false
			var expected := payload.decode_u32(8)
			if expected > 8388608:
				return false
			if expected:
				var tokens := payload.slice(12).decompress(expected, FileAccess.COMPRESSION_ZSTD)
				if tokens.size()!=expected:
					return false
				payload = payload.slice(0,8) + tokens
		entries[path] = [raw, sha(payload)]
	print("RELAY-INVENTORY ", JSON.stringify(entries))
	return entries.has("project.binary") and entries.has("movement.gdc")

func sha(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()
