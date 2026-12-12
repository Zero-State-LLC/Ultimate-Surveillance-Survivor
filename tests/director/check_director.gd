extends SceneTree
## U-11. Director public seam exercises authority only, without combat or rendering.
const Director := preload("res://director.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
var failed := false


func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)


func _initialize():
	var a := {"surface":"21", "x":0, "z":0}
	var wall := {"surface":"21", "x0":10, "x1":20, "z0":10, "z1":20}
	check(not Director.visible(a, {"surface":"21","x":30,"z":15}, [wall]), "corner blocks")
	check(Director.visible(a, {"surface":"21","x":30,"z":14}, [wall]), "near miss")
	for test in [opening, warning, alternate, obstruction, patrol, circulation, memory, arc, stress, cap, detour, settlement]:
		check(test.call() == true,"incomplete case " + str(test.get_method()))
	print("U-11 ", "FAIL" if failed else "PASS")
	quit(int(failed))

func recipe_for(seed_number: int) -> Dictionary:
	return World.compile({"mode":"standard", "seed":str(seed_number),
		"sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,
		"generatorVersion":Source.TUNING.generatorVersion}).recipe


func opening():
	var d := Director.new()
	var s := {"nextId":125}
	d.reset(recipe_for(0),"hard",s)
	check(s.nextId == 127 and s.enemies.size() == 2, "fresh pair")
	check(s.enemies[0].kind == "interceptorDrone" and s.enemies[0].hp == 43, "Hard Scout")
	check(s.enemies[1].kind == "victorianVendor" and s.enemies[1].hp == 58, "Hard Vendor")
	return true


func warning():
	var d := Director.new()
	var s := {"nextId":125}
	var r := recipe_for(1)
	var p: Dictionary = r.slots[0]
	var events := []
	d.reset(r,"assist",s)
	for tick in range(1,241):
		d.step(tick,p,{"detection":"hidden"},s,events)
	check(d.snapshot().districts["1"].tokens == 3, "fractional Assist income")
	check(d.snapshot().districts["2"].tokens == 0, "inactive district")
	d.reset(r,"normal",s)
	events.clear()
	var alarm := {"detection":"lockdown"}
	for tick in range(1,121):
		d.step(tick,p,alarm,s,events)
		if d.snapshot().pending:
			break
	var warning_data: Dictionary = d.snapshot().pending
	check(not warning_data.is_empty(), "announce affordable arrival")
	if warning_data.is_empty():
		return false
	var now: int = events.back().tick
	check(warning_data.dueTick == now + 60 and s.enemies.size() == 2, "full warning")
	for tick in range(now+1,now+61):
		d.step(tick,r.spawns[0],alarm,s,events)
	check(s.enemies.size() == 2 and d.snapshot().districts["1"].tokens >= 10, "player veto retains budget")
	for tick in range(now+61,now+181):
		d.step(tick,p,alarm,s,events)
		if d.snapshot().pending:
			d.respite(tick)
			for t in range(tick+1,tick+120):
				d.step(t,p,alarm,s,events)
			check(not d.snapshot().pending and s.enemies.size() == 2,"respite cancels arrival")
			return true
	check(false,"retry after veto")
	return true


func memory():
	var d := Director.new()
	var r := recipe_for(0)
	var p: Dictionary = r.slots[1]
	var s := {"nextId":125}
	d.reset(r,"normal",s)
	var e: Dictionary = s.enemies[1]
	var far_player: Dictionary = r.slots[2]
	var a := {"source":"72","to":"73","sector":"11","x":p.x-16*256,"z":p.z,
		"emittedTick":1,"expiresTick":181}
	var b := a.duplicate()
	b.source = "71"
	b.x = p.x+16*256
	var stale := b.duplicate()
	stale.emittedTick = -167
	stale.expiresTick = 13
	stale.x = p.x
	var contact := {"detection":"hidden","alerts":{"delivered":[a,b,stale]}}
	for tick in range(13,499):
		d.step(tick,far_player,contact,s,[])
		contact.alerts.delivered = []
		if tick == 18:
			check(e.goalX == b.x and e.x > p.x, "lower source wins tied alert")
		if tick == 317:
			check(e.aware and e.mode == "pursuit", "memory before boundary")
		if tick == 318:
			check(not e.aware and e.mode == "investigation", "300 ticks to loss")
	check(e.mode == "patrol", "180 ticks investigating")
	return true


