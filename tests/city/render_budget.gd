extends SceneTree
## Lane city-render, U-15 A03 (render scalability). Counts what the renderer
## draws at the eight live Civic Seam capture stations: the title view and the
## seven scripted gameplay stations of the live capture tool (seed 20261212,
## standard, Civic Seam rules, high preset). Counts need a real renderer: run
## windowed at 1920x1080 with an isolated profile (tests/city/run_budget.py).
## Writes counts.json and one PNG per station under --out. Objects in frame are
## also split by pass (3D visible, 3D shadow, 2D canvas), and the city's own
## share is measured by hiding the presenter's geometry for two frames. With
## --baseline it requires at least 30% fewer city objects in frame overall and
## no station worse on total, 3D or city objects. Frame time is never compared:
## the host GPU is shared.
##   godot --path <staged> --resolution 1920x1080 --script tests/city/render_budget.gd
##         -- --out <dir> [--baseline <counts.json>] [--detail]
const HordeMesh := preload("res://horde_mesh.gd")
# Sorted tags. 03-plaza-horde never triggers on this route (as in the live tool).
const STATIONS := ["00-title","01-start","02-street-fight","04-correlator","05-daemon","06-court","07-extraction","08-terminal"]
const TARGET := 0.30
const SAMPLES := 5
const SETTLE := 240

var out_dir := ""
var baseline := ""
var detail := false
var record := {"run":{}, "stations":[]}

func _initialize():
	run.call_deferred()

func _arm(game):
	game.quality = "high"
	game.enlarged = false
	game.reduced = false
	game.captions = true
	game.gamepad = false
	game.choosing = false
	game.civic_rules = true
	game.density_rules = false
	game.operation = "standard"
	game.run_seed = "20261212"
	game.kit = 0
	game.difficulty = 1
	game.network = true
	game.patrol = true
	game.contracts = true
	game.workshop = false

