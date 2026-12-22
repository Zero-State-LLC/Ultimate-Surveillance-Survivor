extends RefCounted
## R5-Trace · A12/A15. Opt-in local release instrumentation.
## The normal 003 scene remains active. Advance exactly one accepted step per draw.
const STATE := "afb8941077aba966420ccfdaff829fef24207ad422f4067270862eac72921d0e"
const EVENTS := "09444a05d3b84b8d3a23214261eb7ed0042829a423dd63646f697cf02819189e"
const PATH := [[-64,0,"cache"],[-64,64,"walk"],[0,64,"walk"],[0,0,"pulse"],[64,0,"walk"],
	[64,6,"disrupt"],[64,0,"walk"],[72,0,"daemon"],[128,0,"moderate"],[192,0,"exit"]]
const OUT := "user://civic-trace-"
var rows := []
var prior := 0
var frame_id := 0
var startup := []
var focus := []
var memory := []
var sightings := []
# Only the disposable release driver may request the costlier viewport timers.
var detail:=[]
var lean:=false
var span_us:=0
var started:=0
var phases:=["kernel","effects","audio","courier","notes","props","world","reserve","actors","impacts","crowd","layout","draw"]
var compilers:=[RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]


func decision(offer: Dictionary) -> String:
	if offer.pending=="branch":
		return "ghostStep" if "ghostStep" in offer.options else offer.options[0]
	if offer.pending=="specialization":
		return offer.options[0]
	for pick in ["vitality","heal","kineticCadence","quickRecovery"]:
		if pick in offer.options:
			return pick
	return offer.options.front()

func next_command(s: Dictionary, path: Array) -> Dictionary:
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	if s.build.pending:
		cmd.choiceId = decision(s.build)
	else:
		var p: Dictionary = s.player
		var goal: Array = path[0]
		var dx: int = goal[0]*256-p.x
		var dz: int = goal[1]*256-p.z
		if absi(dx)>16:
			cmd.moveX = signi(dx)*127
		elif absi(dz)>16:
			cmd.moveZ = signi(dz)*127
		elif goal[2]=="walk" or goal[2] in s.gates:
			path.pop_front()
		elif goal[2] in ["cache","pulse","disrupt"]:
			if s.contracts.core!=goal[2]:
				path.pop_front()
			elif goal[2]=="disrupt":
				cmd.interact = true
		if goal[2] in ["pulse","daemon","moderate"] and absi(dx)<512 and p.cooldownTicks<=1:
			for f in s.pulse.forecasts:
				if f.surface==p.surface and f.hitTick-s.tick==5:
					cmd.moveX = 0
					cmd.moveZ = -127 if p.z>0 else 127
					cmd.dodge = true
					break
		if goal[2]=="daemon" and s.get("daemon",{}).get("relayOpen",false):
			cmd.interact = true
	return cmd

func stamp(game, stage: String):
	startup.append([stage,Time.get_ticks_usec(),Engine.get_frames_drawn(),game.get_window().has_focus()])

func record(game, args: PackedStringArray) -> bool:
	if DisplayServer.get_name()=="headless" or not OS.has_feature("release"):return false
	if not Engine.get_version_info()["hash"].begins_with("ed1daf0bf"):return false
	if RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":return false
	if game.quality!=("high" if args.has("--high") else "performance"):return false
	if game.enlarged!=args.has("--large") or game.reduced!=args.has("--reduced"):return false
	var window: Window=game.get_window()
	var detached:=args.has("--offscreen")
	if detached:window.set_flag(Window.FLAG_NO_FOCUS,true)
	window.set_flag(Window.FLAG_BORDERLESS,true)
	var expected:=Vector2i(2560,1440) if game.quality=="high" else Vector2i(1920,1080)
	window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size=Vector2i(1920,1080)
	DisplayServer.window_set_size(expected)
	if detached:DisplayServer.window_set_position(Vector2i(-3200,-1650))
	game._detail=args.has("--detail")
	lean=args.has("--lean")
	if game._detail:RenderingServer.viewport_set_measure_render_time(game.get_viewport().get_viewport_rid(),true)
	stamp(game,"home")
	for i in 5:
		await RenderingServer.frame_post_draw
		stamp(game,"ready")
	var drawable:Vector2i=game.get_viewport().get_texture().get_image().get_size()
	print("CIVIC DISPLAY ",window.size," texture ",drawable," requested ",expected)
	if drawable!=expected:return false
	var start:=Time.get_ticks_msec()
	var pass_id:=0
	var warmed:=not args.has("--steady")
	var until:=start+(1800000 if args.has("--soak") else 0)
	while true:
		if FileAccess.file_exists(OUT+str(pass_id)+".json"):return false
		stamp(game,"reset_begin")
		if pass_id==0:
			game.home.hide()
			game.home.leave_corner(game.city._camera)
			game.info.show()
			game._open_picker("standard")
			game._show_state()
			await RenderingServer.frame_post_draw
			stamp(game,"picker")
			game.choosing=false
			game._launch()
		else:
			if not game.reset():return false
		# Never turn a benchmark into a score or a player record.
		game.journal.leave(game.course)
		game._show_state()
		await RenderingServer.frame_post_draw
		stamp(game,"start")
		if game.course.state.identity.rulesetVersion!="uss-rules-003" or game.operation!="standard":return false
		warmed=warmed or Time.get_ticks_msec()-start>=60000
		var ok:=await journey(game,pass_id,expected,detached,args.has("--opening"))
		if not ok:return false
		pass_id+=1
		if warmed and Time.get_ticks_msec()>=until and (not args.has("--repeat") or pass_id>=2):break
	print("PASS native Civic 003 ",pass_id," routes ",Time.get_ticks_msec()-start," ms")
	return true

