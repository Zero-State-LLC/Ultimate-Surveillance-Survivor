extends SceneTree
## #27 A11. Run only in the disposable profile supplied by recovery.py.
const Archive := preload("res://archive.gd")

func _initialize():
	var step := OS.get_cmdline_user_args()[-1]
	var requested := OS.get_environment("USS_RECORD_FIXTURE")
	if not requested or ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/") != requested.simplify_path().trim_suffix("/"):
		print("FAIL use recovery.py with a fresh profile")
		quit(1)
		return
	var store := Archive.new()
	var data := store.load()
	var ok := false
	match step:
		"legacy", "civic":
			if store.status == "fresh" and data and not store.list_backups():
				data.preferences["tag"] = step
				ok = store.commit(data) and store.export_backup(data).ok
		"legacy-read", "civic-read", "civic-recover":
			var backups := store.list_backups()
			var status := "recovered" if step == "civic-recover" else "loaded"
			ok = store.status == status and data.get("preferences") == {"tag":step.get_slice("-",0)} \
				and backups.size() == 1 and store.read_backup(backups.front()) == data
			if ok and step == "civic-recover":
				ok = store.commit(data)
		"civic-interrupt":
			if data.get("preferences") == {"tag":"civic"}:
				data.preferences["tag"] = "new generation"
				ok = store.commit(data)
		"civic-invalid":
			ok = not data and store.status == "invalid" and not store.current()
	print(("PASS " if ok else "FAIL ") + step + " (" + store.status + ")")
	quit(0 if ok else 1)
