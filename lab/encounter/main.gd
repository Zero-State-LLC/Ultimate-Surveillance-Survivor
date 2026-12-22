extends Node
## Isolated preview. U-05 / U-07 study. No saves, ranking or historical resources.
const Course := preload("res://route.gd")
const Districts := preload("res://city.gd")
const Info := preload("res://overlay.gd")
const Gate := preload("res://movement_input.gd")
const Cues := preload("res://spatial.gd")
const SEED := "20261212"
const Calendar := preload("res://calendar.gd")
const MODES := ["patrol","workshop","contracts","quick","standard","daily","tutorial"]
var utc := Callable(Calendar,"today")
var operation := ""
const Archive := preload("res://archive.gd")
const Awards := preload("res://awards.gd")
const Options := preload("res://options.gd")
const SESSION_WARNING := "Session only. Esc or gamepad B to leave."
var options := Options.new()
var show_ghost := true
var rumble := false
var pad_id := -1
var unsaved := false
var home := preload("res://home.gd").new()
var history := preload("res://history.gd").new()
var history_row := 0
const Kit := preload("res://sdk_kit.gd")
var content := preload("res://sdk_content.gd").new()
var custom_run := preload("res://sdk_run.gd").new()
var custom := {}
var playback := {}
var replay_banner := Label.new()
var temporary := false
var studio_ticket := ""
var studio_project := ""
var from_title := false
var explicit_seed := false
var earns_progress := false
var journal := preload("res://journal.gd").new()
var ghost := preload("res://ghost.gd").new()
var controls := preload("res://bindings.gd").new()
var lessons: RefCounted
var report_page := -1
var _report_held := false
var rehearsal := false
var copied := false
var run_seed := SEED
var run_date := ""
var scenery: Node3D
var installed := ""
var city := Districts.new()
var course := Course.new()
var gate := Gate.new()
var info := Info.new()
var exit_cursor := 0
var mix := [100,100,100]
var score := preload("res://score.gd").new()
var ambience := preload("res://ambience.gd").new()
var rain: Node3D
var quay: Node3D
var transit: Node3D
var watchworks: Node3D
var cues := Cues.new()
var large := preload("res://large.gd").new()
var impact := preload("res://impact.gd").new()
const HordeMesh := preload("res://horde_mesh.gd")
var horde := HordeMesh.new()
var projectiles := preload("res://projectile_mesh.gd").new()
var spectacle := preload("res://spectacle.gd").new()
var civic_rules := false
var density_rules := false
var enlarged := false
var captions := true
var reduced := false
var focused := true
var generation := 0
var dash := false
var acknowledge := false
var previous := Vector2i.ZERO
var steps := 0.0
var cycle := false
var vendors := {}
var _spare_car: Node3D
var _relief_car: Node3D
var _assembling := false
var _detail := false
var _timing := {}

var _staged_principals := {}
var _actor_meshes := {}
# One immutable kit for the title and all independently animated trams.
var _tram_kit := {}
var _actor_mats := {}
var quality := "performance"
var gamepad := false
var shooting := false
var network := false
var patrol := false
var workshop := false
var contracts := false
var decision := ""
var cursor := 0
var confirm := false
var pointer_confirm := false
var kit := 0
var difficulty := 1
var choosing := false
var launching := false
const LEVELS := ["assist","normal","hard"]
const KITS := Course.Kernel.Arsenal.LOADOUTS
var signals := preload("res://signals.gd").new()
var _retry := false
var _switch_mode := false
var leaving := false

func _ready():
	get_tree().auto_accept_quit = false
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var args := OS.get_cmdline_user_args()
	if args.has("--operations") and args.has("--seed"):
		var slot := args.find("--seed")+1
		if slot >= args.size() or not Course.World.Stream.valid_seed(args[slot]):
			push_error("Expected an unsigned decimal seed for Quick or Standard")
			get_tree().quit(2)
			return
		run_seed = args[slot]
		explicit_seed = true
	shooting = args.has("--cards") or args.has("--crossings")
	if shooting:
		# Keep fixed 1920x1080 capture framebuffer for deterministic --cards/--crossings stills.
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	contracts = args.has("--contracts") and not shooting
	workshop = not contracts and args.has("--workshop") and not shooting
	patrol = (contracts or workshop or args.has("--patrol")) and not shooting
	network = patrol or args.has("--network")
	civic_rules = args.has("--civic-seam") and not shooting
	density_rules = args.has("--density") and not shooting and not civic_rules
	var preferences: Dictionary = {} if shooting else Archive.new().load().get("preferences",{})
	if preferences.get("controls") is Dictionary:
		controls.restore(preferences.controls)
	info.controls = controls
	signals.bindings = controls
	large.controls = controls
	add_child(city)
	add_child(ghost)
	add_child(cues)
	add_child(score)
	add_child(ambience)
	add_child(impact)
	add_child(horde)
	add_child(projectiles)
	add_child(spectacle)
	_apply_settings(Options.checked(preferences.get("settings")))
	enlarged = enlarged or args.has("--large")
	reduced = reduced or args.has("--reduced")
	if args.has("--high"):
		quality = "high"
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(info)
	ui.add_child(signals)
	ui.add_child(large)
	ui.add_child(home)
	ui.add_child(history)
	ui.add_child(options)
	ui.add_child(content)
	ui.add_child(replay_banner)
	replay_banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	replay_banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	replay_banner.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	replay_banner.accessibility_live=AccessibilityServer.LIVE_POLITE
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color=Color("06141ff9")
	banner_style.border_color=Color("79ffda")
	banner_style.set_border_width_all(2)
	replay_banner.add_theme_stylebox_override("normal",banner_style)
	replay_banner.hide()
	content.launch.connect(_custom_picker)
	content.back.connect(_title)
	content.watch.connect(_watch)
	large.mouse_filter = Control.MOUSE_FILTER_IGNORE
	large.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	signals.hide()
	signals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not reset():
		return
	if (args.has("--operations") or args.has("--tutorial")) and not shooting:
		_open_picker("tutorial" if args.has("--tutorial") else "quick")
		_show_state()
	if args.size()==2 and args[0]=="--sdk-review" and args[1] in ["proof","cards","bench","soak","sample"] and OS.get_environment("USS_SDK_REVIEW")=="disposable-001":
		set_physics_process(false)
		await preload("res://sdk_accept.gd").new().run(self,args[1])
		return
	elif args.has("--sdk-test"):
		_playtest(args)
	elif args.has("--home") or (civic_rules and _title_flags(args)) or (args.is_empty() and not OS.has_feature("editor")):
		_title()
	print("READY Civic Pulse ", course.world.recipeDigest)
	if args.has("--civic-trace"):
		set_physics_process(false)
		set_process_input(false)
		var ok := false
		if civic_rules and home.visible and not shooting and OS.get_environment("USS_CIVIC_TRACE")=="disposable-001":
			ok = await preload("res://civic_trace.gd").new().record(self,args)
		await silence()
		get_tree().quit(0 if ok else 27)
		return
	if shooting:
		get_window().set_flag(Window.FLAG_NO_FOCUS,true)
		set_physics_process(false)
		if args.has("--crossings"):
			var index := args.find("--crossings")+1
			if index>=args.size() or not await preload("res://crossings.gd").new().record(self,args[index]):
				push_error("Missing or incomplete crossing capture")
				await silence()
				get_tree().quit(18)
				return
			print("CROSSINGS ",quality," ",course.kernel.digest())
			close_lab()
		elif args.find("--cards")+1<args.size():
			network = false
			if reset():
				_cards(args[args.find("--cards")+1])
		else:
			get_tree().quit(19)

func _title_flags(args: PackedStringArray) -> bool:
	for flag in args:
		if flag not in ["--civic-seam", "--high", "--large", "--reduced", "--density"]:
			return false
	return true

func _custom_picker(context: Dictionary, mode: String):
	custom=context.duplicate(true)
	playback={}
	temporary=false
	content.hide()
	home.hide()
	info.show()
	from_title=true
	_open_picker(mode)
	_show_state()

func _watch(prepared: Dictionary):
	playback=prepared
	custom=prepared.selection
	temporary=false
	content.hide()
	home.hide()
	info.show()
	var id: Dictionary=prepared.receipt.identity
	operation=id.mode
	run_seed=id.seed
	kit=KITS.find(id.loadout)
	difficulty=LEVELS.find(id.difficulty)
	contracts=true
	network=true
	patrol=true
	earns_progress=false
	reset()

func _studio_result(reason := ""):
	if not studio_ticket:
		return
	var response := {"project":studio_project,"ticks":course.clock(),"outcome":"started","recipe":course.world.recipeDigest}
	if reason:
		response.outcome="rejected"
		response.reason=reason
	elif custom_run.last:
		var r: Dictionary=custom_run.last.receipt
		response.merge({"outcome":r.outcome,"events":r.eventsDigest,"state":r.stateDigest,"ticks":r.durationTicks},true)
	Kit.Wire.write_file("user://studio-"+studio_ticket+".json",response)


