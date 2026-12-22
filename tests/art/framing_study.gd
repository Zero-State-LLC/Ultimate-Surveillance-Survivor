extends SceneTree
## Lane A framing study (docs/art/CIVIC_PULSE_LIGHTING.md, camera table and
## forecast leads). A measurement, not a verifier case. Replays the accepted
## journey tour and measures it from the frozen 58 degree view, the shipped
## 45 degree view (main.gd VIEW) and 40 degrees at the same range, bearing and
## lens: courier height in 1080p pixels, visible ground forward, behind and
## across, occluding solids, and for every forecast the first tick it enters
## the safe area of each view (lead = hit tick minus that tick). Presentation
## only; the kernel digest is recorded with every sample to prove the run is
## identical for every angle. Run it windowed at 1920x1080 with a fresh
## isolated profile against a staged encounter game:
##   godot --path <staged game> --resolution 1920x1080 --script tests/art/framing_study.gd -- <out dir> [frames]
## With "frames", it also saves one PNG per view at the six capture ticks.
func _initialize():
	run.call_deferred()

func run():
	var dest := OS.get_cmdline_user_args()[0]
	var frames := OS.get_cmdline_user_args().has("frames")
	DirAccess.make_dir_recursive_absolute(dest)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	game.contracts = true
	game.patrol = true
	game.network = true
	game.kit = 1
	game.difficulty = 0
	if not game.reset():
		quit(1)
		return
	var tour := preload("res://tour.gd").new()
	var views := {58:Vector3(7,25,14),45:load("res://main.gd").VIEW,
		40:Vector3(7,25,14).length()*(Vector3(1,0,2).normalized()*cos(deg_to_rad(40.0))+Vector3.UP*sin(deg_to_rad(40.0)))}
	var data := []
	var first := {}
	var seen_ids := {}
	var cam: Camera3D = game.city._camera
	var size: Vector2 = game.get_viewport().get_visible_rect().size
	var dir := Vector3(1,0,2).normalized()
	while game.course.clock()<7740:
		if not tour.advance(game.course):
			quit(1)
			return
		var state: Dictionary = game.course.state
		var tick: int = state.tick
		var capture := tick in [550,935,3015,3600,5460,7740]
		if not capture and state.pulse.forecasts.is_empty():
			continue
		var p: Dictionary = state.player
		var at := Vector3(p.x,p.y,p.z)/256.0
		if capture:
			game.enlarged = tick == 7740
			game.reduced = tick == 7740
			for i in 5:
				game._show_state()
				await RenderingServer.frame_post_draw
		var top := 315.0 if tick==7740 else 222.0
		var bottom := 746.0 if tick==7740 else 856.0
		var safe := Rect2(0,top/1080.0*size.y,size.x,(bottom-top)/1080.0*size.y)
		for angle in views:
			cam.position = at+views[angle]
			cam.look_at(at)
			for f in state.pulse.forecasts:
				var key := str(angle,"/",f.id)
				seen_ids[f.id] = f.kind
				var world := Vector3(f.x,f.y,f.z)/256.0
				if not cam.is_position_behind(world) and safe.has_point(cam.unproject_position(world)) and not first.has(key):
					first[key] = {"angle":angle,"id":f.id,"tick":tick,"lead":f.hitTick-tick,"attack":f.kind}
			if capture:
				var ground := func(px: Vector2) -> Vector3:
					var o := cam.project_ray_origin(px)
					var n := cam.project_ray_normal(px)
					return o+n*((at.y-o.y)/n.y)
				var row: float = cam.unproject_position(at).y
				var far: Vector3 = ground.call(Vector2(size.x/2,safe.position.y))
				var near: Vector3 = ground.call(Vector2(size.x/2,safe.end.y))
				var left: Vector3 = ground.call(Vector2(0,row))
				var right: Vector3 = ground.call(Vector2(size.x,row))
				var occluders := 0
				for s in game.course.world.recipe.solids:
					var lo := Vector3(s.x0,s.y0,s.z0)/256.0
					var hi := Vector3(s.x1,s.y1,s.z1)/256.0
					if AABB(lo,hi-lo).intersects_segment(at+Vector3.UP*0.12,cam.position)!=null:
						occluders += 1
				data.append({"tick":tick,"angle":angle,
					"courier_px":cam.unproject_position(at).distance_to(cam.unproject_position(at+Vector3.UP*1.9))*1080.0/size.y,
					"forward_m":(at-far).dot(-dir)*-1.0,"behind_m":(near-at).dot(dir),"lateral_m":left.distance_to(right),
					"occluders":occluders,"digest":game.course.kernel.digest()})
				if angle == 45:
					cam.position = at+views[45]
				game.info.queue_redraw()
				game.signals.queue_redraw()
				await RenderingServer.frame_post_draw
				if frames:
					game.get_viewport().get_texture().get_image().save_png(dest.path_join("%d-%d.png"%[tick,angle]))
	var summary := {}
	for angle in views:
		var leads := []
		var hidden := []
		for id in seen_ids:
			var key := str(angle,"/",id)
			if first.has(key):
				leads.append(first[key].lead)
			else:
				hidden.append(id)
		leads.sort()
		summary[str(angle)] = {"forecasts":seen_ids.size(),"seen_in_safe_area":leads.size(),"never_in_safe_area":hidden,
			"min_lead":leads[0] if leads else -1,"median_lead":leads[leads.size()/2] if leads else -1}
	var file := FileAccess.open(dest.path_join("framing.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"viewport":[size.x,size.y],"summary":summary,"samples":data,"first_visible":first.values()},"  "))
	file.close()
	await game.silence()
	print("PASS framing ",data.size()," ",JSON.stringify(summary))
	quit()
