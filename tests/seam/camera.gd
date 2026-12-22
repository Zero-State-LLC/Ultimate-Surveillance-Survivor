extends SceneTree
# Accepted journey at the same ticks, same range and focal angle.
func _initialize():
	run.call_deferred()

func run():
	var dest := OS.get_cmdline_user_args()[0]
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
	var data := []
	var visible_at := {}
	var cam: Camera3D = game.city._camera
	var old := Vector3(7,25,14)
	while game.course.clock()<7740:
		if not tour.advance(game.course):
			quit(1)
			return
		var state: Dictionary = game.course.state
		var tick: int = state.tick
		if tick not in [3015,3600,7740] and state.pulse.forecasts.is_empty():
			continue
		var p: Dictionary = state.player
		var at := Vector3(p.x,p.y,p.z)/256.0
		var capture := tick in [3015,3600,7740]
		if capture:
			game.enlarged = tick == 7740
			game.reduced = tick == 7740
			for i in 5:
				game._show_state()
				await RenderingServer.frame_post_draw
		for angle in [58,49,45,40]:
			var a := deg_to_rad(float(angle))
			var offset := old if angle==58 else old.length()*(Vector3(1,0,2).normalized()*cos(a)+Vector3.UP*sin(a))
			cam.position = at+offset
			cam.look_at(at)
			var safe := Rect2(0,315,1920,431) if tick==7740 else Rect2(0,222,1920,634)
			for f in state.pulse.forecasts:
				var point := cam.unproject_position(Vector3(f.x,f.y,f.z)/256.0)
				var key := str(angle,"/",f.id)
				if safe.has_point(point) and not visible_at.has(key):
					visible_at[key] = {"angle":angle,"tick":tick,"lead":f.hitTick-tick,"attack":f.kind}
			if capture:
				var ray := cam.project_ray_normal(Vector2(960,safe.position.y))
				var far := cam.position+ray*((at.y-cam.position.y)/ray.y)
				var dir := Vector3(1,0,2).normalized()
				var occluders := 0
				for s in game.course.world.recipe.solids:
					var lo := Vector3(s.x0,s.y0,s.z0)/256.0
					var hi := Vector3(s.x1,s.y1,s.z1)/256.0
					if AABB(lo,hi-lo).intersects_segment(at+Vector3.UP*0.12,cam.position)!=null:
						occluders += 1
				data.append({"tick":tick,"angle":angle,"height":cam.unproject_position(at).distance_to(cam.unproject_position(at+Vector3.UP*1.9)),
					"forward":(at-far).dot(dir),"occluders":occluders,"digest":game.course.kernel.digest()})
				game.info.queue_redraw()
				game.signals.queue_redraw()
				await RenderingServer.frame_post_draw
				game.get_viewport().get_texture().get_image().save_png(dest.path_join("%d-%d.png"%[tick,angle]))
	var file := FileAccess.open(dest.path_join("camera.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"samples":data,"first_visible_targets":visible_at.values()}))
	file.close()
	await game.silence()
	print("PASS framing ",data.size())
	quit()