func _playtest(args: PackedStringArray):
	_title()
	home.hide()
	content.open(enlarged,false)
	var index := args.find("--sdk-test")+1
	var seed_index := args.find("--seed")+1
	var mode_index := args.find("--mode")+1
	var seed := args[seed_index] if seed_index>0 and seed_index<args.size() else SEED
	var mode := args[mode_index] if mode_index>0 and mode_index<args.size() else "quick"
	if index>=args.size() or not Course.World.Stream.valid_seed(seed) or mode not in ["quick","standard"]:
		content.tell("Check the playtest file, mode and seed in Studio.")
		return
	var r := Kit.read(args[index])
	if not r.ok:
		content.tell(Kit.diagnostic(r))
		return
	var ticket_index := args.find("--studio-ticket")+1
	if ticket_index>0 and ticket_index<args.size() and Kit.Wire.matches(args[ticket_index],"[0-9a-f]{32}"):
		studio_ticket=args[ticket_index]
		studio_project=r.sha256
	var pool: Dictionary=content.db.data.get("catalog",{}).duplicate()
	pool[r.sha256]=r.project
	var selected := Kit.resolve(pool,[r.sha256])
	if not selected.ok:
		_studio_result(Kit.diagnostic(selected))
		content.tell(Kit.diagnostic(selected))
		return
	_custom_picker(selected,mode)
	temporary=true
	_selection.seed=seed
	_selection.kit=KITS.find("chorus")
	_selection.difficulty=0
	choosing=false
	_launch()
	if custom:
		print("STUDIO PLAYTEST ",mode," ",seed," ",custom.lock.set," ",course.world.recipeDigest)
		_studio_result()
		if args.has("--probe") and DisplayServer.get_name()=="headless":
			for i in 12:
				_advance({"moveX":127,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null})
			close_lab()

func _skin(slot: String) -> Dictionary:
	return custom.get("slots",{}).get(slot,{})

func _install_scenery():
	var key: String = course.world.recipeDigest+Kit.sha(_skin("city"))
	if installed == key:
		return
	installed = key
	if scenery:
		scenery.free()
	scenery = Node3D.new()
	add_child(scenery)
	rain = preload("res://rain.gd").new()
	scenery.add_child(rain)
	rain.install(course.world.recipe)
	quay = preload("res://quay.gd").new()
	scenery.add_child(quay)
	quay.install(course.world.recipe)
	transit = preload("res://transit.gd").new()
	scenery.add_child(transit)
	transit.install(course.world.recipe)
	var street := preload("res://street_detail.gd").new()
	scenery.add_child(street)
	street.install(course.world.recipe)
	var plaza := preload("res://plaza.gd").new()
	scenery.add_child(plaza)
	plaza.install(course.world.recipe)
	watchworks = preload("res://watchworks.gd").new()
	scenery.add_child(watchworks)
	watchworks.install(course.world.recipe)
	info.lenses = watchworks.lenses()
	if _skin("city"):
		var streets := preload("res://sdk_streets.gd").new()
		scenery.add_child(streets)
		streets.install(course.world.recipe,_skin("city"))

func reset(prefix = null) -> bool:
	var missed: bool = prefix != null and journal.has_missed_fight()
	custom_run.leave(course)
	journal.leave(course)
	lessons = null
	signals.book.clear()
	report_page = -1
	_report_held = false
	rehearsal = prefix != null
	copied = false
	exit_cursor = 0
	decision = ""
	generation += 1
	impact.reset()
	projectiles.reset()
	spectacle.reset()
	cues.reset()
	dash = false
	acknowledge = false
	gate = Gate.new()
	steps = 0
	cycle = false
	for model in vendors.values():
		_retire(model)
	vendors.clear()
	info.clear_feedback()
	signals.hide()
	confirm = false
	cursor = 0
	var admitted := false
	if rehearsal:
		course = prefix
		gate.pause()
		admitted = true
	elif operation=="tutorial":
		lessons = preload("res://lessons.gd").new()
		lessons.controls = controls
		admitted = course.operation("quick",SEED,"chorus","assist",false,civic_rules)
	elif playback:
		admitted = custom_run.replay(content.db,playback,course)
	elif custom:
		admitted = custom_run.start(content.db,custom,course,operation,run_seed,KITS[kit],LEVELS[difficulty],run_date,temporary)
	elif operation:
		admitted = course.operation(operation,run_seed,KITS[kit],LEVELS[difficulty],density_rules,civic_rules)
	elif contracts:
		admitted = course.extraction(SEED,KITS[kit],LEVELS[difficulty],density_rules)
	elif workshop:
		admitted = course.workshop(SEED,KITS[kit],LEVELS[difficulty],density_rules)
	elif patrol:
		admitted = course.patrol(SEED,KITS[kit],LEVELS[difficulty],density_rules)
	else:
		admitted = course.begin(SEED,network)
	if not admitted or not city.reset(course.world.recipe, generation):
		if temporary:
			_studio_result("The world failed validation for this seed.")
			studio_ticket=""
			close_lab()
			return false
		if custom:
			_title()
			home.hide()
			content.open(enlarged,gamepad)
			content.tell("Unavailable for this seed or replay. Check versions and validate in Studio.")
			return false
		push_error("Could not load encounter study")
		get_tree().quit(1)
		return false
	city._actor.bind_skin(_skin("player"))
	horde.bind_skin(_skin("enemy"))
	horde.reset(course.world.recipe)
	var aliases: Array = _skin("city").get("districts",[]).map(func(d):return d.name)
	info.district_names=aliases
	signals.district_names=aliases
	_install_scenery()
	if civic_rules and operation and not custom:
		_reserve_car()
		_prepare_principals()
		# City.reset creates a fresh Courier. Bind the stencil once to this
		# actual suit before play, retaining no active reveal or gameplay cue.
		city._actor.prepare_outline()
	signals.operation = operation
	info.operation=operation
	info.run_label = ""
	if operation:
		var key := run_date+" UTC" if operation=="daily" else "Seed "+run_seed
		info.run_label = "     /     "+operation.capitalize()+"     /     "+key
		if rehearsal:
			info.run_label = "     /     FIGHT PRACTICE     /     UNRANKED" if missed else "     /     COURT REHEARSAL     /     UNRANKED"
		elif lessons:
			info.run_label = "     /     FIELD TRAINING"
		elif custom:
			info.run_label = "   /   CUSTOM "+operation.to_upper()+"   /   "+key
		elif not shooting:
			journal.begin(course,run_date,earns_progress)
	info.layout = course.world.recipe
	previous = Vector2i(course.state.player.x,course.state.player.z)
	_show_state()
	return true

func _replay_status():
	replay_banner.visible=not playback.is_empty()
	if not playback:
		return
	var live := custom_run.watching
	var hold := live and gate.paused
	replay_banner.visible=hold or not live
	var status := ("Paused" if hold else "Replay") if live else custom_run.message.get_slice("   /   ",0)
	var hint := "Start" if gamepad else "Space"
	var action := ("  •  "+hint+("   Resume" if hold else "   Pause")) if live else ""
	replay_banner.text=status+action+("  •  B   Title" if gamepad else "  •  Home   Title")
	replay_banner.add_theme_font_size_override("font_size",38 if enlarged else 23)
	replay_banner.size=Vector2(1140,70) if enlarged else Vector2(758,48)
	replay_banner.position=Vector2(960-replay_banner.size.x*0.5,440 if hold or not live else 180)
	if hold or not live:
		info.hide()
		large.hide()
		signals.hide()
	else:
		info.show()

