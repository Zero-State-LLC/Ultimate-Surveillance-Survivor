extends SceneTree
## Replay the same accepted commands on staged source and exported PCK.
var failures := 0
var _trace := []

func _initialize():
	call_deferred("_run")

func _record(trial, events: Array):
	_trace.append([trial.digest(),JSON.stringify(events).sha256_text()])

func _check(ok: bool, message: String):
	if not ok:
		printerr("FAIL ", message)
		failures += 1

func _drive(trial, count: int, x := 0, z := 0, dodge_on := 0) -> Array:
	var events := []
	var tick: int = trial.snapshot().get("tick",0)
	for i in range(1,count+1):
		var result: Dictionary = trial.step({"tick":tick+i,"moveX":x,"moveZ":z,
			"interact":false,"dodge":i == dodge_on,"targetCycle":false,"choiceId":null})
		_check(result.ok,"Command accepted at tick %d" % (tick+i))
		if not result.ok:
			break
		events.append_array(result.events)
	_record(trial,events)
	return events

func _expiry(trial):
	var start: Dictionary = trial.reset("mine")
	_check(start.ok,"A mine can replace the Vendor's first disk")
	if not start.ok:
		return
	var events := _drive(trial,48)
	var before: Dictionary = trial.snapshot()
	_check(before.phase == "arming" and before.pulse.forecasts.is_empty() and
		before.hazard.x == -256 and before.hazard.z == 16384 and before.hazard.radius == 512,
		"The receipt lands off the Courier with no live disk")
	events.append_array(_drive(trial,1))
	_check(trial.snapshot().phase == "armed","Arming ends at tick 1754")
	events.append_array(_drive(trial,479))
	_check(trial.snapshot().phase == "armed","Last active tick")
	events.append_array(_drive(trial,1))
	var after: Dictionary = trial.snapshot()
	_check(after.phase == "expired" and after.hazard.is_empty() and after.pulse.hp == 100,
		"An unused mine expires at tick 2234")
	events.append_array(_drive(trial,240))
	_check(events.map(func(e): return e.eventType) == ["placement","armed","expired"],
		"Only one receipt. No repeat, warning or damage after cleanup.")

func _cross(trial):
	trial.reset("disk")
	var direct := _drive(trial,99,127)
	_check(trial.snapshot().pulse.hp == 100 and direct.map(func(e): return e.eventType) == ["warning","miss","spent"] and
		trial.snapshot().phase == "spent","The unchanged disk misses a moving target")
	trial.reset("mine")
	var events := _drive(trial,68,127)
	_check(trial.snapshot().phase == "armed","An off-axis graze just outside 2 m is clear")
	events.append_array(_drive(trial,1,127))
	var triggered: Dictionary = trial.snapshot()
	_check(triggered.phase == "triggered" and triggered.hazard.hitTick == 1804 and
		triggered.pulse.forecasts.size() == 1 and triggered.pulse.hp == 100,
		"Entering at tick 1774 commits one 30-tick warning")
	events.append_array(_drive(trial,29,127))
	_check(trial.snapshot().pulse.hp == 100,"No damage before the exact deadline")
	events.append_array(_drive(trial,1,127))
	var struck: Dictionary = trial.snapshot()
	_check(struck.pulse.hp == 90 and struck.pulse.lastDamage.tick == 1804 and
		struck.pulse.lastDamage.sourceId == "125" and struck.phase == "spent" and
		struck.hazard.is_empty() and struck.pulse.forecasts.is_empty(),
		"The same eastbound tape takes one attributable Vendor hit")
	events.append_array(_drive(trial,240))
	_check(events.map(func(e): return e.eventType) ==
		["placement","armed","warning","damage","spent"], "No stacking or repeated hits")

func _ghost(trial):
	for dodge in [89,90]:
		trial.reset("mine")
		var events := _drive(trial,99,127,0,dodge)
		var at_hit: Dictionary = trial.snapshot()
		_check(at_hit.has("contact") and at_hit.contact.ghost.concealedUntil == 1705+dodge+30,
			"Ghost Step conceals both crossings for 30 ticks")
		if dodge == 89:
			_check(at_hit.player.invulnerableTicks == 0 and at_hit.pulse.hp == 90 and
				at_hit.get("outcome") == "damage",
				"Concealed Courier takes damage one tick after dodge protection")
		else:
			_check(at_hit.player.invulnerableTicks == 1 and at_hit.pulse.hp == 100 and
				at_hit.get("outcome") == "evaded" and
				events.any(func(e): return e.eventType == "evaded" and e.tick == 1804),
				"Last protected tick actually evades a hit inside the rim")

func _camera(trial):
	# West then north crosses the actual storefront aperture for 80.
	trial.reset("mine")
	_drive(trial,52,-127)
	_drive(trial,125,0,-127)
	_drive(trial,30,0,-127,1)
	var snapshot: Dictionary = trial.snapshot()
	var camera: Dictionary = snapshot.contact.cameras.filter(func(c): return c.id == "80")[0]
	_check(camera.rawContact and not camera.contact and snapshot.player.invulnerableTicks == 0,
		"Ghost Step still hides the last concealed tick in a live Service Camera field")
	var facts := _drive(trial,1,0,-127)
	_check(facts.any(func(e): return e.eventType == "cameraContact" and e.primaryId == "80" and e.payload.contact), "The storefront sees the next tick")