func arc():
	var d := Director.new()
	var s := {"nextId":125}
	var r := recipe_for(2)
	d.reset(r,"normal",s)
	var p: Dictionary = r.slots[0]
	var drone: Dictionary = s.enemies[0]
	check(drone.x == p.x+2048 and drone.z == p.z,"Arc opening range")
	check(Director.visible(p,drone,r.solids) and s.enemies[1].z-drone.z <= 768,"Arc chain range")
	check(d.snapshot().rng.size() == 4,"complete RNG snapshot")
	return true


func stress():
	var seen := {}
	var spawns := 0
	for seed_number in 100:
		var d := Director.new()
		var s := {"nextId":125}
		var r := recipe_for(seed_number)
		d.reset(r,"hard",s)
		var events := []
		var previous := 0
		for tick in range(1,541):
			var p: Dictionary = r.slots[0 if tick <= 360 else 2]
			d.step(tick,p,{"detection":"lockdown"},s,events)
			if not events:
				continue
			var event: Dictionary = events.pop_back()
			if event.eventType != "reinforcement":
				continue
			var e: Dictionary = s.enemies.back()
			check(tick == event.payload.dueTick and tick-previous >= 120,"announced spacing")
			check(e.surface == p.surface and Director.visible(e,e,r.solids),"legal slot")
			check(absi(e.z-p.z) >= 2048,"protected start")
			check(e.id == str(125+s.enemies.size()-1),"ordered allocator")
			check(d.snapshot().districts["1"].tokens >= 0,"no overspend")
			seen[e.kind] = true
			spawns += 1
			previous = tick
		check(d.snapshot().districts["3"].carry == 75, "district carry")
	check(seen.size() == 7 and spawns >= 200,"100 seeds, all kinds")
	print("Standard seeds=100 ticks=54000 reinforcements=",spawns," kinds=",seen.size())
	return true


func cap():
	for limit in [40,160]:
		var r := recipe_for(4)
		var d := Director.new()
		var s := {"nextId":125}
		d.reset(r,"hard",s)
		for i in range(2,limit):
			var e: Dictionary = s.enemies[0].duplicate()
			e.id = str(s.nextId)
			e.disruptedUntil = 2000
			if limit == 160:
				e.surface = str(22+i%5)
			s.nextId += 1
			s.enemies.append(e)
		var events := []
		for tick in range(1,1261):
			d.step(tick,r.slots[0],{"detection":"lockdown"},s,events)
		check(not events and d.snapshot().districts["1"].tokens == 120,"cap "+str(limit))
	return true


func detour():
	var r := recipe_for(4)
	var d := Director.new()
	var s := {"nextId":125}
	d.reset(r,"normal",s)
	s.enemies.resize(1)
	var e: Dictionary = s.enemies[0]
	var wall: Dictionary = r.solids[0]
	e.x = wall.x0-128
	e.z = wall.z0+512
	var a := {"source":"71","to":"73","sector":"11","x":wall.x1+128,"z":e.z,
		"emittedTick":1,"expiresTick":181}
	var contact := {"detection":"hidden","alerts":{"delivered":[a]}}
	var original_z: int = e.z
	for tick in range(17,177):
		d.step(tick,r.slots[2],contact,s,[])
		contact.alerts.delivered = []
		if tick == 17:
			check(e.z < original_z,"equal detours use lower waypoint ID")
		check(Director.visible(e,e,r.solids),"no clipping")
	check(Director.visible(e,{"x":a.x,"z":a.z,"surface":"21"},r.solids),"round the column")
	return true


