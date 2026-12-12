extends SceneTree
## U-10 A08/A09/A12. Public phase 9 contract with an admitted Civic Plaza.
const Director := preload("res://director.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
var failed := false


func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)


func _initialize():
	var recipe: Dictionary = World.compile({"mode":"standard", "seed":"0",
		"sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,
		"generatorVersion":Source.TUNING.generatorVersion}).recipe
	for test in [waves, veto, saturation, occupied, spacing]:
		check(test.call(recipe) == true,"incomplete " + str(test.get_method()))
	print("U-10 waves ", "FAIL" if failed else "PASS")
	quit(int(failed))


func waves(recipe: Dictionary):
	var d := Director.new()
	var live := {"nextId":125}
	var p: Dictionary = recipe.slots[2]
	d.reset(recipe,"normal",live,true)
	var kinds := []
	var trace := []
	var rng: Array = d.snapshot().rng
	for wave in range(1,4):
		var events := []
		var start := 1 + (wave-1)*180
		d.request_wave(start,p,live,events,wave)
		var warning: Dictionary = d.snapshot().pending
		check(events.front().eventType == "arrivalWarning" and warning.dueTick == start+60,
			"full inbound warning")
		check(warning.wave == wave and warning.surface == p.surface, "announce local wave number")
		for tick in range(start,start+60):
			d.settle(tick,p,{"detection":"hidden"},live,events)
			check(not d.wave_clear(live) and live.enemies.size() == 2, "no early arrival or credit")
		d.settle(start+60,p,{"detection":"hidden"},live,events)
		var e: Dictionary = live.enemies.back()
		check(events.back().eventType == "reinforcement" and events.back().secondaryId == e.id
			and e.x == warning.x and e.z == warning.z and e.kind == warning.kind, "as announced")
		check(e.aware and not d.wave_clear(live), "engaged until defeated")
		check(e.kind not in kinds, "different threat each wave")
		kinds.append(e.kind)
		for tick in range(start+61,start+181):
			d.coordinate(tick,p,{},live)
		check(absi(e.z-p.z) < 13*256 and Director.visible(e,p,recipe.solids),
			"guard approaches the pulse zone")
		check(d.snapshot().wave.id == e.id and d.snapshot().rng == rng, "wave preserves ambient draw")
		trace.append([d.snapshot(),events,e.duplicate()])
		live.enemies.pop_back()
		check(d.wave_clear(live), "unrelated patrols do not block progress")
	print("Waves seed 0 standard ",JSON.stringify(trace).sha256_text())
	return true


func veto(recipe: Dictionary):
	var d := Director.new()
	var live := {"nextId":125}
	var events := []
	var p: Dictionary = recipe.slots[2]
	var alarm := {"detection":"lockdown"}
	d.reset(recipe,"normal",live,true)
	for tick in range(1,121):
		d.settle(tick,p,alarm,live,events)
	d.request_wave(121,p,live,events,1)
	check(events[-2].eventType == "arrivalCancelled", "explicitly replace ordinary warning")
	var first: Dictionary = d.snapshot().pending
	d.settle(181,first,alarm,live,events)
	check(not d.wave_clear(live) and live.enemies.size() == 2, "camping vetoes arrival")
	var retry: Dictionary = d.snapshot().pending
	check(retry.get("wave") == 1 and retry.get("dueTick") == 241 and retry.x != first.x,
		"opposite lane has a fresh warning")
	d.settle(241,recipe.slots[0],alarm,live,events)
	check(not d.snapshot().pending and not d.wave_clear(live), "wait while off surface")
	d.respite(242)
	d.settle(361,p,alarm,live,events)
	check(not d.snapshot().pending, "respect core respite")
	d.settle(362,p,alarm,live,events)
	d.settle(422,p,alarm,live,events)
	check(live.enemies.size() == 3 and events.back().payload.get("wave") == 1,
		"return resumes the requested wave")
	return true


@warning_ignore("integer_division")
func saturation(recipe: Dictionary):
	var p: Dictionary = recipe.slots[2]
	for limit in [40,160]:
		var d := Director.new()
		var live := {"nextId":125}
		var events := []
		var alarm := {"detection":"lockdown"}
		d.reset(recipe,"normal",live,true)
		live.enemies.clear()
		for i in limit-1:
			var spot: Dictionary = p if limit == 40 else recipe.slots[[0,7,6,3][i/40]]
			live.enemies.append({"id":str(live.nextId),"surface":spot.surface,
				"x":spot.x+(1+i%8)*256,"z":spot.z+((i%40)/8)*256})
			live.nextId += 1
		d.settle(60,p,alarm,live,events)
		d.settle(120,p,alarm,live,events)
		check(events.is_empty(), "last slot reserved at cap " + str(limit))
		d.request_wave(121,p,live,events,1)
		d.settle(181,p,alarm,live,events)
		check(live.enemies.size() == limit and events.back().payload.wave == 1,
			"admit required arrival within cap " + str(limit))
	return true


func occupied(recipe: Dictionary):
	var d := Director.new()
	var live := {"nextId":125}
	var events := []
	d.reset(recipe,"normal",live,true)
	var p: Dictionary = recipe.slots[2]
	for i in 2:
		var e: Dictionary = live.enemies[i]
		e.surface = p.surface
		e.x = p.x + (1 if i else -1)*2048
		e.z = p.z - 18*256
	d.request_wave(1,p,live,events,1)
	check(not events.is_empty() and events.back().eventType == "waveGuard"
		and events.back().secondaryId == "125", "announce existing guard when both lanes blocked")
	check(live.enemies.size() == 2 and not d.wave_clear(live), "no overlapping arrival")
	live.enemies.pop_front()
	check(d.wave_clear(live), "defeat the designated guard to progress")
	return true

func spacing(recipe: Dictionary):
	var d := Director.new()
	var live := {"nextId":125}
	var events := []
	var p: Dictionary = recipe.slots[2]
	var alarm := {"detection":"lockdown"}
	d.reset(recipe,"normal",live,true)
	d.request_wave(1,p,live,events,1)
	d.settle(61,d.snapshot().pending,alarm,live,events)
	d.settle(121,p,alarm,live,events)
	live.enemies.pop_back()
	d.request_wave(181,p,live,events,2)
	for tick in range(181,302):
		d.settle(tick,p,alarm,live,events)
	check(events.back().tick == 301 and events.back().eventType=="reinforcement","retry spacing")
	live.enemies.pop_back()
	for tick in range(302,482):
		d.settle(tick,p,alarm,live,events)
	check(events.back().tick==481 and events.back().eventType=="reinforcement","ambient arrival")
	d.request_wave(482,p,live,events,3)
	for tick in range(482,602):
		d.settle(tick,p,alarm,live,events)
	check(events.back().tick==601 and events.back().eventType=="reinforcement","sector spacing")
	return true