func _routes(trial):
	trial.reset("mine")
	_drive(trial,69,127)
	var bait := _drive(trial,30,-127)
	_check(trial.snapshot().pulse.hp == 100 and bait[0].eventType == "miss" and
		trial.snapshot().get("outcome") == "miss",
		"Backing out as the punch closes spends the mine")
	_drive(trial,150,127)
	_check(trial.snapshot().get("terminal") == "arrived", "The cleared alley leads to the gate")
	trial.reset("mine")
	var bypass := _drive(trial,40,0,127)
	bypass.append_array(_drive(trial,215,127))
	bypass.append_array(_drive(trial,14,0,-127))
	var s: Dictionary = trial.snapshot()
	_check(s.get("terminal") == "arrived" and s.phase == "bypassed" and
		s.hazard.is_empty() and s.pulse.hp == 100 and s.player.cooldownTicks == 0 and
		bypass.map(func(e): return e.eventType) == ["placement","armed","bypassed","arrived"],
		"Detour along the wide south lane reaches the gate without a trigger or dodge")
	var frozen: String = trial.digest()
	_check(not trial.step(trial.command(s.tick+1)).ok and trial.digest() == frozen,
		"A completed drill stops accepting commands")

func _siting(trial):
	trial.reset("mine")
	_drive(trial,1,127,0,1)
	var s: Dictionary = trial.snapshot()
	var mine: Dictionary = s.hazard
	_check(trial.has_method("recipe"),"The player and view share an admitted street")
	if not trial.has_method("recipe"):
		return
	var recipe: Dictionary = trial.recipe()
	_check(recipe.request.generatorVersion == "uss-worldgen-002" and
		s.study == "uss-study-receipt-001" and mine.surface == "24" and
		s.pulse.enemies.size() == 1 and s.pulse.forecasts.is_empty(),
		"One Vendor and one replacement at most on the admitted Service pad")
	for point in recipe.slots + recipe.spawns + [s.player]:
		if point.surface != mine.surface:
			continue
		var clearance: int = mine.radius + point.get("radius",256)
		_check(Vector2i(mine.x,mine.z).distance_squared_to(Vector2i(point.x,point.z)) >
			clearance*clearance,"Reserved space around " + point.id)
	for box in recipe.solids + recipe.links:
		var keep := Rect2i(box.x0,box.z0,box.x1-box.x0,box.z1-box.z0).grow(768)
		_check(not keep.has_point(Vector2i(mine.x,mine.z)),"Clear of walls and ramps " + box.id)

func _suite(trial):
	var start: Dictionary = trial.reset("disk")
	_check(start.ok and start.snapshot.tick == 1705 and start.snapshot.player.surface == "24",
		"Playback arrives in Service via Transit")
	var events := []
	for tick in range(1706,1755):
		var result: Dictionary = trial.step({"tick":tick,"moveX":0,"moveZ":0,
			"interact":false,"dodge":false,"targetCycle":false,"choiceId":null})
		events.append_array(result.events)
	_record(trial,events)
	var hits := events.filter(func(e): return e.eventType == "damage")
	var warnings := events.filter(func(e): return e.eventType == "warning")
	_check(warnings.size() == 1 and warnings[0].payload.shape == "disk" and
		warnings[0].payload.radius == 512 and warnings[0].tick == 1706 and
		warnings[0].payload.x == -2074 and warnings[0].payload.z == 16377 and
		hits.size() == 1 and hits[0].tick == 1754 and hits[0].payload.amount == 10 and
		hits[0].payload.kind == "victorianVendor" and trial.snapshot().pulse.hp == 90,
		"A single stock Vendor disk strikes the stationary Courier after 48 ticks")
	_expiry(trial)
	_cross(trial)
	_ghost(trial)
	_camera(trial)
	_routes(trial)
	_siting(trial)
	var state: String = trial.digest()
	var branch: Dictionary = trial.snapshot()
	branch.hazard.x = 0
	_check(not trial.reset("daily").ok and not trial.step(trial.command(branch.tick)).ok and
		trial.digest() == state,"No unknown mode, stale input or projection mutates this trial")

func _run():
	var study = load(get_script().resource_path.get_base_dir().path_join("study.gd"))
	if not study or not study.can_instantiate():
		printerr("FAIL missing Service study")
		quit(1)
		return
	var previous := ""
	for i in 3:
		_trace.clear()
		_suite(study.new())
		var digest := JSON.stringify(_trace).sha256_text()
		_check(_trace.size() == 25,"All route and boundary checks ran")
		_check(not previous or previous == digest,"Ordered events and state replay exactly")
		print("Service pass ",i+1,"   checkpoints=",_trace.size(),"   ",digest)
		previous = digest
	if not failures:
		print("PASS Service study")
	quit(1 if failures else 0)