func _show_state() -> Dictionary:
	signals.replay=not playback.is_empty()
	info.custom=not custom.is_empty()
	city._actor.presentation(course.state,reduced)
	var p: Dictionary = course.state.player
	if _detail:_timing.courier=Time.get_ticks_usec()
	ghost.present(journal.positions if show_ghost and not custom else PackedVector3Array(),course.clock(),Vector3(p.x,p.y,p.z)/256.0,reduced)
	info.lesson = lessons.hint(course.state,gamepad) if lessons else ""
	if lessons and civic_rules and not gate.paused and not choosing and not course.complete() and course.clock()<100:
		var incoming:bool=course.state.pulse.forecasts.any(func(f):return f.kind=="interceptorDrone" and not f.get("spent",false))
		if incoming and not course.state.player.dodgeTicks and course.state.player.cooldownTicks<=1:
			info.lesson=controls.label("dodge",gamepad)+" · Dodge across the Drone line."
		else:
			info.lesson=info.lesson.get_slice("\n",0)
	info.record = journal.status(gamepad) if operation and not rehearsal else ""
	if custom:
		info.record = custom_run.message if not choosing else ""
		if not playback and (gate.paused or course.complete()):
			info.record += "   /   "+(("LB   Studio" if gamepad else "Home   Studio") if temporary else ("LB   Title" if gamepad else "Home   Title"))
	if not custom and operation and not lessons and course.complete() and journal.last and not gamepad and not rehearsal:
		info.record += "     /     "+("Copied" if copied else "F6   Copy summary")
	info.incident = {}
	if civic_rules and operation and not (shooting or custom or lessons or rehearsal or playback) and course.complete() and journal.last:
		var receipt: Dictionary = journal.last
		if receipt.get("identity")==course.state.identity and receipt.get("durationTicks")==course.clock() and receipt.get("outcome")==course.state.terminal:
			info.incident = journal.Receipt.incident(receipt)
	info.mix = mix
	var zones: Array = course.state.get("extraction",{}).get("routes",[])
	for i in zones.size():
		if zones[i].kind == course.state.extraction.active:
			exit_cursor = i
	info.exit_cursor = exit_cursor
	signals.exit_cursor = exit_cursor
	var hush: bool = gate.paused or choosing or _offered() or course.complete() or _front_visible()
	if _detail:_timing.notes=Time.get_ticks_usec()
	score.present(course.state,course.events,cues.muted or shooting,hush)
	if rain:
		rain.present(course.state,reduced)
	if quay:
		quay.present(course.state,reduced)
	if transit:
		transit.present(course.state,reduced)
	if _detail:_timing.props=Time.get_ticks_usec()
	watchworks.present(course.state,reduced,VIEW)
	if _detail:_timing.world=Time.get_ticks_usec()
	if not _front_visible():home.leave_corner(city._camera)
	var report := city.present(course.state,course.events,quality,VIEW)
	info.lure_at = city._actor.lure_ground()
	report.time_of_day = preload("res://evening.gd").present(city,course.state.tick,reduced)
	if _detail:_timing.reserve=Time.get_ticks_usec()
	# Share another cab only after demand. Shell and running gear enter the
	# tree in separate presentations. Neither exists in the simulation.
	if civic_rules and not custom and not is_instance_valid(_spare_car) and operation:
		if _assembling:_finish_relief()
		elif not is_instance_valid(_relief_car) and vendors.values().filter(func(actor):return actor is Correlator).size()==1:
			_relief_car=Correlator.new()
			_relief_car.hide()
			add_child(_relief_car)
			_relief_car.build(self,true)
			_assembling=true
	if _detail:_timing.actors=Time.get_ticks_usec()
	var present := {}
	for enemy in course.state.pulse.enemies:
		if not HordeMesh.is_mass_kind(enemy.kind):
			present[enemy.id] = true
	for id in vendors.keys():
		if not present.has(id):
			_retire(vendors[id])
			vendors.erase(id)
	for enemy in course.state.pulse.enemies:
		if HordeMesh.is_mass_kind(enemy.kind):
			continue
		if not vendors.has(enemy.id):
			if enemy.kind=="cableCarCorrelator" and is_instance_valid(_spare_car) and civic_rules and not custom:
				vendors[enemy.id] = _spare_car
				_spare_car = null
			elif enemy.kind=="cableCarCorrelator" and civic_rules and not custom and is_instance_valid(_relief_car):
				_finish_relief()
				vendors[enemy.id]=_relief_car
				_relief_car=null
			elif civic_rules and not custom and _staged_principals.has(enemy.kind):
				vendors[enemy.id]=_staged_principals[enemy.kind]
				_staged_principals.erase(enemy.kind)
			else:
				vendors[enemy.id] = _actor(enemy.kind)
				city._actor.mark_occluder(vendors[enemy.id])
		var model: Node3D = vendors[enemy.id]
		model.position = Vector3(enemy.x,enemy.y,enemy.z)/256.0
		var dx: int = course.state.player.x - enemy.x
		var dz: int = course.state.player.z - enemy.z
		model.rotation.y = atan2(dx,dz)
		if enemy.kind in ["improperSearchDaemon","algorithmicModerate"]:
			model.present(course.state,reduced)
		elif enemy.kind == "cableCarCorrelator":
			model.present(course.state,enemy,reduced)
		model.visible = enemy.hp > 0
	if _detail:_timing.impacts=Time.get_ticks_usec()
	impact.present(course.state,vendors,reduced,reduced)
	if _detail:_timing.crowd=Time.get_ticks_usec()
	horde.present(course.state, impact.hits(), reduced, info.contrast, quality, city._camera.position)
	projectiles.present(course.state, info.contrast)
	var district_idx := 0
	for di in course.world.recipe.districts.size():
		if course.world.recipe.districts[di].name == report.district:
			district_idx = di
			break
	spectacle.present(course.state, district_idx, quality, reduced, info.contrast)
	ambience.present(course.state,course.events,report.district,cues.muted or shooting,hush,reduced)
	if _detail:_timing.layout=Time.get_ticks_usec()
	info.reduced = reduced
	info.enlarged = enlarged or (choosing and _selection.has("row"))
	info.caption = cues.caption() if captions else ""
	info.captions = captions
	info.quality = quality
	signals.enlarged = enlarged
	signals.compact = course.state.has("contracts") and not lessons and not gate.paused
	info.set_view(course.state, info.district_names[district_idx] if info.district_names else report.district, gate.paused, cues.muted, gamepad)
	info.selection = _selection if choosing else {}
	info.cursor = cursor
	if network and not choosing and not _offered():
		signals.present(course.state,course.events,gamepad,gate.paused)

	if not gate.paused or choosing or course.complete(): report_page = -1
	info.reports = {}
	if civic_rules and gate.paused and network and not choosing and not course.complete():
		info.reports = {"kit":signals.kit_record(course.state),"id":report_page,"count":signals.book.count(),"rows":signals.report_page(report_page),
			"searching":course.state.pulse.enemies.filter(func(e):return e.get("mode")=="investigation" and e.hp>0).size()}
	large.visible = info.enlarged
	if large.visible:
		var text := {}
		if network and not choosing and not _offered():
			text = signals.captions()
		elif not network:
			text.target = info.guidance(course.state.contact.cameras.any(func(cam): return cam.contact))
		text.merge({"reports":info.reports,"lesson":info.lesson,"record":info.record,"incident":info.incident,"run_label":info.run_label,"mix":mix,"quality":quality,"reduced":reduced,"captions":captions})
		large.present(course.state,gate.paused,gamepad,info.selection,cursor,info.caption,text,cues.muted)

	if _detail:_timing.draw=Time.get_ticks_usec()
	_replay_status()
	if _front_visible():
		_title_view()
	return report

# Gameplay camera, encounter view v2 (docs/art/CIVIC_PULSE_LIGHTING.md).
# Same 29.5 m range, bearing (1,0,2) and 43° field of view as the frozen
# district presenter, lowered from 58° to 45° elevation. The city applies
# the offset before testing sightlines, avoiding two passes over every solid.
const VIEW := Vector3(9.328125,20.859375,18.65625)

# The presenter's sightline cutaway (lab/districts/city.gd present) for any
# eye: a visible solid whose grown bounds meet the segment from just above the
# feet to the eye drops to a kerb. lab/districts is frozen, so the rule cannot
# move onto the presenter; tests/art/detour.gd pins this copy to the
# presenter's own result on its own eye, so the two cannot drift apart. Reads
# the presenter's solids (no public accessor) and changes only their height.
static func cut_sightline(presenter, feet: Vector3, eye: Vector3) -> int:
	var cutaways := 0
	for node: MeshInstance3D in presenter._solids:
		if not node.visible:
			continue
		var shape: Vector3 = node.mesh.size
		var root_y: float = node.get_meta("ground")
		var bounds := AABB(Vector3(node.position.x-shape.x/2,root_y,node.position.z-shape.z/2),shape)
		var cut := bounds.grow(0.21).intersects_segment(feet+Vector3.UP*0.12,eye) != null
		cutaways += int(cut)
		node.scale.y = 0.038 if cut else 1.0
		node.position.y = root_y+shape.y*node.scale.y*0.5
	return cutaways

func _front_visible() -> bool:
	return home.visible or history.visible or options.visible or content.visible

func _title_view():
	info.hide()
	large.hide()
	signals.hide()
	score.present(course.state,[],cues.muted or shooting,true)
	if civic_rules:
		home.frame_corner(city._camera,city._actor,city._weather._weather,info.lenses.get("71",Vector3.ZERO))
		if not home._corner.has_node("LastCar"):
			var tram := Correlator.new()
			tram.name = "LastCar"
			home._corner.add_child(tram)
			tram.build(self)
			impact.prepare_surface()
			city._actor.mark_occluder(tram)
			tram.position = city._actor.position+Vector3(-4.90,0,-4.0)
			tram.rotation.y = 0.41
			tram._pose(0.29,0.87,0)
		return
	# Frame the courier against the far side of the crossing.
	var at := city._actor.position
	city._camera.position = at+Vector3(4.6,3.9,7)
	city._camera.look_at(at+Vector3(-3.1,1.4,1.7))

func _settings() -> Dictionary:
	return {"enlarged":enlarged,"reduced":reduced,"captions":captions,"quality":quality,
		"mix":mix.duplicate(),"contrast":info.contrast,"rumble":rumble,"ghost":show_ghost}

func _apply_settings(values: Dictionary):
	enlarged = values.enlarged
	reduced = values.reduced
	captions = values.captions
	quality = values.quality
	mix = values.mix.duplicate()
	info.contrast = values.contrast
	signals.contrast = values.contrast
	rumble = values.rumble
	if not rumble and pad_id in Input.get_connected_joypads():
		Input.stop_joy_vibration(pad_id)
	show_ghost = values.ghost
	_apply_mix()

func _apply_mix():
	cues.set_gains(mix[0]/100.0,mix[1]/100.0,mix[1]/100.0)
	score.set_level(linear_to_db(maxf(0.00001,mix[0]*mix[2]/10000.0)))
	ambience.set_gains(mix[0]/100.0,mix[1]/100.0)

func _title():
	if temporary:
		close_lab()
		return
	content.hide()
	if custom:
		run_seed=SEED
		kit=0
		difficulty=1
	custom={}
	playback={}
	temporary=false
	options.hide()
	history.hide()
	custom_run.leave(course)
	journal.leave(course)
	operation = ""
	choosing = false
	from_title = false
	launching = false
	network = false
	patrol = false
	workshop = false
	contracts = false
	_retry = false
	_switch_mode = false
	home.open({"receipts":[],"unlocks":{}} if shooting else Archive.new().load(),utc.call(),gamepad)
	if not reset():
		return
	print("HOME Residential Wedge")

