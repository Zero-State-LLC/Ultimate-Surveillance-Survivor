extends Node3D

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		get_tree().quit(2)
		return
	var folder := args[0]
	var preset := args[1]
	var window := get_window()
	if preset == "performance":
		window.content_scale_size = Vector2i(1920, 1080)
	window.msaa_3d = Viewport.MSAA_2X if preset == "high" else Viewport.MSAA_DISABLED
	var city := preload("res://street.gd").new()
	add_child(city)
	city.build(preset == "high")
	var version := Engine.get_version_info()
	var metadata := {
		"ssao": city.environment.ssao_enabled,
		"msaa": window.msaa_3d,
		"static": city.static_count,
		"proxies": city.people.instance_count,
		"version": "%d.%d.%d.%s.%s.%s" % [version.major, version.minor, version.patch,
			version.status, version.build, version.hash.left(9)],
		"hash": version.hash,
		"source": OS.has_feature("editor"),
		"preset": preset,
		"method": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"cpu": OS.get_processor_name(),
		"ram_bytes": OS.get_memory_info().physical,
		"size": [window.content_scale_size.x, window.content_scale_size.y],
		"preview": [window.size.x, window.size.y],
		"scale": window.scaling_3d_scale,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"cap": Engine.max_fps,
	}
	var rid := window.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var samples := PackedStringArray()
	var columns := "frame,drawn,us,pose_us,setup_ms,render_cpu_ms,gpu_ms,draws,primitives,video_bytes"
	var previous := Time.get_ticks_usec()
	for index in range(-360, 2160):
		var before := Time.get_ticks_usec()
		city.pose(posmod(index, 720))
		var pose_us := Time.get_ticks_usec() - before
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append("%d,%d,%d,%d,%.6f,%.6f,%.6f,%d,%d,%d" % [
			index, Engine.get_frames_drawn(), now - previous, pose_us,
			RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_cpu(rid),
			RenderingServer.viewport_get_measured_render_time_gpu(rid),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)])
		previous = now
	var warm := FileAccess.open(folder.path_join("warm.csv"), FileAccess.WRITE)
	warm.store_line(columns)
	warm.store_line("\n".join(samples.slice(0, 360)))
	warm.close()
	var frames := FileAccess.open(folder.path_join("frames.csv"), FileAccess.WRITE)
	frames.store_line(columns)
	frames.store_line("\n".join(samples.slice(360)))
	frames.close()
	city.pose(0)
	for frame in 3:
		await RenderingServer.frame_post_draw
	metadata.draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	metadata.primitives = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var image := window.get_texture().get_image()
	if image.save_png(folder.path_join("frame.png")) != OK:
		get_tree().quit(3)
		return
	if args.size() == 3 and args[2] == "motion":
		for i in 90:
			city.pose(i * 2)
			await RenderingServer.frame_post_draw
			if window.get_texture().get_image().save_png(folder.path_join("%03d.png" % i)) != OK:
				get_tree().quit(4)
				return
	var report := FileAccess.open(folder.path_join("run.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(metadata, "  "))
	report.close()
	get_tree().quit()
