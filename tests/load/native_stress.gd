extends SceneTree
## #29 A15. Native Windows Vulkan Forward+ GPU/CPU stress benchmark.
## Progressive 100k static MultiMesh instances across 6 chunks + 1k simulated
## Director entities rendered live on GPU. Separate from release budgets.
const Director := preload("res://director.gd")
const Route := preload("res://route.gd")

const EXPECTED := {
	25: "5bb9433ea3e4ca8194e0543ed42c0b76017629f9590681c8ac39d98bd1aec5f7",
	100: "895d6500c6c3cdeda7e6e740ee4b124df35006b08b4d88afebed17096bd00a92",
	500: "a711ae3b6f8415e1c6a144f3e95f096091a7151390fd8fe43851dd3f100ccc3b",
	1000: "273a1a9e83712b4d59c419b2b79c183277b6cd423dbe3b23459d1d93c3ba5e75",
}

var rid: RID
var preset := "1440p_high"
var static_frames := 60
var smoke := false
var stage: Node3D
var camera: Camera3D


func _initialize():
	call_deferred("_run")


func _arg_value(args: PackedStringArray, flag: String, fallback: String) -> String:
	var idx := args.find(flag)
	if idx >= 0 and idx + 1 < args.size():
		return args[idx + 1]
	return fallback


func _setup_stage() -> Vector2i:
	var args := OS.get_cmdline_user_args()
	preset = _arg_value(args, "--preset", "1440p_high")
	smoke = args.has("--smoke")
	static_frames = maxi(5, _arg_value(args, "--frames", "12" if smoke else "60").to_int())
	var target := Vector2i(2560, 1440) if preset == "1440p_high" else Vector2i(1920, 1080)
	var win := root
	rid = win.get_viewport_rid()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_size = Vector2i(1920, 1080)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(target)
	DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(rid, true)

	stage = Node3D.new()
	root.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c1736")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("637ebd")
	env.ssao_enabled = preset == "1440p_high"
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	sun.rotation_degrees = Vector3(-42, -38, 0)
	stage.add_child(sun)

	camera = Camera3D.new()
	camera.fov = 52
	camera.far = 1200.0
	camera.current = true
	camera.position = Vector3(64, 95, 165)
	stage.add_child(camera)
	camera.look_at(Vector3(64, 0, 24))
	return target


func _run_static_step(chunks: Array, count: int) -> bool:
	var holder := Node3D.new()
	stage.add_child(holder)
	var setup_start := Time.get_ticks_usec()
	var total := 0
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.42, 1.4, 0.42)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("5a7692")
	mat.roughness = 0.45
	mesh.material = mat
	for idx in chunks.size():
		var chunk: Dictionary = chunks[idx]
		var remaining_chunks := chunks.size() - idx
		var batch := MultiMesh.new()
		batch.mesh = mesh
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.instance_count = ceili(float(count - total) / remaining_chunks)
		var base := Vector3(chunk.x * 128.0, 0.7, chunk.z * 128.0)
		for i in batch.instance_count:
			var pos := base + Vector3((i % 256) * 0.5, 0.0, floori(i / 256.0) * 0.5)
			batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		holder.add_child(node)
		total += batch.instance_count
	var setup_us := Time.get_ticks_usec() - setup_start
	if total != count:
		holder.free()
		return false

	# Warm 5 frames so Vulkan buffers & PSOs are resident before timing.
	for _w in 5:
		await process_frame

	var wall_samples := []
	var cpu_samples := []
	var gpu_samples := []
	var draws := 0
	var prims := 0
	var vram := 0
	var prev_us := Time.get_ticks_usec()
	for f in static_frames:
		camera.position = Vector3(64.0 + sin(f * 0.08) * 18.0, 95.0, 165.0)
		camera.look_at(Vector3(64, 0, 24))
		await process_frame
		var now_us := Time.get_ticks_usec()
		wall_samples.append(now_us - prev_us)
		prev_us = now_us
		cpu_samples.append(int(round(RenderingServer.viewport_get_measured_render_time_cpu(rid) * 1000.0)))
		gpu_samples.append(int(round(RenderingServer.viewport_get_measured_render_time_gpu(rid) * 1000.0)))
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		vram = maxi(vram, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))

	print("static ", JSON.stringify({
		"count": total,
		"chunks": chunks.size(),
		"setup_us": setup_us,
		"wall_us": wall_samples,
		"render_cpu_us": cpu_samples,
		"render_gpu_us": gpu_samples,
		"draws": draws,
		"prims": prims,
		"vram_bytes": vram,
	}))
	holder.free()
	await process_frame
	return true