func _info(game) -> Dictionary:
	var d := {
		"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
	}
	var view: Viewport = game.get_viewport()
	var kinds := {"visible":Viewport.RENDER_INFO_TYPE_VISIBLE, "shadow":Viewport.RENDER_INFO_TYPE_SHADOW}
	if ClassDB.class_has_integer_constant("Viewport","RENDER_INFO_TYPE_CANVAS"):
		kinds["canvas"] = ClassDB.class_get_integer_constant("Viewport","RENDER_INFO_TYPE_CANVAS")
	for pass_name in kinds:
		d[pass_name] = [view.get_render_info(kinds[pass_name],Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
			view.get_render_info(kinds[pass_name],Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			view.get_render_info(kinds[pass_name],Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)]
	return d

# Diagnostic only: visible geometry inside the camera frustum, grouped by the
# script that owns it. Ignores occlusion and visibility ranges.
func _composition(game) -> Dictionary:
	var cam: Camera3D = game.get_viewport().get_camera_3d()
	var planes := cam.get_frustum()
	var groups := {}
	var stack: Array[Node] = [game]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if not node is GeometryInstance3D or not node.is_visible_in_tree():
			continue
		var box: AABB = node.global_transform * node.get_aabb()
		var outside := false
		for plane: Plane in planes:
			var inner := Vector3(box.position.x if plane.normal.x > 0 else box.end.x,
				box.position.y if plane.normal.y > 0 else box.end.y,
				box.position.z if plane.normal.z > 0 else box.end.z)
			if plane.distance_to(inner) > 0:
				outside = true
				break
		if outside:
			continue
		var owner_node := node
		while owner_node and (owner_node.get_script() == null or owner_node.get_script().resource_path == ""):
			owner_node = owner_node.get_parent()
		var key := "%s:%s" % [owner_node.get_script().resource_path.get_file() if owner_node else "?", node.get_class()]
		groups[key] = groups.get(key,0)+1
	return groups

func _station(game, tag: String, extra := {}):
	var report := {}
	var frames := 0
	for i in SETTLE:
		report = game._show_state()
		await RenderingServer.frame_post_draw
		frames += 1
		if i >= 5 and report.get("idle",true):
			break
	var samples := []
	for i in SAMPLES:
		game._show_state()
		await RenderingServer.frame_post_draw
		samples.append(_info(game))
	var scene_objects: int = samples.map(func(x):return x.visible[0]+x.shadow[0]).max()
	var city := await _city_share(game)
	var img: Image = game.get_viewport().get_texture().get_image()
	var file := tag+".png"
	var saved := img.save_png(out_dir.path_join("frames").path_join(file))
	var s: Dictionary = game.course.state
	var entry := {"tag":tag, "tick":int(s.tick), "surface":str(s.player.surface), "settle_frames":frames,
		"idle":report.get("idle",true), "png":file if saved == OK else "",
		"camera":var_to_str(game.get_viewport().get_camera_3d().global_position),
		"objects":samples.map(func(x):return x.objects).max(),
		"draw_calls":samples.map(func(x):return x.draw_calls).max(),
		"primitives":samples.map(func(x):return x.primitives).max(),
		"scene_objects":scene_objects, "city_objects":scene_objects-city.objects, "city_nodes":city.nodes,
		"samples":samples, "digest":game.course.kernel.digest()}
	if detail:
		entry["composition"] = _composition(game)
	entry.merge(extra,true)
	record.stations.append(entry)
	print("RENDER ",tag," tick=",entry.tick," objects=",entry.objects," draw_calls=",entry.draw_calls,
		" primitives=",entry.primitives," scene_objects=",scene_objects," city_objects=",entry.city_objects," settle=",frames)

# Objects in the 3D passes with every geometry node the city presenter owns
# hidden. Its share of the frame is the difference. Hides the render instances
# only, never the nodes: solid occluders are children of their solids, and every
# city occluder must keep occluding exactly as in the sampled frames. Restores
# what it hid.
func _city_share(game) -> Dictionary:
	var hidden: Array[RID] = []
	var stack: Array[Node] = [game.city]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if node is GeometryInstance3D and node.is_visible_in_tree():
			var owner_node := node
			while owner_node and owner_node.get_script() == null:
				owner_node = owner_node.get_parent()
			if owner_node == game.city:
				hidden.append(node.get_instance())
	for instance in hidden:
		RenderingServer.instance_set_visible(instance,false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var cut := _info(game)
	for instance in hidden:
		RenderingServer.instance_set_visible(instance,true)
	await RenderingServer.frame_post_draw
	return {"objects":cut.visible[0]+cut.shadow[0], "nodes":hidden.size()}

func _evade(s: Dictionary, cmd: Dictionary):
	if s.player.cooldownTicks > 1:
		return
	for warning in s.pulse.forecasts:
		if warning.surface == s.player.surface and warning.hitTick - s.tick == 5:
			cmd.moveX = 0
			cmd.moveZ = -127 if s.player.z > 0 else 127
			cmd.dodge = true
			return

func _pick_choice(s: Dictionary) -> String:
	var offer: Dictionary = s.build
	match offer.pending:
		"branch":
			return "ghostStep" if "ghostStep" in offer.options else offer.options[0]
		"specialization":
			return offer.options[0]
		_:
			for id in ["vitality","heal","kineticCadence","quickRecovery",offer.options.front()]:
				if id in offer.options:
					return id
	return offer.options[0]

func run():
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i+1 < args.size():
			out_dir = args[i+1]
		elif args[i] == "--baseline" and i+1 < args.size():
			baseline = args[i+1]
		elif args[i] == "--detail":
			detail = true
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		print("FAIL render budget needs --out and a windowed renderer")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("frames"))
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	game.get_window().set_flag(Window.FLAG_NO_FOCUS,true)
	game.get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	_arm(game)
	if not game.reset():
		print("FAIL game.reset()")
		quit(3)
		return
	record.run = {"godot":Engine.get_version_info().string, "adapter":RenderingServer.get_video_adapter_name(),
		"viewport":var_to_str(game.get_viewport().get_visible_rect().size), "quality":game.quality,
		"occlusion_culling":ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling",false),
		"identity":game.course.state.identity.duplicate(true)}
	game._title()
	await _station(game,"00-title",{"stage":"title"})
	game.home.hide()
	game.info.show()
	_arm(game)
	if not game.reset():
		print("FAIL post-title game.reset()")
		quit(4)
		return
	var path: Array = [[-64,0,"cache"],[-64,64,"walk"],[0,64,"walk"],[0,0,"pulse"],[64,0,"walk"],
		[64,6,"disrupt"],[64,0,"walk"],[72,0,"daemon"],[128,0,"moderate"],[192,0,"exit"]]
	var got := {}
	for step in 22000:
		var s: Dictionary = game.course.state
		if game.course.complete() or path.is_empty():
			break
		var cmd := {"moveX":0, "moveZ":0, "dodge":false, "targetCycle":false, "interact":false, "choiceId":null}
		if s.get("build",{}).get("pending",""):
			cmd.choiceId = _pick_choice(s)
		else:
			var p: Dictionary = s.player
			var goal: Array = path[0]
			var action: String = goal[2]
			var dx: int = goal[0]*256-p.x
			var dz: int = goal[1]*256-p.z
			if absi(dx) > 16:
				cmd.moveX = signi(dx)*127
			elif absi(dz) > 16:
				cmd.moveZ = signi(dz)*127
			else:
				match action:
					"walk":
						path.pop_front()
					"cache","pulse","disrupt":
						if s.contracts.core != action:
							path.pop_front()
						elif action == "disrupt":
							cmd.interact = true
					"daemon","moderate":
						if action in s.gates:
							path.pop_front()
			if action in ["pulse","daemon","moderate"] and absi(dx) < 512:
				_evade(s,cmd)
			if action == "daemon" and s.get("daemon",{}).get("relayOpen",false):
				cmd.interact = true
		game._advance(cmd)
		s = game.course.state
		var tick: int = int(s.tick)
		var live := 0
		var correlator := false
		for e in s.pulse.enemies:
			if e.hp > 0:
				live += 1
				if not HordeMesh.is_mass_kind(e.kind) and e.kind not in ["improperSearchDaemon","algorithmicModerate"]:
					correlator = true
		var tag := ""
		if not got.has("01-start") and tick == 30:
			tag = "01-start"
		elif not got.has("02-street-fight") and tick > 150 and live >= 5 and s.pulse.forecasts.size() > 0:
			tag = "02-street-fight"
		elif not got.has("04-correlator") and correlator:
			tag = "04-correlator"
		elif not got.has("05-daemon") and s.get("daemon",{}).get("status","") == "active" and s.daemon.get("forecast",{}).size() > 0:
			tag = "05-daemon"
		elif not got.has("06-court") and s.get("moderate",{}).get("status","") == "active" and s.moderate.get("forecast",{}).size() > 0:
			tag = "06-court"
		elif not got.has("07-extraction") and s.get("extraction",{}).get("hold",0) > 120:
			tag = "07-extraction"
		if tag:
			got[tag] = true
			await _station(game,tag)
	await _station(game,"08-terminal",{"terminal":str(game.course.state.terminal)})
	record.run["final_tick"] = int(game.course.clock())
	record.run["terminal"] = str(game.course.state.terminal)
	var f := FileAccess.open(out_dir.path_join("counts.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(record,"  "))
	f.close()
	var tags: Array = record.stations.map(func(x):return x.tag)
	tags.sort()
	var ok: bool = tags == STATIONS
	if not ok:
		print("FAIL stations ",tags)
	if ok and baseline:
		ok = _compare(JSON.parse_string(FileAccess.get_file_as_string(baseline)))
	await game.silence()
	if ok:
		print("PASS render budget stations=",tags.size()," terminal=",record.run.terminal," tick=",record.run.final_tick)
	else:
		print("FAIL render budget")
	quit(0 if ok else 1)

func _compare(before) -> bool:
	if not before is Dictionary or not before.has("stations"):
		print("FAIL unreadable baseline")
		return false
	var old := {}
	for entry in before.stations:
		old[entry.tag] = entry
	var sums := {}
	for field in ["objects","scene_objects","city_objects","draw_calls","primitives"]:
		sums[field] = [0,0]
	var ok := true
	for entry in record.stations:
		if not old.has(entry.tag):
			print("FAIL baseline lacks ",entry.tag)
			return false
		var was: Dictionary = old[entry.tag]
		if was.tick != entry.tick or was.digest != entry.digest:
			print("FAIL station ",entry.tag," moved: tick ",was.tick,"->",entry.tick)
			ok = false
		for field in sums:
			sums[field][0] += int(was.get(field,0))
			sums[field][1] += int(entry[field])
		print("BUDGET %s objects %d -> %d scene %d -> %d city %d -> %d draw_calls %d -> %d primitives %d -> %d" % [entry.tag,
			was.objects,entry.objects,was.scene_objects,entry.scene_objects,was.city_objects,entry.city_objects,
			was.draw_calls,entry.draw_calls,was.primitives,entry.primitives])
		for field in ["objects","scene_objects","city_objects"]:
			if entry[field] > was[field]:
				print("FAIL station ",entry.tag," draws more ",field)
				ok = false
	for field in sums:
		var cut := 1.0-float(sums[field][1])/maxf(1.0,sums[field][0])
		print("BUDGET overall %s %d -> %d (%.1f%% fewer)" % [field,sums[field][0],sums[field][1],cut*100.0])
	var city_cut := 1.0-float(sums.city_objects[1])/maxf(1.0,sums.city_objects[0])
	if city_cut < TARGET:
		print("FAIL city objects %.1f%% fewer, target %d%%" % [city_cut*100.0,TARGET*100])
	return ok and city_cut >= TARGET
