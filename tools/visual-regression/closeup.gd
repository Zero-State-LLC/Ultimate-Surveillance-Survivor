extends SceneTree
## Animation review. Replays the pinned tape through the real presenters with a near camera, one
## image per simulation tick, so foot contact, turning and opponent motion can be judged frame by
## frame. Presentation only: the kernel is stepped exactly as in tests/corridor/motion.gd.
## godot --path lab/corridor --audio-driver Dummy --script <abs closeup.gd> --
##   <abs oracle.pck> <abs tape.json> <fresh abs dir> <first tick> <ticks> [subject] [scale]
## subject is "courier" (default) or an opponent kind such as "witch"; scale is the camera distance
## as a fraction of the gameplay camera (default 0.3).
func _initialize() -> void:
	record.call_deferred()

func record() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5 or not args[2].is_absolute_path() or DirAccess.dir_exists_absolute(args[2]):
		push_error("Require oracle, tape, a fresh absolute directory, first tick and tick count")
		quit(1)
		return
	var first := int(args[3])
	var count := int(args[4])
	var subject: String = args[5] if args.size() > 5 else "courier"
	var scale: float = float(args[6]) if args.size() > 6 else 0.3
	var adapter = load("res://adapter.gd").new()
	if adapter.start(args[0]) != "" or adapter.replay(args[1]) != "" or DirAccess.make_dir_recursive_absolute(args[2]) != OK:
		push_error("Missing approved inputs or cannot create destination")
		quit(1)
		return
	root.content_scale_size = Vector2i(1280, 720)
	var eye := Camera3D.new()
	eye.fov = 43.0
	eye.near = 0.1
	eye.far = 130.0
	root.add_child(eye)
	eye.current = true
	var street = load("res://street.gd").new()
	var cast = load("res://cast.gd").new()
	root.add_child(street)
	root.add_child(cast)
	var log := FileAccess.open(args[2].path_join("closeup.csv"), FileAccess.WRITE)
	log.store_line("index,tick,x,y,subject_x,subject_y,state")
	var focus := Vector3.ZERO
	var held := -1
	var saved := 0
	while saved < count:
		var s: Dictionary = adapter.snapshot()
		if s.outcome != "running" and s.tick < first:
			push_error("Run ended before the requested tick")
			quit(1)
			return
		var at: Vector2 = s.pos
		var state := "courier"
		if subject != "courier":
			var chosen = null
			for e in s.enemies:
				if e.kind == subject and (held == -1 or e.id == held):
					chosen = e
					break
			if chosen == null and s.tick >= first:
				held = -1
				for e in s.enemies:
					if e.kind == subject:
						chosen = e
						break
			if chosen != null:
				held = chosen.id
				at = chosen.pos
				state = str(chosen.state)
		var target := Vector3(at.x * 3 / 160.0, 0.8, -at.y * 3 / 160.0)
		focus = target if s.tick <= first else focus.lerp(target, 0.25)
		eye.position = focus + Vector3(7, 25, 14) * scale
		eye.look_at(focus)
		street.present(s, eye, "running")
		cast.present(s, eye, "running")
		if s.tick >= first:
			if saved == 0:
				for warm in 6:
					await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if frame.save_png(args[2].path_join("%04d.png" % saved)) != OK:
				push_error("Capture failed")
				quit(1)
				return
			log.store_line("%d,%d,%.4f,%.4f,%.4f,%.4f,%s" % [saved, s.tick, s.pos.x, s.pos.y, at.x, at.y, state])
			saved += 1
		adapter.step()
	log.close()
	print("PASS closeup %d frames of %s from tick %d" % [saved, subject, first])
	quit()
