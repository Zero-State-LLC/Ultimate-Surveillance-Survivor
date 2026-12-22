extends SceneTree
## P6 · SDK-A04, A12. Admit the committed creator example city and complete Quick
## through the public operation and step path. The digest printed here is the
## oracle that the exported game's examples proof must reproduce from the .usskit.
const Kit := preload("res://sdk_kit.gd")
const Route := preload("res://route.gd")
const Pilot := preload("res://world_pilot.gd")
const GRAPH := ["cache","pulse","disrupt","daemonEngaged","daemonPhase2","daemonPhase3",
	"courtUnlocked","moderateEngaged","moderatePhase2","moderatePhase3","extractionArmed","studyEnded"]
const SEED := "20261212"


func _fail(message: String):
	print("FAIL SDK example city ",message)
	quit(1)


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_fail("expects the absolute path of the example city project")
		return
	var loaded := Kit.load_project(args[0])
	if not loaded.ok:
		_fail(Kit.diagnostic(loaded))
		return
	var project: Dictionary = loaded.project
	var admitted := Kit.check(project)
	if not admitted.ok or admitted.slot != "city":
		_fail(Kit.diagnostic(admitted))
		return
	print("EXAMPLE city ",admitted.sha256," ",JSON.stringify(project.declaration.districts.map(func(d):return d.name)))
	var route := Route.new()
	var accepted := [0]
	route.accepted.connect(func(_command,_decision): accepted[0] += 1)
	if not route.custom_operation("quick",SEED,"chorus","assist",project.declaration):
		_fail("operation rejected")
		return
	if route.state.identity.arenaVersion != "uss-kit-city-001":
		_fail("stock arena")
		return
	var pilot := Pilot.new()
	var graph := []
	for frame in 15000:
		if route.complete():
			break
		if not pilot.advance(route) or accepted[0] != frame+1:
			_fail("frame rejected %d at tick %d" % [frame,route.clock()])
			return
		for event in route.events:
			match event.eventType:
				"coreComplete":
					graph.append(event.payload.objective)
				"daemonPhase","moderatePhase":
					graph.append(event.eventType+str(event.payload.fact.phase))
				"daemonEngaged","moderateEngaged","courtUnlocked","extractionArmed","studyEnded":
					graph.append(event.eventType)
	var state := route.state
	if state.terminal != "extracted" or not state.extraction.won or state.extraction.active != "phoenixSteps" \
			or state.player.surface != "27" or graph != GRAPH:
		_fail("incomplete %d %s %s %s" % [state.tick,state.terminal,state.player.surface,graph])
		return
	print("EXAMPLE quick ",state.tick," ",route.kernel.digest()," hp ",state.pulse.hp)
	print("PASS SDK example city")
	quit()
