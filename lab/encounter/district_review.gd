extends RefCounted
## A small native diagnostic window per district. Keep readback and disk IO outside timing.
const Tape := preload("res://journey.gd")
const Metrics := preload("res://review_metrics.gd")
const WARMUP := 4
const SAMPLES := 12
const MOTION := 8

func record(game,folder: String) -> bool:
	game.enlarged = false
	game.reduced = false
	game.quality = "high"
	game.contracts = true
	game.kit = 1
	game.difficulty = 0
	if not game.reset():
		return false
	var tape := Tape.new()
	var metrics := Metrics.new()
	var reports := []
	var view: Viewport = game.get_viewport()
	var extent := view.get_texture().get_size()
	while game.course.clock() < tape.last_tick():
		var before: Dictionary = game.course.state
		if not tape.advance(game.course):
			return false
		var tick: int = game.course.clock()
		game._review_feedback(before)
		var i := tape.index(tick)
		if i < 0:
			continue
		var card: Array = Tape.CARDS[i]
		var offset: int = tick-card[0]
		if game.course.state.player.surface != card[1]:
			return false
		var scene: Dictionary = game._show_state()
		await RenderingServer.frame_post_draw
		if offset == WARMUP-1:
			metrics.begin(card[2],game.quality,game.SEED,tick+1,int(extent.x),int(extent.y))
		elif offset >= WARMUP and offset < WARMUP+SAMPLES:
			metrics.sample(tick,scene.idle,scene.active_jobs)
			if offset == WARMUP+SAMPLES-1:
				var report := metrics.end()
				if report.is_empty() or report.frames.size()!=SAMPLES:
					return false
				report.recipe = game.course.world.recipeDigest
				report.digest = game.course.kernel.digest()
				report.caption = game.info.caption
				report.card = 1600+i
				reports.append(report)
				print("DISTRICT ",1600+i," ",card[2]," ",report.wall_us," ",report.frames.back())
				if view.get_texture().get_image().save_png(folder.path_join("stop-%04d.png" % (1600+i))) != OK:
					return false
		elif offset >= WARMUP+SAMPLES:
			var filename := "district-%d-%02d.jpg" % [i,offset-WARMUP-SAMPLES]
			if view.get_texture().get_image().save_jpg(folder.path_join(filename),0.92)!=OK:
				return false
	var out := FileAccess.open(folder.path_join("districts.json"),FileAccess.WRITE)
	if not out or reports.size()!=Tape.CARDS.size():
		return false
	out.store_string(JSON.stringify(reports,"  ")+"\n")
	out.flush()
	if out.get_error()!=OK:
		return false
	return await _westbound(game,folder)

func _westbound(game,folder: String) -> bool:
	if not game.reset():
		return false
	var tape := Tape.new()
	while game.course.clock()<1710:
		var before: Dictionary = game.course.state
		if game.course.clock()<1199 or before.build.pending:
			if not tape.advance(game.course):
				return false
		elif not game.course.move({"moveX":-127,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}):
			return false
		game._review_feedback(before)
		var tick: int = game.course.clock()
		if tick>=1610 and tick%5==0:
			if game.course.state.player.surface!="22":
				return false
			game._show_state()
			await RenderingServer.frame_post_draw
			var frame: Image = game.get_viewport().get_texture().get_image()
			if frame.save_jpg(folder.path_join("tram-%04d.jpg"%tick),0.92)!=OK:
				return false
			if tick in [1640,1680] and frame.save_png(folder.path_join("stop-%04d.png"%tick))!=OK:
				return false
	return true