func settlement():
	var r := recipe_for(1)
	var p: Dictionary = r.slots[0]
	var s := {"nextId":125,"hp":100}
	var d := Director.new()
	d.reset(r,"normal",s)
	r.spawns[0].x = p.x
	r.spawns[0].z = p.z
	var events := []
	for t in range(1,121):
		d.step(t,p,{"detection":"lockdown"},s,events)
	check(events.size()==1 and events.front().phase==9,"immutable slot and post-Exposure budget")
	s.hp = 0
	var before := d.snapshot()
	d.step(180,p,{"detection":"lockdown"},s,events)
	check(d.snapshot()==before and s.enemies.size()==2,"lethal tick cancels settlement")
	return true


func alternate():
	var r := recipe_for(20261212)
	for veto in [false,true]:
		if veto:
			# Network practice opens both gates before resetting the director.
			r.solids = r.solids.filter(func(wall): return wall.kind != "gate")
		var d := Director.new()
		var s := {"nextId":125}
		d.reset(r,"normal",s)
		var events := []
		var p: Dictionary = r.spawns[0]
		for t in range(1,121):
			d.step(t,p,{"detection":"lockdown"},s,events)
		var slot: Dictionary = d.snapshot().pending
		if slot.is_empty():
			check(false,"camping the seeded arrival still leaves the opposite lane")
			return true
		check(slot.x == 2*r.surfaces[0].x-p.x and slot.z == p.z and slot.surface == p.surface,
			"opposite point on the same pad")
		check(slot.dueTick == 180 and events.front().phase == 9,"full alternate warning")
		for t in range(121,181):
			d.step(t,slot if veto else p,{"detection":"lockdown"},s,events)
		if veto:
			check(events.back().eventType == "arrivalCancelled" and s.enemies.size() == 2
				and d.snapshot().districts["1"].tokens == 15,"never redirect after warning")
		else:
			check(events.back().eventType == "reinforcement" and s.enemies.back().x == slot.x
				and s.enemies.back().z == slot.z,"arrive exactly as warned")
	return true


func patrol():
	var r := recipe_for(20261212)
	var d := Director.new()
	var s := {"nextId":125}
	d.reset(r,"normal",s)
	var p: Dictionary = r.spawns[0].duplicate()
	p.x = 2*r.surfaces[0].x-p.x
	p.z -= 5*256
	var events := []
	var found := false
	var overlap := false
	for t in range(1,1801):
		d.step(t,p,{"detection":"lockdown"},s,events)
		for i in s.enemies.size():
			var e: Dictionary = s.enemies[i]
			if int(e.id) > 126 and e.aware:
				found = true
			for j in i:
				var other: Dictionary = s.enemies[j]
				if Vector2i(e.x-other.x,e.z-other.z).length_squared() < 256*256:
					overlap = true
	check(found,"a patrol sweeps into sensing range of the far north lane")
	check(not overlap,"including relay guards, squad members stay a metre apart")
	return true


func obstruction():
	var r := recipe_for(20261212)
	var p: Dictionary = r.spawns[0]
	var x: int = 2*r.surfaces[0].x-p.x
	var wall: Dictionary = r.solids[0]
	wall.x0 = x-256
	wall.x1 = x+256
	wall.z0 = p.z-256
	wall.z1 = p.z+256
	var d := Director.new()
	var s := {"nextId":125}
	d.reset(r,"normal",s)
	var events := []
	for t in range(1,181):
		d.step(t,p,{"detection":"lockdown"},s,events)
	check(not events and d.snapshot().districts["1"].tokens == 15,
		"blocked alternate and occupied primary retain budget")
	return true


func circulation():
	var recipe := recipe_for(20261212)
	var s := {"nextId":125}
	var d := Director.new()
	d.reset(recipe,"normal",s)
	var positions := {}
	var moved := {}
	for tick in range(1,7001):
		if tick < 2500:
			d.step(tick,recipe.spawns[0],{"detection":"lockdown"},s,[])
		else:
			d.coordinate(tick,recipe.spawns[1],{"detection":"hidden"},s)
		if tick < 5000:
			continue
		for actor in s.enemies:
			if actor.role == "warden":
				continue
			var here := Vector2i(actor.x,actor.z)
			if tick == 5000:
				positions[actor.id] = here
			elif (positions[actor.id]-here).length_squared() >= 1024*1024:
				moved[actor.id] = true
	check(positions.size()>6 and positions.size()==moved.size(),"circulation after losing contact")
	return true
