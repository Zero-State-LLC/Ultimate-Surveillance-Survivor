extends Node

const COUNTS := [256, 2713, 100000]
const SEED := 20261212


# Disposable fixture. This is neither a WorldRecipe schema nor a native ABI.
@warning_ignore_start("integer_division")
func cook(count: int) -> PackedInt32Array:
	var records := PackedInt32Array()
	records.resize(8 * count)
	var state := SEED
	for index in count:
		state = state * 48271 % 2147483647
		var chunk := index >> 8
		var x := (chunk & 7) * 128000 + (index & 15) * 8000
		var z := (chunk >> 3) * 128000 + ((index >> 4) & 15) * 8000
		var pos := index * 8
		records[pos] = index + 1
		records[pos + 1] = chunk
		records[pos + 2] = x
		records[pos + 3] = z
		records[pos + 4] = x + (8 - state % 5) * 1000
		records[pos + 5] = z + (8 - (state / 5) % 5) * 1000
		records[pos + 6] = (1 + (state / 25) % 10) * 3000
		records[pos + 7] = state % 7
	return records
@warning_ignore_restore("integer_division")


func read_batch(count: int) -> PackedInt32Array:
	var bytes := FileAccess.get_file_as_bytes("res://%d.bin" % count)
	if bytes.size() != count * 32:
		return PackedInt32Array()
	return bytes.to_int32_array()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4:
		get_tree().quit(2)
		return
	var rows := []
	for case_index in COUNTS.size():
		var count: int = COUNTS[case_index]
		for i in range(-3, 24):
			var order := ["load", "build"] if i % 2 != 0 else ["build", "load"]
			for kind in order:
				var before := Time.get_ticks_usec()
				var batch := cook(count) if kind == "build" else read_batch(count)
				var sha := HashingContext.new()
				sha.start(HashingContext.HASH_SHA256)
				sha.update(batch.to_byte_array())
				var digest := sha.finish().hex_encode()
				var us := Time.get_ticks_usec() - before
				if batch.size() != 8 * count or digest != args[case_index + 1]:
					print("REJECT_DIGEST ", kind, " ", count)
					get_tree().quit(9)
					return
				rows.append([count, i, kind, us, digest])
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"source": OS.has_feature("editor"), "revision": Engine.get_version_info().hash,
		"display": DisplayServer.get_name(), "seed": SEED, "rows": rows,
		"cpu": OS.get_processor_name().strip_edges(), "ram_bytes": OS.get_memory_info().physical,
	}))
	file.close()
	get_tree().quit()
