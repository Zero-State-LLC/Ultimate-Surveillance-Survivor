extends RefCounted
## Private Windows candidate verification. Use a fresh, explicitly marked profile.
## The driver sends accepted commands through the real operation. No world state writes.
const Pilot := preload("res://world_pilot.gd")
const Kit := preload("res://sdk_kit.gd")
const KIT_NAMES := ["Rain Harbor","Breakwater Courier","Tide Vendor","Harbor Magistrate"]
const ORACLES := {"quick":"d58a957c893135ff3590be13c0cce998a1ef86f8ad89c4ec976dac54bfd1e1f3","standard":"3eb020597bf2c594ed719bcde1f76416bf42186cca4d69aa2502ee1dc4397880"}
var game
var page
var pilot
var kind := ""
var selected := []
var capture_index := 0
var error := ""
## P6 examples: an absolute folder of independently built creator kits. The proof
## then installs those files instead of the bundled templates and has no stock oracle.
var kits_dir := ""
var label := ""

func run(app, purpose: String):
	game=app
	kind=purpose
	kits_dir=OS.get_environment("USS_SDK_REVIEW_KITS")
	label="examples" if kits_dir else kind
	page=game.content
	game.set_physics_process(false)
	game.set_process_input(false)
	var dir := DirAccess.open("user://")
	if not dir or dir.dir_exists("ultimate-v3") or dir.dir_exists("uss-custom-v1") or not FileAccess.file_exists("user://sdk-test-profile") \
			or (kits_dir and (kind!="proof" or not kits_dir.is_absolute_path() or not DirAccess.dir_exists_absolute(kits_dir))):
		print("FAIL requires a disposable profile")
		await game.silence()
		game.get_tree().quit(3)
		return
	var window: Window = game.get_window()
	window.set_flag(Window.FLAG_NO_FOCUS,true)
	game.cues.muted=true
	game._title()
	await game.get_tree().process_frame
	if kind=="cards":
		await _picture("title")
	page.open(false,false)
	game.home.hide()
	if kind=="cards":
		await _picture("import")
	var ok := (not kits_dir or reject_tampered()) and install()
	if ok and kind=="cards":
		await _picture("installed")
		key(KEY_I)
		await _picture("details")
		key(KEY_ESCAPE)
		page.tab_to(0)
		page.large=true
		page.tab_to(0)
		await _picture("selection-large")
		page.large=false
		page.tab_to(0)
	if ok:
		if kind in ["soak","bench","sample"]:
			ok=await benchmark()
		else:
			ok=await journey()
	ok=ok and error.is_empty()
	print("PASS SDK native "+label if ok else "FAIL SDK native "+label+" "+error)
	await game.silence()
	game.get_tree().quit(0 if ok else 4)

func key(code: int):
	var e := InputEventKey.new()
	e.keycode=code
	e.pressed=true
	page.event_action(e)

func kit_paths() -> Array:
	if not kits_dir:
		return KIT_NAMES.map(func(n):return OS.get_executable_path().get_base_dir().path_join("Kits/"+n+".usskit"))
	var files := Array(DirAccess.get_files_at(kits_dir)).filter(func(f):return f.get_extension()=="usskit")
	files.sort()
	return files.map(func(f):return kits_dir.path_join(f))

func slot(h: String) -> String:
	return Kit.check(page.db.data.catalog[h]).get("slot","")

# Edit one package's content but keep its envelope and recorded digest.
func reject_tampered() -> bool:
	var paths := kit_paths()
	var text := FileAccess.get_file_as_string(paths[0]) if paths else ""
	var changed := text.replace("\"name\":\"","\"name\":\"Edited ")
	var file := "user://tampered.usskit"
	var f := FileAccess.open(file,FileAccess.WRITE)
	if not text or changed==text or not f:
		error="no kit to tamper with"
		return false
	f.store_string(changed)
	f.close()
	page.inspect_file(file)
	var code: String=page.pending.get("error",{}).get("code","")
	print("REJECTED ",code," ",page.notice)
	if page.pending.get("ok",true) or code!="checksum" or not page.db.data.catalog.is_empty():
		error="tampered kit admitted"
		return false
	return true

