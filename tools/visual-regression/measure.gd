extends SceneTree
## Exposure and lighting-distribution metrics for a folder of capture PNGs.
## godot --headless --script <absolute measure.gd> -- <absolute capture folder> [<absolute output json>]
## Engine-only so the numbers need no Python imaging dependency. Values are display-referred
## sRGB luma (Rec. 709 weights on the encoded values) in 0..1, sampled on a 192x108 box-filtered copy.

const GRID := Vector2i(4, 3)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path():
		printerr("FAIL measure: expected an absolute capture folder")
		quit(2)
		return
	var folder: String = args[0]
	var report := {}
	var names := Array(DirAccess.get_files_at(folder))
	names.sort()
	for file in names:
		if file.get_extension().to_lower() != "png":
			continue
		var image := Image.load_from_file(folder.path_join(file))
		if image == null or image.is_empty():
			printerr("FAIL measure: unreadable ", file)
			quit(2)
			return
		report[file.get_basename()] = measure(image)
	if report.is_empty():
		printerr("FAIL measure: no PNG files")
		quit(2)
		return
	var text := JSON.stringify(report, "  ", true)
	var target: String = args[1] if args.size() > 1 else folder.path_join("metrics.json")
	var out := FileAccess.open(target, FileAccess.WRITE)
	if out == null:
		printerr("FAIL measure: cannot write ", target)
		quit(2)
		return
	out.store_line(text)
	out.close()
	print("PASS measure ", report.size(), " images -> ", target)
	quit(0)

static func measure(source: Image) -> Dictionary:
	var image: Image = source.duplicate()
	image.convert(Image.FORMAT_RGB8)
	image.resize(192, 108, Image.INTERPOLATE_BILINEAR)
	var data := image.get_data()
	var count := 192 * 108
	var lumas := PackedFloat32Array()
	lumas.resize(count)
	var sum := 0.0
	var saturation := 0.0
	var dark := 0
	var black := 0
	var bright := 0
	var cells := PackedFloat32Array()
	cells.resize(GRID.x * GRID.y)
	for i in count:
		var r := data[i*3] / 255.0
		var g := data[i*3+1] / 255.0
		var b := data[i*3+2] / 255.0
		var y := 0.2126*r + 0.7152*g + 0.0722*b
		lumas[i] = y
		sum += y
		var high := maxf(r, maxf(g, b))
		saturation += (high - minf(r, minf(g, b))) / high if high > 0.0 else 0.0
		black += int(y < 0.02)
		dark += int(y < 0.10)
		bright += int(y > 0.80)
		@warning_ignore("integer_division")
		var cell := mini(GRID.y-1, (i / 192) * GRID.y / 108) * GRID.x + mini(GRID.x-1, (i % 192) * GRID.x / 192)
		cells[cell] += y
	lumas.sort()
	var per_cell := float(count) / (GRID.x * GRID.y)
	var grid := []
	for value in cells:
		grid.append(snappedf(value / per_cell, 0.001))
	return {
		"mean": snappedf(sum / count, 0.001),
		"median": snappedf(lumas[count >> 1], 0.001),
		"p05": snappedf(lumas[int(count * 0.05)], 0.001),
		"p95": snappedf(lumas[int(count * 0.95)], 0.001),
		"black_fraction": snappedf(float(black) / count, 0.001),
		"dark_fraction": snappedf(float(dark) / count, 0.001),
		"bright_fraction": snappedf(float(bright) / count, 0.001),
		"saturation": snappedf(saturation / count, 0.001),
		"grid": grid,
	}
