extends SceneTree
## Todo 13. Verify native canvas_items scaling preserves exact 1920x1080 design-space HUD & 3D projection.

var failed := false

func check(ok: bool, reason: String) -> void:
	if not ok:
		print("FAIL ", reason)
		failed = true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var mode: String = ProjectSettings.get_setting("display/window/stretch/mode", "")
	var aspect: String = ProjectSettings.get_setting("display/window/stretch/aspect", "")
	check(mode == "canvas_items", "expected stretch mode canvas_items, got " + mode)
	check(aspect == "keep", "expected stretch aspect keep, got " + aspect)

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 43
	cam.position = Vector3(7, 25, 14)
	cam.look_at(Vector3.ZERO)

	var overlay = load("res://overlay.gd").new()
	var signals = load("res://signals.gd").new()
	overlay.visible = false
	signals.visible = false
	root.add_child(overlay)
	root.add_child(signals)

	var field := {"x0": -256, "x1": 512, "z0": -512, "z1": 256}
	var forecast := {"x": 256, "y": 128, "z": 0, "radius": 512}
	var node := {"id": "72", "kind": "camera", "status": "active", "surface": "street",
		"x": 256, "y": 0, "z": -256, "integrity": 3, "maxIntegrity": 3}
	var frame := {
		"tick": 12,
		"player": {"id": "1", "x": 0, "y": 0, "z": 0, "surface": "street"},
		"nodes": {"nodes": [node], "targetId": ""},
		"pulse": {"enemies": [{"id": "9", "kind": "victorianVendor", "x": 512, "y": 0, "z": 256, "hp": 20}], "forecasts": []},
	}
	signals.state = frame

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(1920, 1080)

	var baseline_field := PackedVector2Array()
	var baseline_ring := PackedVector2Array()
	var baseline_tag := Rect2()
	var baseline_anchor := Vector2.ZERO

	for sz in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		root.size = sz
		await process_frame
		var vr := root.get_visible_rect().size
		check(vr.is_equal_approx(Vector2(1920, 1080)), "visible rect drifted at " + str(sz) + ": " + str(vr))
		var fp: PackedVector2Array = overlay.field_polygon(cam, field, 0)
		var rp: PackedVector2Array = overlay.forecast_polygon(cam, forecast)
		var tags: Dictionary = overlay.standard_tags(cam, frame)
		var mk: Dictionary = signals.marker(cam, node)
		check(tags.has("9"), "missing Vendor tag at " + str(sz))
		if baseline_field.is_empty():
			baseline_field = fp
			baseline_ring = rp
			baseline_tag = tags["9"]
			baseline_anchor = mk.anchor
		else:
			for i in fp.size():
				check(fp[i].is_equal_approx(baseline_field[i]), "field_polygon drifted at " + str(sz))
			for i in rp.size():
				check(rp[i].is_equal_approx(baseline_ring[i]), "forecast_polygon drifted at " + str(sz))
			check(tags["9"].position.is_equal_approx(baseline_tag.position) and tags["9"].size.is_equal_approx(baseline_tag.size),
				"standard_tags drifted at " + str(sz))
			check(mk.anchor.is_equal_approx(baseline_anchor), "signals marker drifted at " + str(sz))

	overlay.free()
	signals.free()
	cam.free()
	if not failed:
		print("PASS projection scale 1080p 1440p 720p")
	quit(int(failed))