func _run_entity_step(recipe: Dictionary, player: Dictionary, count: int) -> bool:
	var director := Director.new()
	var live := {"nextId": 125}
	director.reset(recipe, "assist", live)
	var actors := []
	var i := 0
	while actors.size() < count:
		var pad: Dictionary = recipe.surfaces[i % 7]
		var cell := floori(i / 7.0)
		var actor: Dictionary = live.enemies[i % 2].duplicate()
		actor.id = str(125 + actors.size())
		actor.surface = pad.id
		actor.y = pad.y
		actor.x = pad.x + ((cell % 16) * 2 - 15) * 256
		actor.z = pad.z + (floori(cell / 16.0) * 2 - 15) * 256
		actor.mode = "patrol"
		actor.lostAt = 0
		actor.goalX = actor.x
		actor.goalZ = actor.z
		i += 1
		if Director.visible(actor, actor, recipe.solids):
			actors.append(actor)
	live.enemies = actors
	var start_hash := JSON.stringify(actors).sha256_text()

	# Render all simulated entities live via MultiMesh on GPU while stepping Director.
	var batch := MultiMesh.new()
	var body := BoxMesh.new()
	body.size = Vector3(0.75, 1.6, 0.75)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("e54865")
	body.material = mat
	batch.mesh = body
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.instance_count = actors.size()
	for idx in actors.size():
		var a: Dictionary = actors[idx]
		batch.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(a.x, a.y, a.z) / 256.0 + Vector3(0, 0.8, 0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	stage.add_child(node)
	camera.position = Vector3(64, 85, 145)
	camera.look_at(Vector3(64, 0, 0))
	for _w in 4:
		await process_frame

	var coord_samples := []
	var wall_samples := []
	var cpu_samples := []
	var gpu_samples := []
	var vram := 0
	var prev_us := Time.get_ticks_usec()
	for tick in range(1, 25):
		var c0 := Time.get_ticks_usec()
		director.coordinate(tick, player, {}, live)
		var c1 := Time.get_ticks_usec()
		coord_samples.append(c1 - c0)
		for idx in actors.size():
			var a: Dictionary = actors[idx]
			batch.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(a.x, a.y, a.z) / 256.0 + Vector3(0, 0.8, 0)))
		await process_frame
		var now_us := Time.get_ticks_usec()
		wall_samples.append(now_us - prev_us)
		prev_us = now_us
		cpu_samples.append(int(round(RenderingServer.viewport_get_measured_render_time_cpu(rid) * 1000.0)))
		gpu_samples.append(int(round(RenderingServer.viewport_get_measured_render_time_gpu(rid) * 1000.0)))
		vram = maxi(vram, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))

	var digest := JSON.stringify(actors).sha256_text()
	print("entities ", JSON.stringify({
		"count": actors.size(),
		"digest": digest,
		"coord_us": coord_samples,
		"wall_us": wall_samples,
		"render_cpu_us": cpu_samples,
		"render_gpu_us": gpu_samples,
		"vram_bytes": vram,
	}))
	node.free()
	await process_frame
	if actors.size() != count or digest == start_hash:
		return false
	if EXPECTED.has(count) and digest != EXPECTED[count]:
		push_error("Director stress digest mismatch at count=%d: %s != %s" % [count, digest, EXPECTED[count]])
		return false
	return true


func _run():
	var target := _setup_stage()
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var fb := root.get_texture().get_image().get_size()
	var ver := Engine.get_version_info()
	var origin_unix_ms := int(round(Time.get_unix_time_from_system() * 1000.0))
	print("meta ", JSON.stringify({
		"preset": preset,
		"smoke": smoke,
		"os": OS.get_name(),
		"adapter_name": RenderingServer.get_video_adapter_name(),
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(),
		"adapter_api": RenderingServer.get_video_adapter_api_version(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"rendering_method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"target_size": [target.x, target.y],
		"fb_size": [fb.x, fb.y],
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
		"max_fps": Engine.max_fps,
		"engine": "Godot Engine v" + str(ver.string),
		"origin_unix_ms": origin_unix_ms,
	}))
	var route := Route.new()
	if not route.operation("standard", "20261212", "chorus", "assist"):
		quit(1)
		return
	var static_counts := [10000, 100000] if smoke else [10000, 25000, 50000, 100000]
	for count in static_counts:
		if not await _run_static_step(route.world.recipe.chunks, count):
			quit(1)
			return
	var entity_counts := [25, 1000] if smoke else [25, 100, 250, 500, 1000]
	for count in entity_counts:
		if not await _run_entity_step(route.world.recipe, route.state.player, count):
			quit(1)
			return
	print("PASS native_stress")
	quit(0)
