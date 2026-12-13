extends SceneTree
## Separate fixed-tick motion record. Readbacks are never used for timing.
func _initialize() -> void:
	record.call_deferred()

func record() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[3] != "--performance" or not args[2].is_absolute_path() or DirAccess.dir_exists_absolute(args[2]):
		push_error("Require pinned oracle and tape, a fresh absolute directory and --performance")
		quit(1)
		return
	var adapter = load("res://adapter.gd").new()
	if adapter.start(args[0]) != "" or adapter.replay(args[1]) != "" or DirAccess.make_dir_recursive_absolute(args[2]) != OK:
		push_error("Missing approved inputs or cannot create destination")
		quit(1)
		return
	root.content_scale_size = Vector2i(1920,1080)
	root.msaa_3d = Viewport.MSAA_DISABLED
	var eye := Camera3D.new()
	eye.fov = 43.0
	eye.near = 0.1
	eye.far = 130.0
	root.add_child(eye)
	eye.current = true
	var street = load("res://street.gd").new()
	var cast = load("res://cast.gd").new()
	var hud = load("res://overlay.gd").new()
	for node in [street,cast,hud]:
		root.add_child(node)
	var frame_log := FileAccess.open(args[2].path_join("motion.csv"),FileAccess.WRITE)
	frame_log.store_line("index,tick,x,y,hp,exposure,state")
	# Record seconds 0 through 8 at the same 2 ticks per frame regardless of rendering speed.
	for i in 240:
		var events := []
		if i > 0:
			events.append_array(adapter.step())
			events.append_array(adapter.step())
		var s: Dictionary = adapter.snapshot()
		if s.tick != i*2 or s.pending or s.outcome != "running":
			push_error("Unexpected timeline")
			quit(1)
			return
		var focus := Vector3(clampf(s.pos.x*3/160.0,8,35),0,clampf(-s.pos.y*3/160.0,-23,-6))
		eye.position = focus + Vector3(7,25,14)
		eye.look_at(focus)
		street.present(s, eye, "running")
		cast.present(s, eye, "running")
		hud.present(s, eye, "running", events)
		if i == 0:
			for warm in 6:
				await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame.get_size() != Vector2i(1920,1080) or frame.save_png(args[2].path_join("%04d.png" % i)) != OK:
			push_error("Capture failed")
			quit(1)
			return
		frame_log.store_line("%d,%d,%.6f,%.6f,%d,%d,%s" % [i,s.tick,s.pos.x,s.pos.y,s.hp,s.exposure,adapter.digest()])
	frame_log.close()
	print("PASS 240 frames, 30 fps fixed-tick capture, no performance inference")
	quit()