func _front_input(event: InputEvent):
	gamepad = event is InputEventJoypadButton
	if content.visible:
		content.event_action(event)
		return
	if options.visible:
		match options.event_action(event):
			"changed":
				_apply_settings(options.values)
				unsaved = false
			"backup":
				var backed: Dictionary = journal.backup_profile()
				if backed.get("ok", false):
					options.set_notice("Profile backup saved")
				else:
					options.set_error("Could not back up profile.")
			"save":
				if not unsaved and not journal.save_preference("settings",_settings()):
					options.set_error(SESSION_WARNING,true)
					unsaved = true
					return
				options.hide()
				home.pad = gamepad
				home.show()
				home.queue_redraw()
		return
	if history.visible:
		var key: int = event.keycode if event is InputEventKey else -1
		var button: int = event.button_index if gamepad else -1
		var receipts: Array = home.profile.get("receipts",[])
		if event is InputEventMouseButton:
			var action := history.mouse_action(event,history_row,receipts.size())
			key = action.key
			history_row = action.index
		if key==KEY_ESCAPE or button==JOY_BUTTON_B:
			history.hide()
			home.pad = gamepad
			home.show()
			home.queue_redraw()
			return
		if key==KEY_UP or button==JOY_BUTTON_DPAD_UP:
			history_row = maxi(0,history_row-1)
		elif key==KEY_DOWN or button==JOY_BUTTON_DPAD_DOWN:
			history_row = mini(maxi(0,receipts.size()-1),history_row+1)
		elif (key==KEY_C or button==JOY_BUTTON_X) and history.summary and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			DisplayServer.clipboard_set(history.summary)
		history.present(receipts,history_row,gamepad,enlarged)
		return
	var action := home.event_action(event)
	if not action:
		return
	if action=="quit":
		close_lab()
		return
	home.hide()
	if action=="content":
		content.open(enlarged,gamepad)
	elif action=="settings":
		unsaved = false
		options.open(_settings(),gamepad)
	elif action=="history":
		history_row = 0
		history.present(home.profile.get("receipts",[]),0,gamepad,enlarged)
	else:
		info.show()
		from_title = true
		_open_picker(action)
		_show_state()

func _notification(what):
	# A crossing may still be awaiting draws inside _ready. It cannot
	# report success if its window closes before the receipt is complete.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and shooting and not leaving:
		leaving = true
		get_tree().quit(20)
		return
	if not is_node_ready() or leaving:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_lab()
	elif shooting:
		return
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if launching:
			launching = false
			choosing = true
		if choosing and _selection.has("row") and _selection.get("listening", false):
			_selection.listening = false
			_selection.notice = "Capture cancelled"
		focused = false
		if pad_id in Input.get_connected_joypads():
			Input.stop_joy_vibration(pad_id)
		_interrupt_play()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true

func _interrupt_play():
	if not course.complete():gate.pause()
	confirm = false
	pointer_confirm = false
	decision = ""
	dash = false
	cycle = false
	acknowledge = false
	_retry = false
	_switch_mode = false
	signals.hide()
	_show_state()

func _on_joy_connection_changed(device: int, connected: bool):
	if connected or pad_id < 0 or not gamepad or device != pad_id:
		return
	pad_id = -1
	if Input.get_connected_joypads().is_empty():
		gamepad = false
		if home.visible:
			home.pad = false
			home.queue_redraw()
		elif options.visible:
			options.set_pad(false)
		elif history.visible:
			history.present(home.profile.get("receipts",[]),history_row,false,enlarged)
	if shooting or leaving or _front_visible() or course.complete():
		return
	if launching:
		launching = false
		choosing = true
	if choosing:
		_show_state()
		return
	_interrupt_play()

func _exit_tree():
	_tram_kit.clear()
	_actor_meshes.clear()
	_actor_mats.clear()
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)
	custom_run.leave(course)
	journal.leave(course)

func _active_playbacks() -> Array[AudioStreamPlayback]:
	var active: Array[AudioStreamPlayback] = []
	for voice in score._voices + cues.players + cues._voices + ambience.voices():
		if voice.has_stream_playback():
			active.append(voice.get_stream_playback())
	return active

func _wait_audio_mix(count: int, draining: Array[AudioStreamPlayback] = [], max_msec := 2000):
	var mixes := 0
	var last_epoch := Time.get_ticks_usec() / 1000000.0 - AudioServer.get_time_since_last_mix()
	var deadline := Time.get_ticks_msec() + max_msec
	while is_inside_tree() and Time.get_ticks_msec() < deadline:
		var pending := draining.any(func(pb): return pb.get_reference_count() > 1)
		if mixes >= count and not pending:
			return
		OS.delay_msec(10)
		await get_tree().process_frame
		var epoch := Time.get_ticks_usec() / 1000000.0 - AudioServer.get_time_since_last_mix()
		if epoch - last_epoch > 0.004:
			mixes += 1
			last_epoch = epoch

func silence():
	if pad_id in Input.get_connected_joypads():
		Input.stop_joy_vibration(pad_id)
	custom_run.leave(course)
	if temporary:
		_studio_result()
	journal.leave(course)
	leaving = true
	set_physics_process(false)
	set_process_input(false)
	score.set_process(false)
	ambience.set_process(false)
	# Yield to the audio mixer thread so queued play commands run before stop(),
	# then confirm stopped playbacks are released before teardown.
	await get_tree().process_frame
	var draining := _active_playbacks()
	if not draining.is_empty():
		await _wait_audio_mix(1, [], 1500)
		draining = _active_playbacks()
	score.shutdown()
	ambience.shutdown()
	cues.shutdown()
	await _wait_audio_mix(2, draining, 2000)
	draining.clear()

func close_lab():
	if not leaving:
		await silence()
		get_tree().quit()

var _selection := {}

func _offered() -> bool:
	return course.state.has("build") and course.state.build.pending != ""

func _open_picker(mode: String):
	signals.hide()
	choosing = true
	_selection = {"kit":kit,"difficulty":difficulty,"seed":run_seed if operation!="daily" else SEED}
	_selection.loom = shooting or Awards.has_loom(Archive.new().load().get("unlocks",{}))
	_select_mode(mode)

func _select_mode(mode: String):
	_selection.mode = mode
	if custom:
		_selection.custom=true
		_selection.shortcut=_skin("city").districts[2].name if _skin("city") else "Civic Plaza"
	_selection.eligible = not custom and not shooting and (mode=="daily" or (not explicit_seed and mode in ["quick","standard"]))
	_selection.locked = _selection.eligible and not _selection.loom
	if _selection.locked and _selection.kit==KITS.find("arcLoom"):
		_selection.kit = 0
	_selection.workshop = mode=="workshop"
	_selection.contracts = mode=="contracts"
	if mode=="tutorial":
		_selection.kit = KITS.find("chorus")
		_selection.difficulty = 0
	elif mode=="daily":
		_selection.difficulty = 1
		_selection.date = utc.call()

func _launch():
	from_title = false
	earns_progress = _selection.eligible
	kit = _selection.kit
	difficulty = _selection.difficulty
	var mode: String = _selection.mode
	operation = mode if mode in ["quick","standard","daily","tutorial"] else ""
	contracts = _selection.contracts or operation!=""
	workshop = _selection.workshop
	run_date = utc.call()
	run_seed = Calendar.seed(run_date) if operation=="daily" else _selection.seed
	network = true
	patrol = true
	reset()

func _edit_bindings(event, key: int, button: int):
	gamepad = event is InputEventJoypadButton
	if _selection.listening:
		if key==KEY_ESCAPE or button==JOY_BUTTON_START:
			_selection.listening = false
			_selection.notice = ""
		elif controls.capture(controls.ACTIONS[_selection.row],event):
			_selection.listening = false
			_selection.erase("unsaved")
			_selection.notice = "Assigned"
		else:
			_selection.notice = "Unavailable. Try another key or gamepad button."
	elif key==KEY_ESCAPE or button==JOY_BUTTON_B:
		if custom or journal.save_preference("controls",controls.preferences()):
			_selection.erase("row")
			_selection.erase("unsaved")
		elif _selection.has("unsaved"):
			_selection.erase("row")
			_selection.erase("unsaved")
		else:
			_selection.notice = SESSION_WARNING
			_selection.unsaved = true
	elif key==KEY_UP or button==JOY_BUTTON_DPAD_UP:
		_selection.row = posmod(_selection.row-1,controls.ACTIONS.size())
	elif key==KEY_DOWN or button==JOY_BUTTON_DPAD_DOWN:
		_selection.row = (_selection.row+1)%controls.ACTIONS.size()
	elif key in [KEY_ENTER,KEY_KP_ENTER] or button==JOY_BUTTON_A:
		_selection.listening = true
		_selection.notice = "Press a gameplay key or button"
	elif key==KEY_DELETE or button==JOY_BUTTON_Y:
		controls.reset()
		_selection.erase("unsaved")
		_selection.notice = "Defaults restored"