func install() -> bool:
	for at in kit_paths():
		page.inspect_file(at)
		if not page.pending.ok:
			error=Kit.diagnostic(page.pending)
			return false
		var h: String=page.pending.sha256
		if not selected.has(h):
			selected.append(h)
		key(KEY_ENTER)
		if page.tab!=2:
			return false
		if not page.db.data.selected.has(h):
			key(KEY_ENTER)
		if not page.db.data.selected.has(h):
			return false
	if kits_dir:
		# The journey changes the city first and then the character kit.
		selected.sort_custom(func(a,b):return Kit.SLOTS.find(slot(a))<Kit.SLOTS.find(slot(b)))
		if selected.size()!=2 or slot(selected[0])!="city" or slot(selected[1])!="player":
			error="examples need one city and one courier kit"
			return false
	print("INSTALLED ", JSON.stringify(page.db.selection().lock))
	return true

func triangles(mesh: Mesh) -> int:
	var count := 0
	for s in mesh.get_surface_count():
		var n: int=mesh.surface_get_array_index_len(s)
		@warning_ignore("integer_division")
		count+=(n if n>0 else mesh.surface_get_array_len(s))/3
	return count

# Report what the launched operation actually presents from the installed kits.
func loaded() -> bool:
	print("LOADED city ",JSON.stringify(game.info.district_names))
	var tiles := 0
	for node in game.scenery.get_children():
		if node.get_script()==preload("res://sdk_streets.gd"):
			tiles=node.get_child_count()
	print("LOADED streets ",tiles)
	var decl: Dictionary=game.custom.get("slots",{}).get("player",{})
	var skin: Node=game.city._actor._custom
	if decl.is_empty() or decl.parts.size()!=1 or not skin:
		error="courier skin"
		return false
	var plain := decl.duplicate(true)
	plain.parts=[]
	var bare: Node3D=preload("res://sdk_player.gd").new(plain)
	var extra: int=triangles(skin.body.mesh)-triangles(bare.body.mesh)
	bare.free()
	var part: Dictionary=decl.parts[0]
	@warning_ignore("integer_division")
	var expected: int=part.indices.size()/3
	print("LOADED courier %s %s %s %s triangles %d of %d" % [decl.palette,decl.shape,part.bone,part.sha256,extra,expected])
	if extra!=expected or tiles!=7:
		error="loaded presentation"
		return false
	return true

func launch(mode: String) -> bool:
	if not page.visible:
		game._title()
		game.home.hide()
		page.open(false,false)
	page.tab_to(0)
	if mode=="standard":
		key(KEY_DOWN)
	key(KEY_ENTER)
	if not game.choosing or game._selection.mode!=mode or game._selection.eligible:
		return false
	game._selection.seed="20261212"
	game._selection.kit=game.KITS.find("chorus")
	game._selection.difficulty=0
	game.choosing=false
	game._launch()
	pilot=Pilot.new()
	return game.custom and page.db.in_use and game.course.state.identity.arenaVersion=="uss-kit-city-001"

func advance(visible: bool) -> bool:
	var before: Dictionary = game.course.state
	if not pilot.advance(game.course):
		error="pilot rejected at "+str(game.course.clock())
		return false
	game._review_feedback(before)
	if visible:
		game._show_state()
	return true

