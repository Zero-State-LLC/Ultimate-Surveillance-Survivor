extends SceneTree
## #24 U-15 A03/A04/A14. Watch the same live camera path on both presets.
const DIGEST := "ad6daece450cc0f4ddf80fe8893beccb601f5f95af6445230160c6a8ff59bca2"

func _initialize():
	_check.call_deferred()

func _check():
	if not ResourceLoader.exists("res://detour.gd"):
		print("FAIL missing Residential cutaway recorder")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	var ok: bool = await _verify(game)
	ok = ok and _same_cutaway(game)
	await game.silence()
	if ok:
		print("PASS detour ",game.course.kernel.digest())
	else:
		print("FAIL detour")
	quit(0 if ok else 1)

# The encounter's cutaway (main.gd cut_sightline) must reproduce the frozen
# presenter's rule exactly when given the presenter's own 58 degree eye.
func _same_cutaway(game) -> bool:
	var city = game.city
	var state: Dictionary = game.course.state.duplicate(true)
	var cut_seen := 0
	for x in range(-12192,-11347,16):
		state.player.x = x
		var feet := Vector3(state.player.x,state.player.y,state.player.z)/256.0
		var frozen: int = city.present(state,[],game.quality).cutaways
		var heights := []
		for node in city._solids:
			heights.append(node.scale.y)
		var ours: int = game.cut_sightline(city,feet,feet+Vector3(7,25,14))
		var again := []
		for node in city._solids:
			again.append(node.scale.y)
		if ours != frozen or again != heights:
			print("FAIL encounter cutaway drifted from the presenter at x=%d (%d against %d)" % [x,ours,frozen])
			return false
		cut_seen += int(frozen > 0)
	if cut_seen == 0:
		print("FAIL cutaway comparison never met a cut solid")
		return false
	return true

func _verify(game) -> bool:
	var recorder = load("res://detour.gd").new()
	for preset in ["performance","high"]:
		game.quality = preset
		game.contracts = true
		var folder := OS.get_user_data_dir().path_join("cover-%s-%d" % [preset,Time.get_ticks_usec()])
		if DirAccess.make_dir_recursive_absolute(folder) != OK or not await recorder.record(game,folder):
			return false
		if game.quality != preset or game.course.clock() != 594 or game.course.kernel.digest() != DIGEST:
			return false
		if not game.info.is_visible_in_tree() or not game.signals.is_visible_in_tree():
			return false
		var transitions := []
		var last := -1
		for sample in recorder.frames:
			if sample.cutaways != last:
				transitions.append([sample.tick,sample.cutaways])
				last = sample.cutaways
			if sample.player_q8.y != 0 or sample.player_q8.z != -4320:
				return false
			# Encounter view v2: 45 degrees, same range, bearing and lens (main.gd VIEW).
			if sample.camera != Vector3(sample.player_q8)/256.0 + Vector3(9.328125,20.859375,18.65625):
				return false
		# The lower eye meets the east mount 7 ticks sooner (was [558,1] at 58 degrees).
		if transitions != [[550,0],[551,1],[591,0]] or recorder.frames.size()!=45:
			return false
		if recorder.frames[0].player_q8.x != -12192 or recorder.frames[24].player_q8.x != -11732 or recorder.frames.back().player_q8.x != -11348:
			return false
		var files := DirAccess.get_files_at(folder)
		if DisplayServer.get_name() == "headless":
			if not files.is_empty():
				return false
		else:
			var prefix := "cover-high" if preset == "high" else "cover"
			var first := 1710 if preset == "high" else 1700
			for i in 12:
				if "%s-%02d.jpg" % [prefix,i] not in files:
					return false
			for i in 3:
				if "stop-%04d.png" % (first+i) not in files:
					return false
	return true