func _menu(event) -> bool:
	var key: int = event.keycode if event is InputEventKey else -1
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	if event is InputEventMouseButton and choosing and not _selection.has("row"):
		if event.button_index != MOUSE_BUTTON_LEFT:
			return true
		key = Info.picker_key(_selection,event.position,enlarged)
		if KEY_1 <= key and key <= KEY_4:
			_selection.kit = key-KEY_1
			gamepad = false
			return true
	if _offered() and not gate.paused:
		var count: int = course.state.build.options.size()
		gamepad = event is InputEventJoypadButton
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT and not confirm:
				for i in count:
					if Info.offer_rect(i,enlarged).has_point(event.position):
						cursor = i
						confirm = true
						pointer_confirm = true
						break
			return true
		if key == KEY_ESCAPE or button == JOY_BUTTON_B or button == JOY_BUTTON_START:
			gate.pause()
			confirm = false
		elif key == KEY_DOWN or button == JOY_BUTTON_DPAD_DOWN:
			cursor = (cursor+1)%count
		elif key == KEY_UP or button == JOY_BUTTON_DPAD_UP:
			cursor = posmod(cursor-1,count)
		elif key in [KEY_ENTER,KEY_KP_ENTER] or button == JOY_BUTTON_A:
			confirm = true
		return true
	if not choosing:
		if key != KEY_P and button != JOY_BUTTON_RIGHT_STICK:
			return false
		_open_picker(operation if operation else ("contracts" if contracts else ("workshop" if workshop else "patrol")))
		if course.clock() and not course.complete():
			gate.pause()
		dash = false
		cycle = false
		acknowledge = false
		_retry = false
		_switch_mode = false
		signals.hide()
	elif _selection.has("row"):
		_edit_bindings(event,key,button)
		return true
	elif key==KEY_K or button==JOY_BUTTON_BACK:
		_selection.row = 0
		_selection.listening = false
		_selection.erase("unsaved")
		_selection.notice = "Reusing a key or button swaps the two actions."
	elif key==KEY_HOME or button==JOY_BUTTON_LEFT_SHOULDER:
		gamepad = event is InputEventJoypadButton
		_title()
	elif key == KEY_ESCAPE or button == JOY_BUTTON_B:
		choosing = false
		if from_title:
			gamepad = event is InputEventJoypadButton
			_title()
	elif key in [KEY_ENTER,KEY_KP_ENTER] or button == JOY_BUTTON_A:
		choosing = false
		launching = true
	elif key == KEY_TAB or button == JOY_BUTTON_X:
		if custom:
			_select_mode("quick" if _selection.mode=="standard" else "standard")
		else:
			_select_mode(MODES[(MODES.find(_selection.mode)+1)%MODES.size()])
	elif _selection.mode=="tutorial":
		return true
	elif key == KEY_G or button == JOY_BUTTON_Y:
		if _selection.mode in ["quick","standard"]:
			_selection.seed = str(randi())
	elif key == KEY_LEFT or button == JOY_BUTTON_DPAD_LEFT:
		_selection.kit = posmod(_selection.kit-1,3 if _selection.locked else KITS.size())
	elif key == KEY_RIGHT or button == JOY_BUTTON_DPAD_RIGHT:
		_selection.kit = (_selection.kit+1)%(3 if _selection.locked else KITS.size())
	elif _selection.mode=="daily":
		return true
	elif key == KEY_UP or button == JOY_BUTTON_DPAD_UP:
		_selection.difficulty = posmod(_selection.difficulty-1,3)
	elif key == KEY_DOWN or button == JOY_BUTTON_DPAD_DOWN:
		_selection.difficulty = (_selection.difficulty+1)%3
	gamepad = event is InputEventJoypadButton
	return true

func _access(event) -> bool:
	if not gate.paused or choosing or course.complete():
		return false
	var key: int = event.keycode if event is InputEventKey else -1
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	var channel := [KEY_1,KEY_2,KEY_3].find(key)
	if button >= 0:
		channel = [JOY_BUTTON_X,JOY_BUTTON_A,JOY_BUTTON_RIGHT_SHOULDER].find(button)
	if channel >= 0:
		mix[channel] = (mix[channel]+100)%125
		_apply_mix()
	elif key == KEY_T or button == JOY_BUTTON_DPAD_UP:
		enlarged = not enlarged
	elif key == KEY_F or button == JOY_BUTTON_DPAD_DOWN:
		reduced = not reduced
	elif key == KEY_C or button == JOY_BUTTON_DPAD_LEFT:
		captions = not captions
	elif key == KEY_H or button == JOY_BUTTON_DPAD_RIGHT:
		quality = "performance" if quality == "high" else "high"
	else:
		return false
	gamepad = event is InputEventJoypadButton
	return true

func _report_input(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT and event.axis_value<0.25:
		_report_held = false
	if not civic_rules or not gate.paused or not network or course.complete() or choosing or playback or _front_visible():
		return false
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT and event.axis_value>0.7:
		if _report_held: return true
		_report_held = true
		gamepad = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F4 and not event.alt_pressed:
		gamepad = false
	else:
		return false
	report_page = report_page+1 if report_page+1<maxi(1,signals.book.count()) else -1
	_show_state()
	return true

func _input(event):
	if shooting or leaving or not focused:
		return
	if _report_input(event): return
	if home.visible and event is InputEventMouseMotion:
		home.event_action(event)
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadButton:
		pad_id = event.device
	if home.visible or history.visible or options.visible or content.visible:
		_front_input(event)
		return
	if playback:
		gamepad = event is InputEventJoypadButton
		if (event is InputEventKey and event.keycode in [KEY_HOME,KEY_ESCAPE]) or (event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_LEFT_SHOULDER]):
			_title()
		elif custom_run.watching and ((event is InputEventKey and event.keycode==KEY_SPACE) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START)):
			gate.paused=not gate.paused
			_show_state()
		return
	if not choosing and (gate.paused or course.complete()) and ((event is InputEventKey and event.keycode==KEY_HOME) or (custom and event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_SHOULDER)):
		gamepad = event is InputEventJoypadButton
		_title()
		return
	if launching or _access(event) or _menu(event):
		decision = ""
		return
	if not custom and operation and not lessons and not rehearsal and (gate.paused or course.complete()):
		if course.complete() and journal.has_missed_fight() and ((event is InputEventKey and event.keycode==KEY_F5) \
				or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X)):
			gamepad = event is InputEventJoypadButton
			journal.rehearse(true)
			return
		if (event is InputEventKey and event.keycode==KEY_J) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_STICK):
			gamepad = event is InputEventJoypadButton
			journal.rehearse()
			return
		if event is InputEventKey and event.keycode==KEY_F6 and course.complete() and journal.last:
			var summary := journal.Receipt.share(journal.last)
			if summary and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
				DisplayServer.clipboard_set(summary)
				gamepad = false
				copied = true
			return
	var action := controls.action_for(event)
	if action and not gate.paused and not course.complete():
		gamepad = event is InputEventJoypadButton
		if action=="exit" and contracts and course.state.extraction.routes:
			if not course.state.extraction.active and course.state.contracts.sideState!="active":
				exit_cursor = (exit_cursor+1)%course.state.extraction.routes.size()
		elif contracts and action in ["accept","decline"] and course.state.contracts.sideState=="available" and course.state.contracts.side:
			if not _offered() and signals.confirm_offer(course.state,action=="accept"):
				decision = action
		elif action=="dodge":
			dash = true
		elif action=="target":
			cycle = true
		elif action=="exit" and gamepad and course.clock()==0:
			_switch_mode = true
		return
	if event is InputEventKey:
		gamepad = false
		match event.keycode:
			KEY_Q:
				if gate.paused or course.complete():
					close_lab()
			KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER: acknowledge = true
			KEY_R: _retry = true
			KEY_N: _switch_mode = true
			KEY_M: cues.toggle()
	elif event is InputEventMouseButton:
		gamepad = false
		match event.button_index:
			MOUSE_BUTTON_LEFT: cycle = true
			MOUSE_BUTTON_RIGHT: dash = true
	elif event is InputEventJoypadButton:
		gamepad = true
		match event.button_index:
			JOY_BUTTON_START: acknowledge = true
			JOY_BUTTON_Y: _retry = true
			JOY_BUTTON_LEFT_SHOULDER: _switch_mode = true
			JOY_BUTTON_BACK: cues.toggle()
			JOY_BUTTON_B:
				if gate.paused or course.complete():
					close_lab()

func _axes() -> Vector2i:
	var axes := controls.axes()
	if axes!=Vector2i.ZERO:
		gamepad = false
		return axes
	for id in Input.get_connected_joypads():
		axes = controls.axes(id,confirm)
		if axes!=Vector2i.ZERO:
			pad_id = id
			gamepad = true
			return axes
	return Vector2i.ZERO

func _held(action: String) -> bool:
	if controls.held(action):
		return true
	for id in Input.get_connected_joypads():
		if controls.held(action,id,confirm):
			return true
	return false


func _physics_process(_delta):
	if shooting or not focused or home.visible or history.visible or options.visible or content.visible:
		return
	if playback:
		if custom_run.watching and not gate.paused:
			var before := course.state
			custom_run.step(course)
			_review_feedback(before)
			_show_state()
		return
	if launching:
		launching = false
		_launch()
		return
	if choosing:
		if _selection.mode=="daily":
			_selection.date = utc.call()
		_show_state()
		return
	if custom:
		_switch_mode=false
	if not custom and not _switch_mode and not _retry:
		var prefix: Variant = journal.poll()
		if prefix:
			reset(prefix)
			return
	var axes := _axes()
	if _switch_mode:
		_switch_mode = false
		if gate.paused or course.clock() == 0 or course.complete():
			operation = ""
			contracts = false
			workshop = false
			patrol = false
			network = not network
			_retry = false
			reset()
			return
	if _retry:
		_retry = false
		if not reset():
			return
	if acknowledge and not gate.paused and not course.complete():
		gate.pause()
		acknowledge = false
	# Pause admission needs held levels. Gameplay consumes the non-echo press
	# events directly so taps on adjacent ticks each produce a single command.
	var held_dash := dash or _held("dodge") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	# Only a fresh, targeted card press may stand in for confirm. A held
	# targeting click must still block both pre- and post-choice admission.
	var held_cycle := cycle or _held("target") or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not (confirm and pointer_confirm))
	pointer_confirm = false
	var interact := network and _held("interact")
	var choice = null
	if (workshop or contracts) and not gate.paused and not confirm and (Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)):
		held_dash = true
	if _offered() and not gate.paused:
		if confirm:
			choice = course.state.build.options[cursor]

	confirm = false
	var sample := gate.sample({"moveX":axes.x,"moveZ":axes.y,"dodge":held_dash,
		"targetCycle":held_cycle,"interact":interact,"choiceId":choice},focused,acknowledge)
	if not sample.is_empty() and not course.complete():
		sample.dodge = dash and choice == null
		sample.targetCycle = cycle and choice == null
		_advance(sample)
	decision = ""
	cycle = false
	acknowledge = false
	dash = false
	_show_state()