func journey() -> bool:
	if not launch("quick"):
		return false
	if kits_dir and not loaded():
		return false
	if page.db.remove(selected[0]).ok:
		return false
	var film := kind=="cards"
	if film:
		await _picture("harbor")
	var previous := -1
	for i in 15000:
		if game.course.complete():
			break
		var t: int = game.course.clock()
		var photo := film and t in [104,570,1500,3230,4770,7460,9020]
		var section := film and (t<240 or (t>=450 and t<630) or (t>=3080 and t<3200) or (t>=6640 and t<6820) or (t>=8800 and t<9040))
		if not advance(photo or section or i%60==0):
			return false
		if photo:
			await _picture("tick-%04d" % t)
			if t in [1500,4770,7460]:
				await _comparison(t)
		if section and t!=previous and t%2==0:
			if t<120:
				var origin: Vector3 = game.city._actor.position
				game.city._camera.position=origin+Vector3(-2.8,2.1,3.1)
				game.city._camera.look_at(origin+Vector3.UP*1.03)
				game.info.hide()
				game.signals.hide()
			else:
				game.info.show()
			await _picture("frame-%04d" % capture_index,1)
			capture_index+=1
		previous=t
		if i%180==0:
			await game.get_tree().process_frame
	# Examples have no pinned oracle here. The gate compares this digest with source and pack runs.
	if game.course.state.terminal!="extracted" or (not kits_dir and game.course.kernel.digest()!=ORACLES.quick) or page.db.data.history.size()!=1:
		error="terminal"
		return false
	game._show_state()
	if film:
		await _picture("extraction")
	print("EXTRACTED ",game.course.clock()," ",game.course.kernel.digest()," ",game.custom_run.last.receipt.eventsDigest)
	game._title()
	game.home.hide()
	page.open(false,false)
	var original: Dictionary=page.db.data.history[0].duplicate(true)
	var changed: Dictionary=page.db.data.catalog[selected[1]].duplicate(true)
	changed.manifest.version="1.0.1"
	changed.declaration.palette="moss"
	var file := "user://update.usskit"
	if not Kit.pack(changed,file).ok:
		return false
	page.inspect_file(file)
	key(KEY_ENTER)
	key(KEY_ENTER)
	if page.db.selection().lock.presentation==original.lock.presentation or page.db.selection().lock.authority!=original.lock.authority:
		return false
	page.tab_to(2,selected[1])
	key(KEY_ENTER)
	if page.db.selection().lock!=original.lock:
		return false
	print("ROLLBACK ", original.lock.set)
	page.tab_to(2,selected[0])
	key(KEY_DELETE)
	key(KEY_ENTER)
	if page.db.data.catalog.has(selected[0]) or preload("res://sdk_run.gd").prepare(page.db,original).ok:
		return false
	page.tab_to(3)
	if film:
		await _picture("unavailable")
	print("UNAVAILABLE ",page.notice)
	if not install():
		return false
	# Re-enable the exact set. Playback depends on installed bytes, independent of selection.
	page.tab_to(3)
	key(KEY_ENTER)
	if not game.custom_run.watching:
		return false
	while game.custom_run.watching:
		if not game.custom_run.step(game.course):
			error=game.custom_run.message
			return false
		if game.course.clock()%240==0:
			await game.get_tree().process_frame
	print("REPLAY ",game.custom_run.message)
	if not game.custom_run.verified:
		return false
	game._title()
	game.home.hide()
	page.open(false,false)
	for h in page.db.data.catalog.keys():
		page.tab_to(2,h)
		key(KEY_DELETE)
		key(KEY_ENTER)
	game._title()
	print("REMOVED ",page.db.data.catalog.size()," remaining, ",page.db.data.history.size()," receipts")
	return page.db.data.catalog.is_empty() and page.db.data.history.size()==1 and not DirAccess.dir_exists_absolute("user://ultimate-v3") and not game.custom

func _comparison(tick: int):
	var before: String = game.course.kernel.digest()
	var original := [game.quality,game.reduced,game.enlarged,game.info.contrast,game.signals.contrast]
	for mode in ["high","performance","access"]:
		game.quality="high" if mode=="high" else "performance"
		game.reduced=mode=="access"
		game.enlarged=mode=="access"
		game.info.contrast=mode=="access"
		game.signals.contrast=mode=="access"
		game._show_state()
		await _picture("%s-%04d" % [mode,tick])
		if game.course.kernel.digest()!=before:
			error="rendering changed the operation"
	game.quality=original[0]
	game.reduced=original[1]
	game.enlarged=original[2]
	game.info.contrast=original[3]
	game.signals.contrast=original[4]
	game._show_state()
	print("SAME STATE ",tick," ",game.course.clock()," ",before)

func _picture(name: String, wait_frames := 3):
	for i in wait_frames:
		await RenderingServer.frame_post_draw
	var img: Image = game.get_viewport().get_texture().get_image()
	if not img or img.save_png("user://"+name+".png")!=OK:
		error="capture failed"

