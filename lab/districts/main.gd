extends Node3D

const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const City := preload("res://city.gd")
const POSES := [[-9,-13],[10,-14],[-9,-11],[10,-12],[-11,-11],[9,-13],[10,-14]]
const SEED := "20261212"
var city := City.new()

func _ready():
	study.call_deferred()

func stop(reason: String):
	push_error(reason)
	get_tree().quit(1)

func study():
	var args := OS.get_cmdline_user_args()
	var low := args.has("--performance")
	var quality := "performance" if low else "high"
	var screen := get_window()
	screen.content_scale_size = Vector2i(1920,1080) if low else Vector2i(2560,1440)
	screen.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	add_child(city)
	var compiled := World.compile({"seed":SEED,"mode":"standard","sourceDigest":Source.SOURCE,
		"contentDigest":Source.CONTENT,"arenaVersion":Source.TUNING.arenaVersion,
		"generatorVersion":Source.TUNING.generatorVersion})
	if not compiled.ok or not city.reset(compiled.recipe,1):
		stop("City admission")
		return
	var output := args.find("--output")
	var folder := args[output+1] if output >= 0 and output+1 < args.size() else ""
	if not folder.is_empty() and not DirAccess.dir_exists_absolute(folder):
		stop("Create a fresh study output directory")
		return
	var rid := screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var results := {"seed":SEED, "recipe":compiled.recipeDigest, "quality":quality,
		"godot":Engine.get_version_info().string, "release":OS.has_feature("release"),
		"adapter":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"api":RenderingServer.get_video_adapter_api_version(), "shots":[]}
	var rows := PackedStringArray(["site,frame,drawn,wall_us,render_cpu_ms,gpu_ms,draws,primitives,video_bytes,engine_static_bytes"])
	for i in POSES.size():
		var pad: Dictionary = compiled.recipe.surfaces[i]
		var pose := {"x":pad.x+256*POSES[i][0],"y":pad.y,"z":pad.z+256*POSES[i][1],"surface":pad.id}
		var gates := ["open"]
		if i >= 5:
			gates.append("daemon")
		if i >= 6:
			gates.append("moderate")
		var frame := {"player":pose,"gates":gates,"tick":0}
		var observation: Dictionary = city.present(frame,[],quality)
		var attempts := 0
		while not observation.idle and attempts < 360:
			await get_tree().process_frame
			observation = city.present(frame,[],quality)
			attempts += 1
		if not observation.idle:
			stop("Streaming timed out")
			return
		var previous := Time.get_ticks_usec()
		for j in range(-24,48):
			city.present(frame,[],quality)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			rows.append("%d,%d,%d,%d,%.6f,%.6f,%d,%d,%d,%d" % [i+1,j,
				Engine.get_frames_drawn(),now-previous,
				RenderingServer.viewport_get_measured_render_time_cpu(rid),
				RenderingServer.viewport_get_measured_render_time_gpu(rid),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
				OS.get_static_memory_usage()])
			previous = now
		if not folder.is_empty():
			var picture := screen.get_texture().get_image()
			var name_out := "%02d.png" % (i+1)
			if picture.get_size() != screen.content_scale_size or picture.save_png(folder.path_join(name_out)) != OK:
				stop("Native output")
				return
			results.shots.append({"name":name_out,"district":observation.district,"lighting":observation.atmosphere,
				"pose":pose,"gates":gates,"instances":observation.detail,"chunks":observation.chunks.size()})
		else:
			await get_tree().create_timer(1.0).timeout
	if not folder.is_empty():
		var csv := FileAccess.open(folder.path_join("frames.csv"), FileAccess.WRITE)
		csv.store_line("\n".join(rows))
		csv.close()
		var receipt := FileAccess.open(folder.path_join("study.json"), FileAccess.WRITE)
		receipt.store_line(JSON.stringify(results,"  "))
		receipt.close()
	print("PASS seven district views ",quality)
	get_tree().quit()