func _feedback(before: Dictionary, after: Dictionary, devices: Array) -> Vector3:
	if not rumble or not gamepad or shooting or pad_id not in devices:
		return Vector3.ZERO
	if after.pulse.hp < before.pulse.hp:
		return Vector3(0.24,0.46,0.12)
	if after.player.dodgeTicks and not before.player.dodgeTicks:
		return Vector3(0.28,0.0,0.06)
	return Vector3.ZERO

func _advance(command: Dictionary):
	var before := course.state
	if not course.move(command,decision):
		return
	if _detail:_timing.kernel=Time.get_ticks_usec()
	if civic_rules and network: signals.listen(course.clock(),course.events,course.state)
	if lessons:
		lessons.observe(course.state,course.events)
	info.consume(course.events,before)
	if rumble and gamepad:
		var vibration := _feedback(before,course.state,Input.get_connected_joypads())
		if vibration.z > 0:
			Input.start_joy_vibration(pad_id,vibration.x,vibration.y,vibration.z)
	for event in course.events:
		match event.eventType:
			"choiceOffered":
				gate.offer(course.state.build.options)
				signals.present(course.state,course.events,gamepad,true)
				cursor = 0
				signals.hide()
	city._actor.consume(course.events)
	horde.consume(course.events)
	for model in vendors.values():
		if model.has_method("consume"):
			model.consume(course.events)
	if _detail:_timing.effects=Time.get_ticks_usec()
	impact.consume(before,course.state,course.events)
	spectacle.consume(course.state,course.events)
	if _detail:_timing.audio=Time.get_ticks_usec()
	cues.present(before,course.state,course.events)
	if before.tick == course.clock():
		return
	var p: Dictionary = course.state.player
	if p.dodgeTicks == 18:
		cues.cue("dash",-10)
	var point := Vector2i(p.x,p.z)
	if not p.dodgeTicks:
		steps += Vector2(point-previous).length()
		if steps > 366.0:
			steps = fmod(steps,366.0)
			cues.cue("step",-18)
	previous = point

func _review_feedback(before: Dictionary):
	city._actor.consume(course.events)
	horde.consume(course.events)
	for model in vendors.values():
		if model.has_method("consume"):
			model.consume(course.events)
	impact.consume(before,course.state,course.events)
	spectacle.consume(course.state,course.events)
	info.consume(course.events,before)
	# Fast-forward still retires and projects captions, without playing a burst of sound.
	var silent := cues.muted
	cues.muted = true
	cues.present(before,course.state,course.events)
	cues.muted = silent

func _cards(folder: String):
	await _picture(folder,0)
	for frame in range(1,151):
		var axis := Vector2i.LEFT if frame <= 13 else (Vector2i.UP if frame <= 82 else Vector2i.DOWN)
		_advance({"moveX":axis.x*127,"moveZ":axis.y*127,"dodge":frame==83,
			"interact":false,"targetCycle":false,"choiceId":null})
		if frame in [20,82,150]:
			await _picture(folder,frame)
			print("CARD ",course.clock()," ",course.state.contact.exposure," ",course.kernel.digest())
	# Second route accepts damage, holds through Observed and recovers at home.
	if not reset():
		return
	for frame in range(1,292):
		var z := -127 if frame > 65 and frame <= 121 else (127 if frame > 215 and frame <= 233 else 0)
		_advance({"moveX":0,"moveZ":z,"dodge":frame==216,
			"interact":false,"targetCycle":frame==1,"choiceId":null})
		if frame in [65,205,289,291]:
			await _picture(folder,frame)
			print("RECOVERY ",course.clock()," ",course.state.contact.exposure," ",course.kernel.digest())
	if course.state.terminal != "clear" or course.state.contact.exposure != 199:
		push_error("Unexpected recovery outcome")
		get_tree().quit(4)
		return
	network = true
	if not reset():
		return
	for frame in range(1,584):
		_advance({"moveX":-127 if frame <= 107 else 0,
			"moveZ":-127 if frame > 107 and frame <= 294 else 0,
			"dodge":false,"interact":frame > 294 and frame <= 354 or frame in [535,559,583],
			"targetCycle":frame in [535,559,583],"choiceId":null})
		if frame in [333,355,583]:
			await _picture(folder,frame)
			print("NETWORK ",course.clock()," ",course.state.contact.exposure," ",course.kernel.digest())
	if course.state.nodes.destroyedCameras != 1 or course.state.contact.recoveryFloor != 50:
		push_error("Unexpected network outcome")
		get_tree().quit(5)
		return
	patrol = true
	kit = 3
	if not reset():
		return
	await _picture(folder,600)
	for frame in range(1,91):
		_advance({"moveX":0,"moveZ":0,"dodge":frame==35,"interact":false,
			"targetCycle":frame==1,"choiceId":null})
		if frame in [8,23,50,90]:
			await _picture(folder,600+frame)
			print("PATROL ",course.clock()," ",course.kernel.digest())
	if course.clock() != 90:
		get_tree().quit(6)
		return
	workshop = true
	kit = 1
	difficulty = 0
	if not reset():
		return
	_selection = {"kit":kit,"difficulty":difficulty,"workshop":workshop,"contracts":contracts}
	choosing = true
	signals.hide()
	await _picture(folder,700)
	choosing = false
	var input := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":true,"choiceId":null}
	for frame in range(1,401):
		_advance(input)
		input.targetCycle = false
		if _offered():
			break
	if not _offered() or course.state.build.pending != "branch":
		get_tree().quit(7)
		return
	var stopped := course.clock()
	await _picture(folder,701)
	input.choiceId = "ghostStep"
	_advance(input)
	if course.clock()!=stopped or course.state.build.branch!="ghostStep":
		get_tree().quit(8)
		return
	input.choiceId = null
	input.moveZ = -127
	for frame in range(1,17):
		input.dodge = frame==1
		_advance(input)
	await _picture(folder,702)
	print("WORKSHOP ",stopped," ",course.clock()," ",course.kernel.digest())
	await _review(folder)
	workshop = false
	contracts = true
	enlarged = false
	reduced = false
	if not reset():
		return
	await _picture(folder,1400)
	for tick in range(1,181):
		decision = "accept" if tick == 1 else ""
		_advance({"moveX":127 if tick<=106 else 0,"moveZ":0,"dodge":false,
			"interact":false,"targetCycle":false,"choiceId":null})
	if course.state.contracts.hold <= 0 or course.state.contracts.remaining != 1020:
		get_tree().quit(11)
		return
	await _picture(folder,1401)
	enlarged = true
	await _picture(folder,1402)
	enlarged = false
	if not reset():
		return
	var witness := preload("res://ghost_review.gd").new()
	witness.begin(course)
	var best_identity: Dictionary = course.state.identity.duplicate()
	var tour := preload("res://tour.gd").new()
	while course.clock() < 8460:
		var before := course.state
		if not tour.advance(course):
			get_tree().quit(12)
			return
		_review_feedback(before)
		if before.tick != course.clock() and course.clock() in [7330,7640,7720,7740,8180,8460]:
			await _picture(folder,course.clock())
			if course.clock()==7740:
				enlarged = true
				await _picture(folder,17740)
				enlarged = false
			print("DAEMON ",course.clock()," ",course.kernel.digest())
	if "daemon" not in course.state.gates:
		get_tree().quit(13)
		return
	await _court_cards(folder)
	if not await _exit_cards(folder):
		push_error("Incomplete extraction review")
		get_tree().quit(17)
		return
	var trace := witness.finish(course)
	if trace.size()!=12165:
		get_tree().quit(23)
		return
	if not await preload("res://district_review.gd").new().record(self,folder):
		push_error("Incomplete district windows")
		get_tree().quit(16)
		return
	gate.pause()
	await _picture(folder,1610)
	enlarged = true
	gamepad = true
	await _picture(folder,1611)
	gamepad = false
	var comparison := preload("res://detour.gd").new()
	var reference := ""
	for preset in ["performance","high"]:
		quality = preset
		if not await comparison.record(self,folder):
			get_tree().quit(21)
			return
		var digest := course.kernel.digest()
		if reference and reference!=digest:
			get_tree().quit(22)
			return
		reference = digest
		print("COVER ",preset," ",digest)
	enlarged = false
	_open_picker("quick")
	await _picture(folder,1720)
	_select_mode("daily")
	enlarged = true
	gamepad = true
	await _picture(folder,1721)
	enlarged = false
	choosing = false
	_launch()
	await _picture(folder,1722)
	gamepad = false
	_select_mode("tutorial")
	_launch()
	await _picture(folder,1730)
	for tick in 68:
		_advance({"moveX":0,"moveZ":-127 if tick<54 else 127,"dodge":tick==54,
			"targetCycle":false,"interact":false,"choiceId":null})
		if tick==45:
			await _picture(folder,1731)
	enlarged = true
	gamepad = true
	await _picture(folder,1732)
	enlarged = false
	_open_picker("standard")
	_selection.kit = KITS.find(best_identity.loadout)
	_selection.difficulty = LEVELS.find(best_identity.difficulty)
	_selection.seed = best_identity.seed
	_selection.row = 4
	_selection.listening = true
	_selection.notice = "Press a gameplay key or button"
	await _picture(folder,1733)
	choosing = false
	_launch()
	if course.state.identity!=best_identity:
		get_tree().quit(24)
		return
	journal.positions = trace
	for tick in 88:
		_advance({"moveX":0,"moveZ":127,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null})
	await _picture(folder,1734)
	if not ghost.visible:
		get_tree().quit(25)
		return
	_title()
	await _picture(folder,1740)
	home.hide()
	options.open(_settings(),true)
	await _picture(folder,1741)
	close_lab()