func benchmark() -> bool:
	var window: Window = game.get_window()
	var perf := kind=="bench"
	var resolution := Vector2i(1920,1080) if perf else Vector2i(2560,1440)
	window.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_size=resolution
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	game.info.get_parent().scale=Vector2.ONE*resolution.x/1920.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var rid := window.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	if not launch("quick"):
		return false
	game.quality="performance" if perf else "high"
	var warm_ticks := 0
	var warm_frames := 0
	var warm_max := 0
	var start := Time.get_ticks_usec()
	var last_warm := start
	var warm := 1000000 if kind=="sample" else 60000000
	while Time.get_ticks_usec()-start<warm:
		var due := mini(6,1+floori((Time.get_ticks_usec()-start)*60.0/1000000.0)-warm_ticks)
		for i in due:
			warm_ticks+=1
			if not advance(false):
				return false
		if due>0:
			game._show_state()
		await RenderingServer.frame_post_draw
		var sampled := Time.get_ticks_usec()
		warm_frames+=1
		warm_max=maxi(warm_max,sampled-last_warm)
		last_warm=sampled
	print("WARMUP ",warm_frames," ",last_warm-start," ",warm_max)
	var img: Image=window.get_texture().get_image()
	if not img:
		return false
	print("NATIVE ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",img.get_size()," ",game.quality," release=",OS.has_feature("release")," focused=",DisplayServer.window_is_focused())
	if img.get_size()!=resolution:
		error="unexpected framebuffer"
		return false
	img.save_png("user://benchmark.png")
	var data := FileAccess.open("user://frames.csv",FileAccess.WRITE)
	data.store_line("trial,tick,frame,elapsed_us,dt_us,simulation_us,presentation_us,render_cpu_ms,render_gpu_ms,draws,objects,vram_bytes,render_objects,primitives,commands")
	var trial := 0
	var minimum := 1800000000 if kind=="soak" else 0
	var elapsed := 0
	var last_bucket := 0
	var perf_start := 0
	var previous := 0
	var measured_start := 0
	var frames := 0
	while trial<3 or (kind=="soak" and trial<10) or elapsed<minimum:
		if trial==5 and kind=="soak":
			perf=true
			resolution=Vector2i(1920,1080)
			window.content_scale_size=resolution
			game.info.get_parent().scale=Vector2.ONE
			game.quality="performance"
			if not launch("quick"):
				return false
			var warm_perf := Time.get_ticks_usec()
			warm_frames=0
			warm_ticks=0
			warm_max=0
			last_warm=warm_perf
			while Time.get_ticks_usec()-warm_perf<60000000:
				var count := mini(6,1+floori((Time.get_ticks_usec()-warm_perf)*60.0/1000000.0)-warm_ticks)
				for i in count:
					warm_ticks+=1
					if not advance(false):
						return false
				if count>0:
					game._show_state()
				await RenderingServer.frame_post_draw
				var stamp := Time.get_ticks_usec()
				warm_frames+=1
				warm_max=maxi(warm_max,stamp-last_warm)
				last_warm=stamp
			print("WARMUP ",warm_frames," ",last_warm-warm_perf," ",warm_max)
			img=window.get_texture().get_image()
			if not img or img.get_size()!=resolution:
				error="performance framebuffer"
				return false
			img.save_png("user://performance.png")
			print("NATIVE ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",img.get_size()," ",game.quality," release=",OS.has_feature("release")," focused=",DisplayServer.window_is_focused())
			var resume := Time.get_ticks_usec()
			perf_start=resume-previous
			measured_start+=perf_start
			previous=resume
			print("PRESET_WARMUP_US ",perf_start)
		var mode := "quick" if (trial%5)%2==0 else "standard"
		if not launch(mode):
			return false
		game.quality="performance" if perf else "high"
		if not trial:
			await RenderingServer.frame_post_draw
			measured_start=Time.get_ticks_usec()
			previous=measured_start
		var tick_start := Time.get_ticks_usec()
		var commands := 0
		while not game.course.complete():
			var before := Time.get_ticks_usec()
			# Fixed 60 Hz input budget, no change to the kernel. Allow a held
			# render frame to catch up without skipping a single accepted command.
			var due := mini(6,1+floori((before-tick_start)*60.0/1000000.0)-commands)
			for i in due:
				if not advance(false):
					return false
				commands+=1
				if game.course.complete():
					break
			var middle := Time.get_ticks_usec()
			# Project once for an accepted update, as in _physics_process.
			# Continue measuring every draw between ticks, including idle frames.
			if due>0:
				game._show_state()
			var end := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			elapsed=now-measured_start
			frames+=1
			data.store_line("%d,%d,%d,%d,%d,%d,%d,%.5f,%.5f,%d,%d,%d,%d,%d,%d" % [trial,game.course.clock(),Engine.get_frames_drawn(),elapsed,now-previous,middle-before,end-middle,
				RenderingServer.viewport_get_measured_render_time_cpu(rid),RenderingServer.viewport_get_measured_render_time_gpu(rid),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.OBJECT_COUNT),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),commands])
			previous=now
			if elapsed-last_bucket>=60000000:
				data.flush()
				last_bucket=elapsed
				print("MINUTE ",elapsed," ",trial," ",game.course.clock()," ",frames)
			if kind=="sample" and elapsed>=3000000:
				data.close()
				return true
		if game.course.kernel.digest()!=ORACLES[mode] or game.course.state.terminal!="extracted":
			error="authority mismatch"
			return false
		print("TRIAL ",trial," ",mode," ",elapsed," ",game.course.kernel.digest())
		trial+=1
	data.close()
	print("ENDURANCE ",trial," ",elapsed," ",frames)
	return true
