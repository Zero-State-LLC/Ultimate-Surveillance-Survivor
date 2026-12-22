extends SceneTree
## Repeated public workspace visits catch retained controls and preview nodes.
var editor: Control
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _find(key: String) -> Node:
	return editor.find_child(key, true, false)


func _press(key: String) -> void:
	var button: BaseButton = _find(key)
	if not button or not button.is_visible_in_tree() or button.disabled:
		printerr("FAIL  Missing control ", key)
		failures += 1
		return
	button.pressed.emit()


func _run() -> void:
	var scene := load("res://studio.tscn") as PackedScene
	editor = scene.instantiate()
	root.add_child(editor)
	await process_frame
	var baseline := 0
	var orphaned := 0
	for cycle in 6:
		for kind in ["Harbor", "Player", "Compact", "Enemy", "Standard", "Boss"]:
			_press("New" + kind)
			await process_frame
			if kind in ["Harbor", "Compact", "Standard"]:
				for key in ["Grid", "Detail", "Route"]:
					_press(key)
					await process_frame
				_press("Rotate")
				_press("Mirror")
				_press("Undo")
				_press("Undo")
			else:
				var motion: OptionButton = _find("Motion")
				for i in motion.item_count:
					motion.select(i)
					motion.item_selected.emit(i)
					_find("Timeline").value = 0.4
					await process_frame
				_press("Tactical")
				if kind == "Enemy":
					var distant: BaseButton = _find("Distant")
					if not distant:
						printerr("FAIL  Missing distant Vendor inspection")
						quit(1)
						return
					distant.button_pressed = true
					if "Distant" not in _find("ViewInfo").text:
						printerr("FAIL  The distant mesh must be labeled")
						failures += 1
					await process_frame
				_press("CloseView")
				_press("Turn")
				_press("PlayMotion")
			await process_frame
			_press("Templates")
			await process_frame
		for i in 3:
			await process_frame
		var live := get_node_count()
		var outside := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		print("Visit ", cycle, "  nodes ", live, "  orphans ", outside)
		if cycle == 0:
			baseline = live
			orphaned = outside
		elif live > baseline or outside > orphaned:
			printerr("FAIL  Workspace switch retained nodes")
			failures += 1
	print("SDK Studio switches failures ", failures)
	quit(int(failures != 0))