func _exit_cards(folder: String) -> bool:
	var tape := preload("res://departure.gd").new()
	var frames := 0
	while course.clock()<12200 and not course.complete():
		var before := course.state
		if not tape.sidestep(course):
			return false
		_review_feedback(before)
		var tick := course.clock()
		if tick in [11850,11902,12031,12097,12164]:
			await _picture(folder,tick)
			print("EXIT ",tick," ",course.kernel.digest())
		if tick>=12030 and tick<12102 and tick%3==0:
			_show_state()
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			if image.save_jpg(folder.path_join("escape-%04d.jpg" % frames),0.92)!=OK:
				return false
			frames += 1
	return frames==24 and course.clock()==12164 and course.state.terminal=="extracted" and course.state.pulse.hp==54


func _court_cards(folder: String):
	var appeal := preload("res://appeal.gd").new()
	var start := 0
	var captures := {}
	while course.clock()<14000 and not course.complete():
		var before := course.state
		if not appeal.advance(course):
			break
		_review_feedback(before)
		var boss: Dictionary = course.state.moderate
		var tick := course.clock()
		if boss.status == "waiting":
			continue
		if not start:
			start = tick
		var elapsed := tick-start
		if elapsed < 90 and elapsed%3 == 0:
			_show_state()
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img.save_jpg(folder.path_join("court-%04d.jpg" % elapsed),0.92) != OK:
				get_tree().quit(14)
				return
		var card := 0
		if elapsed == 30:
			card = 1501
		elif boss.nextPolicy == "liberties":
			card = 1502
		elif boss.policy == "liberties" and boss.forecast:
			card = 1503
		elif boss.phase == 3 and boss.forecast and tick < boss.vulnerableUntil:
			card = 1504
		elif boss.status == "defeated":
			card = 1505
		if card and not captures.has(card):
			captures[card] = tick
			await _picture(folder,card)
			print("COURT ",card," ",tick," ",course.kernel.digest())
		if boss.status == "defeated":
			break
	if captures.size()!=5:
		push_error("Incomplete Court review "+str(captures))
		get_tree().quit(15)


func _review(folder: String):
	# Compare the same command tape with only presentation toggles changed.
	var reference := {}
	for variant in 3:
		quality = "performance" if variant == 0 else "high"
		enlarged = variant == 2
		reduced = enlarged
		if not reset():
			return
		for frame in range(1,161):
			_advance({"moveX":0,"moveZ":0,"dodge":false,"interact":false,
				"targetCycle":frame==1,"choiceId":null})
			if frame in [8,20,130]:
				var key := 800 + variant*200 + frame
				var digest := course.kernel.digest()
				if variant == 0:
					reference[frame] = digest
				await _picture(folder,key)
				if digest != reference[frame] or digest != course.kernel.digest():
					push_error("Presentation changed the replay")
					get_tree().quit(9)
					return
				print("PRESET ",key," ",quality," ",enlarged," ",digest)
			if variant == 1 and frame <= 120 and frame%3 == 0:
				_show_state()
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				if img.save_jpg(folder.path_join("motion-%04d.jpg" % frame),0.92) != OK:
					get_tree().quit(10)
					return
			if _offered():
				break

func _picture(folder: String, frame: int):
	for i in 9:
		_show_state()
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(folder.path_join("stop-%04d.png" % frame))
	if err:
		push_error("Capture failed")
		get_tree().quit(3)

func _cached_mat(key: String, color: Color, unshaded: bool, metallic := 0.0, roughness := 1.0) -> StandardMaterial3D:
	if not _actor_mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.metallic = metallic
		mat.roughness = roughness
		if unshaded:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_actor_mats[key] = mat
	return _actor_mats[key]

# Hero/boss individual Node3D silhouettes (mass fodder renders via HordeMesh MultiMesh + VAT).
# Reserve one initialized model for the first actual reinforcement. A spare
# has no simulation id and cannot take part in effects, tracking or occlusion.
func _reserve_car() -> Node3D:
	if not is_instance_valid(_spare_car):
		_spare_car = _actor("cableCarCorrelator")
		_spare_car.hide()
		city._actor.mark_occluder(_spare_car)
	return _spare_car

# The first Bell and Court materials used to compile inside their opening
# warnings. Each prepared principal is consumed once, never replayed with
# old phase, hit or pose state. A reset retains only unused instances.
func _prepare_principals():
	for kind in ["improperSearchDaemon","algorithmicModerate"]:
		if _staged_principals.has(kind):continue
		var standby := _actor(kind)
		standby.hide()
		city._actor.mark_occluder(standby)
		_staged_principals[kind]=standby

func _finish_relief():
	if _assembling:
		_relief_car.running_gear(self)
		city._actor.mark_occluder(_relief_car)
		_assembling=false

func _retire(model: Node3D):
	if model is Correlator and civic_rules and not custom and not is_instance_valid(_spare_car):
		model.park()
		_spare_car = model
	elif model is Correlator and civic_rules and not custom and not is_instance_valid(_relief_car):
		model.park()
		_relief_car = model
	else:
		model.free()

func _actor(kind: String) -> Node3D:
	if kind == "algorithmicModerate":
		var scales := preload("res://moderate_view.gd").new()
		add_child(scales)
		scales.bind_skin(_skin("boss"))
		return scales
	if kind == "improperSearchDaemon":
		var bell := preload("res://daemon_view.gd").new()
		add_child(bell)
		return bell
	var body := Correlator.new()
	add_child(body)
	body.build(self)
	return body