func journey(game, pass_id:int, size:Vector2i, detached:bool, opening:bool) -> bool:
	var path:=PATH.duplicate(true)
	var observer:=preload("res://receipt.gd").new()
	var tape:=preload("res://tape.gd").new(true)
	if not observer.begin(game.course.state,game.run_date):return false
	game.course.accepted.connect(tape.append)
	var inputs:=HashingContext.new()
	var trace:=HashingContext.new()
	inputs.start(HashingContext.HASH_SHA256)
	trace.start(HashingContext.HASH_SHA256)
	rows.clear()
	detail.clear()
	focus.clear()
	memory.clear()
	sightings.clear()
	var view: Viewport=game.get_viewport()
	var window: Window=game.get_window()
	var gaps:=0
	var touched:={}
	var size_ok:=true
	var goal:=1100 if opening else 9832
	frame_id=Engine.get_frames_drawn()
	prior=Time.get_ticks_usec()
	started=prior
	for step in 11000:
		if game.leaving or game.gate.paused:
			print("CIVIC interrupted ",game.course.clock())
			return false
		if game.course.complete() or game.course.clock()>=goal:break
		var before: Dictionary=game.course.state
		var cmd:=next_command(before,path)
		inputs.update(JSON.stringify(cmd).to_utf8_buffer())
		var begin:=Time.get_ticks_usec()
		game._advance(cmd)
		if game.course.clock()==before.tick and cmd.choiceId==null:return false
		var after:=Time.get_ticks_usec()
		if game.course.events:
			trace.update(JSON.stringify(game.course.events).to_utf8_buffer())
		var now: Dictionary=game.course.state
		if not observer.observe(now,game.course.events):return false
		var seen:=Time.get_ticks_usec() if game._detail else 0
		game._show_state()
		var ready:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var end:=Time.get_ticks_usec()
		var drawn:=Engine.get_frames_drawn()
		if drawn!=frame_id+1:gaps+=1
		frame_id=drawn
		if focus.is_empty() or focus.back()[1]!=window.has_focus():focus.append([step,window.has_focus()])
		if lean:
			prior=end
			continue
		if game._detail:
			var mark:Array=[now.tick,begin,after,seen,ready,end]
			for field in phases:mark.append(game._timing.get(field,0))
			var rid:=view.get_viewport_rid()
			mark.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
			mark.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			for meter in compilers:mark.append(RenderingServer.get_rendering_info(meter))
			detail.append(mark)
		for e in now.pulse.enemies:
			if not touched.has(e.kind):
				touched[e.kind]=true
				sightings.append([now.tick,e.kind])
		if step%60==0:
			size_ok=size_ok and window.size==size
			memory.append([now.tick,end,OS.get_static_memory_usage(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		rows.append([now.tick,end-prior,after-begin,ready-after,end-ready,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			now.pulse.forecasts.size(),now.player.surface,now.build.pending!="",end])
		prior=end
	span_us=prior-started
	var digest: String=game.course.kernel.digest()
	var events:=trace.finish().hex_encode()
	game.course.accepted.disconnect(tape.append)
	var actual:Vector2i=view.get_texture().get_image().get_size()
	size_ok=size_ok and actual==size
	var accepted:=inputs.finish().hex_encode()
	var proof:=observer.finish(digest,opening)
	var tape_code:String=tape.encode()
	var ok:bool=game.course.clock()==goal and size_ok and gaps==0 and not tape_code.is_empty() and not proof.is_empty()
	ok=ok and accepted==("6666d00046f79716704ff72e99064ae6bfd134fe97f2997ef780f550711ecbb1" if opening else "2b9f74ecb504ffadbb004d01e00016c5ad7814fe8eac87362eda12054020b85d")
	ok=ok and proof.get("outcome")==("abandoned" if opening else "extracted") and proof.get("stateDigest")==digest and proof.get("durationTicks")==goal
	if opening:ok=ok and digest=="4eb34e474ec702ae99389bbc9f654cea4433979c29ebf1b248af1d73230a7ce8" and events=="55129faa8f7bb1a1996cd0a6fd3c65741414a09a6582e14309a32da35b715d05"
	else:ok=ok and game.course.state.terminal=="extracted" and digest==STATE and events==EVENTS
	var log:=FileAccess.open(OUT+str(pass_id)+".json",FileAccess.WRITE)
	if not log:return false
	log.store_string(JSON.stringify({"start":startup,"frames":rows,"lean":lean,"span_us":span_us,
		"probe":detail,"probe_phases":phases,"memory":memory,"focus":focus,"first":sightings,
		"gaps":gaps,"identity":game.course.state.identity,"terminal":game.course.state.terminal,"controls":accepted,"receipt":proof,"tape_sha256":tape_code.sha256_text(),
		"state":digest,"events":events,"preset":game.quality,"large":game.enlarged,"reduced":game.reduced,"width":size.x,"height":size.y,
		"resolution_ok":size_ok,"offscreen":detached,"release":OS.has_feature("release"),"pass":ok,"pass_id":pass_id,
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"version":Engine.get_version_info().string}))
	log.close()
	print("CIVIC TRACE ",pass_id," ",rows.size()," frames ",digest," ",events," gaps ",gaps)
	return ok
