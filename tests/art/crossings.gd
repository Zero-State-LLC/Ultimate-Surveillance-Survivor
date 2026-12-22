extends SceneTree
## #24 U-15 A04/A14/A15. Exercise the exported recorder. Headless intervals test continuity only.

func _initialize():
	_check.call_deferred()

func _check():
	if not ResourceLoader.exists("res://crossings.gd"):
		print("FAIL missing crossing recorder")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	var ok := await _verify(game)
	await game.silence()
	if not ok:
		print("FAIL crossings")
	quit(0 if ok else 1)

func _verify(game) -> bool:
	var recorder = load("res://crossings.gd").new()
	var baseline := {}
	for preset in ["performance","high"]:
		game.quality = preset
		var folder := OS.get_user_data_dir().path_join("crossings-%s-%d" % [preset,Time.get_ticks_usec()])
		if not await recorder.record(game,folder):
			return false
		var file := folder.path_join("crossings.json")
		var report = JSON.parse_string(FileAccess.get_file_as_string(file))
		if not report is Dictionary or not _valid(report,preset):
			print("FAIL report ",preset)
			return false
		if report.digest != game.course.kernel.digest() or game.course.clock() != 2999:
			return false
		if await recorder.record(game,folder):
			print("FAIL reused folder")
			return false
		if baseline.is_empty():
			baseline = report
			continue
		for key in ["digest","recipe","seed","tape_sha256","start_digest","crossings"]:
			if baseline[key] != report[key]:
				print("FAIL unmatched ",key)
				return false
		for i in 1800:
			for key in ["player_q8","camera","district","cell","cutaways"]:
				if baseline.frames[i][key] != report.frames[i][key]:
					print("FAIL divergent ",key," at ",i+1200)
					return false
	print("PASS crossings ",baseline.tape_sha256," ",baseline.digest)
	return true

func _valid(report: Dictionary,preset: String) -> bool:
	if not report.has_all(["digest","recipe","seed","tape_sha256","start_digest","crossings","wall_us","study"]):
		return false
	if report.frames.size() != 1800 or report.first_tick != 1200 or report.seed != "20261212" or report.preset != preset:
		return false
	if report.study != "civic-extraction-001" or report.kit != "chorus" or report.difficulty != "assist":
		return false
	if report.tape_sha256 != "f06450f2ad8639c22f26dfd4aa578a3a3763cd453b5f08481f9bd7dfd788c997":
		return false
	if report.crossings.size() != 2 or report.crossings[0].tick != 2053 or report.crossings[1].tick != 2919:
		return false
	var transitions := []
	var cell := [-1.0,0.0]
	var districts := []
	for i in 1800:
		var frame: Dictionary = report.frames[i]
		if frame.tick != 1200+i or frame.delta_us <= 0 or frame.frame != report.frames[0].frame+i:
			return false
		if not frame.has_all(["camera","player_q8","cutaways","active_jobs","stream_idle","rss_bytes","draw_calls","video_bytes","detail","resident_chunks","player_chunk_resident"]):
			return false
		if frame.active_jobs < 0 or frame.cutaways < 0 or frame.resident_chunks < 1:
			return false
		if not frame.player_chunk_resident:
			return false
		var p: Array = frame.player_q8
		var c: Array = frame.camera
		# Encounter view v2: 45 degrees, same range, bearing and lens (main.gd VIEW).
		if Vector3(c[0],c[1],c[2]) != Vector3(p[0],p[1],p[2])/256.0 + Vector3(9.328125,20.859375,18.65625) or c[6] != 43:
			return false
		if frame.cell != cell:
			cell = frame.cell
			transitions.append([frame.tick,cell])
		if frame.district not in districts:
			districts.append(frame.district)
	if report.frames[0].resident_chunks >= report.frames.back().resident_chunks:
		return false
	return transitions == [[2053.0,[0.0,0.0]],[2919.0,[0.0,-1.0]]] and districts == ["Transit Cut","Service Seam","Civic Plaza"]