# R4 Cable-Car. Only the presenter moves the model's root. The accepted charge
# names its own start and end, so turning the player cannot steer the visual lane.
class Correlator extends Node3D:
	const ROLE := preload("res://roles.gd")
	const WINDUP := float(ROLE.PROFILES.cableCarCorrelator.windup)
	const HIP := 0.82
	const STEP := 1.78
	var cab := Node3D.new()
	var bell:Node3D
	var grille:MeshInstance3D
	var thighs: Array[MeshInstance3D] = []
	var shins: Array[MeshInstance3D] = []
	var pivots: Array[Node3D] = []
	var boots: Array[Node3D] = []
	var previous := Vector3.ZERO
	var last_tick := -1
	var walked := 0.0
	var travel := false
	var fittings:Dictionary

	func park():
		hide()
		transform = Transform3D.IDENTITY
		last_tick = -1
		previous = Vector3.ZERO
		walked = 0.0
		travel = false
		grille.hide()
		_pose(0.0,0.0,0.0)

	func _round(parent: Node3D, p: Vector3, length: float, lower: float, upper: float, paint: Material) -> MeshInstance3D:
		var key:=[length,lower,upper,paint]
		if not fittings.has(key):
			var shape:=CylinderMesh.new()
			shape.height=length
			shape.top_radius=upper
			shape.bottom_radius=lower
			shape.radial_segments=10
			shape.rings=0
			shape.material=paint
			fittings[key]=shape
		var mesh:Mesh=fittings[key]
		var part := MeshInstance3D.new()
		parent.add_child(part)
		part.mesh = mesh
		part.position = p
		return part

	func build(host,shell_only:=false):
		fittings=host._tram_kit
		add_child(cab)
		var surfaces:Array=host._tram_kit.get("cab",[])
		if surfaces.is_empty():
			_bake_cab(host,surfaces)
			host._tram_kit["cab"]=surfaces
		for surface in surfaces:
			var shell:=MeshInstance3D.new()
			shell.mesh=surface[0]
			shell.material_override=surface[1]
			cab.add_child(shell)
		if not shell_only:running_gear(host)

	func running_gear(host):
		var ink:=Color("141a22")
		var steel:=Color("4b5b65")
		var brass:=Color("b28a4b")
		var trim:Material=host._actor_mats["car-rim"]
		var hub:Material=host._actor_mats["car-pivot"]
		# A moving brass edge opens below the lamp only on commitment.
		# One extra instance shares the fixed lamp paint and box surface.
		grille=host._block(cab,Vector3(0,-0.10,1.056),Vector3(1.17,0.090,0.096),brass)
		grille.name="ChargeGrille"
		grille.material_override=host._actor_mats["car-lamp"]
		grille.hide()
		bell=Node3D.new()
		cab.add_child(bell)
		bell.position = Vector3(0,1.169,0.648)
		_round(bell,Vector3(0,-0.11,0),0.23,0.157,0.087,trim)
		_round(bell,Vector3(0,-0.221,0),0.058,0.185,0.185,trim)
		_round(bell,Vector3(0,0.015,0),0.056,0.047,0.047,hub)
		for side in [-1.0,1.0]:
			var pivot := Node3D.new()
			var foot := Node3D.new()
			add_child(pivot)
			add_child(foot)
			pivots.append(pivot)
			boots.append(foot)
			thighs.append(host._block(self,Vector3.ZERO,Vector3(0.205,1,0.17),ink))
			shins.append(host._block(self,Vector3.ZERO,Vector3(0.14,1,0.14),steel))
			_round(pivot,Vector3.ZERO,0.225,0.14,0.14,hub).rotation.z = PI/2
			_round(pivot,Vector3(0.116*side,0,0),0.041,0.08,0.08,trim).rotation.z = PI/2
			host._block(foot,Vector3(0,0.049,0.052),Vector3(0.36,0.098,0.56),ink)
			host._block(foot,Vector3(0,0.124,0.085),Vector3(0.279,0.094,0.406),steel).rotation.x = 0.12
			host._block(foot,Vector3(0,0.113,0.239),Vector3(0.33,0.072,0.122),brass)
		_pose(0.0,0.0,0.0)

	func _bake_cab(host,surfaces:Array):
		var ink := Color("141a22")
		var glass := Color("253842")
		var steel := Color("4b5b65")
		var maroon := Color("812f35")
		var shade := Color("4b2028")
		var brass := Color("b28a4b")
		var gold := Color("e6b552")
		var trim := host._cached_mat("car-rim",brass,false,0.4,0.32) as StandardMaterial3D
		var hub := host._cached_mat("car-pivot",steel,false,0.34,0.5) as StandardMaterial3D
		var lamp := host._cached_mat("car-lamp",Color("ffd88c"),true) as StandardMaterial3D
		var lacquer := host._cached_mat("car-enamel",maroon,false,0.12,0.39) as StandardMaterial3D
		# Deep window recesses, stained wood sill and the raised clerestory catch the overhead key.
		host._block(cab,Vector3(0,-0.04,0),Vector3(0.92,0.14,1.47),ink)
		host._block(cab,Vector3(0,0.16,0),Vector3(1.00,0.33,1.60),maroon).material_override = lacquer
		host._block(cab,Vector3(0,0.045,0),Vector3(1.02,0.042,1.63),brass)
		host._block(cab,Vector3(0,0.29,0),Vector3(1.04,0.056,1.65),gold)
		host._block(cab,Vector3(0,0.55,0),Vector3(0.97,0.47,1.54),glass)
		for side in [-1.0,1.0]:
			host._block(cab,Vector3(0.50*side,0.15,0),Vector3(0.021,0.032,1.50),gold)
			host._block(cab,Vector3(0.512*side,0.16,0.51),Vector3(0.03,0.152,0.152),brass).rotation.x = PI/4
			for i in 6:
				host._block(cab,Vector3(0.487*side,0.54,0.30*(i-2.5)),Vector3(0.05,0.46,0.046),brass)
			for i in 5:
				host._block(cab,Vector3(0.49*side,0.61,0.30*(i-2)),Vector3(0.013,0.12,0.191),steel).rotation.x = -0.32
			host._block(cab,Vector3(0,0.55,0.775*side),Vector3(0.05,0.47,0.039),gold)
			host._block(cab,Vector3(0,0.66,0.773*side),Vector3(0.92,0.057,0.016),steel)
			host._block(cab,Vector3(0.473*side,0.54,0.78),Vector3(0.064,0.47,0.041),gold)
		host._block(cab,Vector3(0,0.772,0),Vector3(1.04,0.07,1.64),brass)
		host._block(cab,Vector3(0,0.82,0),Vector3(1.10,0.081,1.74),shade)
		host._block(cab,Vector3(0,0.905,-0.125),Vector3(0.56,0.125,1.02),ink)
		for side in [-1.0,1.0]:
			for i in 4:
				host._block(cab,Vector3(0.28*side,0.91,0.235*(i-2)),Vector3(0.03,0.055,0.16),brass)
		host._block(cab,Vector3(0,0.981,-0.125),Vector3(0.701,0.089,1.13),maroon).material_override = lacquer
		# Rounded sunroof and scuffed outer lip face the street camera.
		# These rake lines echo the bars at the front of the car.
		for side in [-1.0,1.0]:
			host._block(cab,Vector3(0.43*side,0.876,-0.125),Vector3(0.247,0.043,1.13),maroon).rotation.z = -0.296*side
			host._block(cab,Vector3(0.541*side,0.849,-0.125),Vector3(0.039,0.052,1.14),brass)
			host._block(cab,Vector3(0.294*side,1.027,-0.125),Vector3(0.041,0.023,1.125),gold)
		for i in 4:
			host._block(cab,Vector3(0,1.023,0.13*i-0.104),Vector3(0.433,0.039,0.083),shade).rotation.x = -0.264
		host._block(cab,Vector3(0,1.054,-0.36),Vector3(0.17,0.14,0.16),steel)
		host._block(cab,Vector3(0,1.174,-0.41),Vector3(0.095,0.25,0.11),ink).rotation.x = -0.54
		host._block(cab,Vector3(0,1.265,-0.46),Vector3(0.496,0.076,0.097),brass)
		# The headlight and open rake point along the actual swept segment.
		_round(cab,Vector3(0,0.174,0.839),0.137,0.207,0.199,hub).rotation.x = 1.291
		_round(cab,Vector3(0,0.189,0.902),0.058,0.20,0.184,trim).rotation.x = 1.291
		_round(cab,Vector3(0,0.204,0.95),0.08,0.163,0.139,lamp).rotation.x = 1.291
		host._block(cab,Vector3(0,-0.037,0.84),Vector3(1.04,0.09,0.14),steel)
		host._block(cab,Vector3(0,-0.265,1.02),Vector3(1.093,0.079,0.077),ink)
		for i in range(-3,4):
			host._block(cab,Vector3(0.15*i,-0.153,0.93),Vector3(0.071,0.34,0.075),brass if i%2==0 else ink).rotation.x = -0.67
		# Combine only fixed parts. One draw per paint, retain the courier stencil on every mesh.
		var batches := {}
		for m: MeshInstance3D in cab.get_children():
			var paint := m.get_active_material(0)
			if not batches.has(paint):
				batches[paint] = SurfaceTool.new()
			batches[paint].append_from(m.mesh,0,m.transform)
			m.free()
		for paint in batches:
			surfaces.append([batches[paint].commit(),paint])

	func _link(mesh: MeshInstance3D, a: Vector3, b: Vector3):
		var diff := b-a
		mesh.position = (a+b)*0.5
		mesh.rotation.x = atan2(-diff.z,-diff.y)
		mesh.scale.y = diff.length()

	func _pose(load_fraction: float, drive: float, phase: float):
		cab.position.y = HIP - load_fraction*0.23 + 0.044*drive*absf(sin(phase*TAU))
		cab.rotation.x = 0.115*load_fraction+0.080*drive
		bell.rotation.x = -0.69*load_fraction + 0.31*drive*sin(phase*TAU)
		for i in 2:
			var t := fposmod(phase+0.5*i,1.0)
			var x := (i-0.5)*(0.65+0.16*load_fraction)
			var hip := Vector3(x,cab.position.y-0.046,-0.08)
			var swing := maxf(0,(t-0.5)*2)
			var lift := 0.206*drive*sin(PI*swing)
			var stride := 1.0-4.0*t if t<0.5 else 2.0*smoothstep(0.0,1.0,swing)-1.0
			var foot := Vector3(x,lift,drive*STEP*0.25*stride)
			var ankle := foot + Vector3.UP*0.131
			var axis := ankle-hip
			var reach := sqrt(maxf(0.0,0.47*0.47-0.25*axis.length_squared()))
			var knee := hip.lerp(ankle,0.5) + Vector3(0,-axis.z,axis.y).normalized()*reach
			boots[i].position = foot
			boots[i].rotation.x = -0.18*drive*sin(TAU*swing)
			pivots[i].position = knee
			_link(thighs[i],hip,knee)
			_link(shins[i],knee,ankle)

	func present(state: Dictionary, enemy: Dictionary, reduced_motion: bool):
		var tick: int = state.tick
		if tick != last_tick:
			var distance := position.distance_to(previous)
			travel = last_tick >= 0 and tick > last_tick and tick-last_tick <= 60 and distance > 0.001
			walked = fposmod(walked+distance,STEP) if travel else 0.0
			last_tick = tick
			previous = position
		var loaded := 0.0
		var drive := 1.0 if travel else 0.0
		var phase := walked/STEP
		var committed:=false
		for f in state.pulse.forecasts:
			if f.sourceId != enemy.id:
				continue
			committed=not f.get("spent",false)
			var lane := Vector2(f.x-f.originX,f.z-f.originZ)
			if not lane.is_zero_approx():
				rotation.y = atan2(lane.x,lane.y)
			if tick < f.hitTick:
				loaded = 0.85 if reduced_motion else 0.08+0.92*smoothstep(0.0,1.0,1.0-(f.hitTick-tick)/WINDUP)
				drive = 0.0
			else:
				phase = fposmod(Vector2(f.frontX-f.originX,f.frontZ-f.originZ).length()/(256.0*STEP),1.0)
				drive = 1.0
			break
		# Let the suspension settle on the existing recovery ticks.
		if not reduced_motion and not loaded and not drive and enemy.has("stillUntil"):
			var resting: int = enemy.stillUntil-tick
			if resting>0 and resting<=30: loaded = 0.48*smoothstep(0.0,30.0,float(resting))
		grille.visible=committed
		grille.position.z=1.056+0.17*loaded
		grille.position.y=-0.12-0.09*loaded
		_pose(loaded,0.0 if reduced_motion else drive,phase)

func _block(body: Node3D, point: Vector3, extent: Vector3, color: Color, unshaded := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var hex := color.to_html(false)
	var mesh_key := "box:%.3f:%.3f:%.3f:%s:%d" % [extent.x,extent.y,extent.z,hex,int(unshaded)]
	if not _actor_meshes.has(mesh_key):
		var shape := BoxMesh.new()
		shape.size = extent
		shape.material = _cached_mat("b:" + hex + (":u" if unshaded else ""), color, unshaded, 0.0, 0.68)
		_actor_meshes[mesh_key] = shape
	node.mesh = _actor_meshes[mesh_key]
	node.position = point
	body.add_child(node)
	return node
