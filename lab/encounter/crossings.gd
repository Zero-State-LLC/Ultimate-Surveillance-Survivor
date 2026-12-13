extends RefCounted
## #24 U-15. One accepted movement tick per draw. 30 simulation seconds, uncoupled from wall time.
const Metrics := preload("res://review_metrics.gd")
const Tour := preload("res://tour.gd")
const FIRST := 1200
const WARMUP := 60
const COUNT := 1800
const EAST := {"moveX":127,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
const NORTH := {"moveX":0,"moveZ":-127,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}

func record(game, folder: String) -> bool:
	if not folder.is_absolute_path() or DirAccess.make_dir_absolute(folder) != OK:
		return false
	game.enlarged = false
	game.reduced = false
	game.network = true
	game.contracts = true
	game.kit = 1
	game.difficulty = 0
	if not game.reset():
		return false
	var route = game.course
	var tour := Tour.new()
	var metrics := Metrics.new()
	var view: Viewport = game.get_viewport()
	var size := view.get_visible_rect().size
	var draw: Signal = game.get_tree().process_frame if DisplayServer.get_name() == "headless" else RenderingServer.frame_post_draw
	var start_digest: String
	var path := []
	var commands := []
	while route.clock() < FIRST-1:
		var before: Dictionary = route.state
		if not tour.advance(route):
			return false
		game._review_feedback(before)
		if route.clock() >= FIRST-WARMUP:
			game._show_state()
			if route.clock() == FIRST-1:
				start_digest = route.kernel.digest()
			await draw

	metrics.begin("Crossings",game.quality,game.SEED,FIRST,int(size.x),int(size.y))
	for tick in range(FIRST,FIRST+COUNT):
		var before: Dictionary = route.state
		var command := EAST if tick <= 2065 else NORTH
		if not route.move(command) or route.clock() != tick:
			return false
		game._review_feedback(before)
		var scene: Dictionary = game._show_state()
		await draw
		metrics.sample(tick,scene.idle,scene.active_jobs)
		var camera := view.get_camera_3d()
		if not camera or view.get_visible_rect().size != size:
			return false
		var pos := camera.global_position
		var forward := -camera.global_basis.z
		var p: Dictionary = route.state.player
		commands.append(command)
		path.append({"cell":[scene.cell.x,scene.cell.y],"district":scene.district,
			"player_chunk_resident":scene.cell in scene.chunks,
			"cutaways":scene.cutaways,"resident_chunks":scene.chunks.size(),"detail":scene.detail,
			"player_q8":[p.x,p.y,p.z],"camera":[pos.x,pos.y,pos.z,forward.x,forward.y,forward.z,camera.fov]})
	var report := metrics.end()
	if report.is_empty() or report.frames.size() != COUNT:
		return false
	report.study = route.state.study
	report.recipe = route.world.recipeDigest
	report.digest = route.kernel.digest()
	report.start_digest = start_digest
	report.tape_sha256 = JSON.stringify(commands).sha256_text()
	report.warmup_ticks = WARMUP
	report.kit = game.KITS[game.kit]
	report.difficulty = game.LEVELS[game.difficulty]
	report.crossings = []
	for i in COUNT:
		report.frames[i].merge(path[i])
		if i and path[i].cell != path[i-1].cell:
			report.crossings.append({"tick":FIRST+i,"from":path[i-1].cell,"to":path[i].cell})
	# Reject missing boundaries and bounces across a single edge.
	if report.crossings.size() != 2 or report.crossings[0].from != [-1,0] \
			or report.crossings[0].to != [0,0] or report.crossings[1].to != [0,-1]:
		return false
	var out := FileAccess.open(folder.path_join("crossings.json"),FileAccess.WRITE)
	if not out:
		return false
	out.store_string(JSON.stringify(report)+"\n")
	out.flush()
	return out.get_error() == OK
