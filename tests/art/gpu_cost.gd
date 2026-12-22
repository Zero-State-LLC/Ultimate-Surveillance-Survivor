extends SceneTree
## Lane A GPU cost study (docs/art/CIVIC_PULSE_LIGHTING.md). A measurement,
## not a verifier case. Holds the encounter view on each district hub at dusk
## and at night and reads Godot's measured GPU render time, which vsync does
## not cap (the card08 wall-clock meter is vsync-bound). Run it windowed with a
## fresh isolated profile against a staged encounter game:
##   godot --path <staged game> --script tests/art/gpu_cost.gd -- <out.json> <high|performance>
const WARMUP := 30
const FRAMES := 150

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or DisplayServer.get_name() == "headless":
		print("FAIL gpu cost needs a window, an output path and a preset")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	game.contracts = true
	game.network = true
	if not game.reset():
		quit(1)
		return
	game.quality = args[1]
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var report := {"preset":args[1],"adapter":RenderingServer.get_video_adapter_name(),
		"size":[root.size.x,root.size.y],"warmup":WARMUP,"frames":FRAMES,"samples":[]}
	var original: Dictionary = game.course.state
	var all := []
	for hub: Dictionary in game.course.world.recipe.surfaces:
		for tick in [0,7200]:
			var frame := original.duplicate(true)
			frame.tick = tick
			frame.player.surface = hub.id
			for axis in ["x","y","z"]:
				frame.player[axis] = hub[axis]
			game.course.state = frame
			var gpu := []
			for i in FRAMES:
				game._show_state()
				await RenderingServer.frame_post_draw
				if i >= WARMUP:
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			gpu.sort()
			all.append_array(gpu)
			report.samples.append({"hub":hub.id,"tick":tick,"median_ms":gpu[gpu.size()/2],
				"p95_ms":gpu[int(gpu.size()*0.95)]})
	game.course.state = original
	all.sort()
	report.median_ms = all[all.size()/2]
	report.p95_ms = all[int(all.size()*0.95)]
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report," "))
	file.close()
	print("PASS gpu cost %s median %.3f ms p95 %.3f ms" % [args[1],report.median_ms,report.p95_ms])
	await game.silence()
	quit()
