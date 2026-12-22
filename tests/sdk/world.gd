extends SceneTree
## SDK-P2 · geometry, registration and identity at the provider boundary.
const City := preload("res://sdk_city.gd")
const Route := preload("res://route.gd")
const Traversal := preload("res://traversal.gd")


func _harbor() -> bool:
	var sketch := City.template("harbor")
	var before := sketch.duplicate(true)
	var world := City.compile(sketch,"20261212","quick")
	if not world.ok or sketch != before:
		return false
	var r: Dictionary = world.recipe
	var steps: Dictionary = r.surfaces[6]
	var link: Dictionary = r.links[6]
	var door: Dictionary = r.solids[22]
	return [steps.x,steps.z] == [128*256,64*256] \
		and [link.from,link.to,link.gate] == ["26","27","moderate"] \
		and link.a == [128*256,4*256,24*256] and link.b == [128*256,2*256,40*256] \
		and [door.x0,door.x1,door.z0,door.z1] == [125*256,131*256,41*256,43*256] \
		and [r.slots[8].x,r.slots[8].z] == [steps.x,steps.z] \
		and r.request.arenaVersion == "uss-kit-city-001" and r.request.generatorVersion == "uss-kit-worldgen-001"


func _diagnostics() -> bool:
	for case in [["x",4],["z",0],["height",5],["x",1.0],["z",false],["cover",-8],["camera",-11],
			["relay",8],["spawn",7],["facade","wood"],["name","Rain Market"],["name","\n"],["name","   "],
			["name","a".repeat(25)],["name","\u202eflip"],["script","example"]]:
		var sketch := City.template()
		sketch.districts[6][case[0]] = case[1]
		var result := City.compile(sketch,"0","standard")
		if result.ok or not result.error.get("message") or not result.error.path.begins_with("declaration.districts[6]"):
			print("unexpected admission for ",case)
			return false
	for case in [["quick","01"],["quick","18446744073709551616"],["daily","0"],["unknown","1"]]:
		var result := City.compile(City.template(),case[1],case[0])
		if result.ok or not result.error.get("message"):
			return false
	return true


func _identity() -> bool:
	var sketch := City.template()
	var base := City.compile(sketch,"0","quick")
	if not base.ok or not City.check(sketch).ok or not City.validate(base.recipe).ok:
		return false
	var style := sketch.duplicate(true)
	style.layout = "compact"
	style.theme = "slate"
	style.districts[5].name = "Maple Street"
	style.districts[0].facade = "glass"
	if City.authority(sketch) != City.authority(style) or City.compile(style,"0","quick") != base:
		return false
	var edit := sketch.duplicate(true)
	edit.districts[4].merge({"cover":10,"relay":7,"camera":-12,"spawn":8,"height":1},true)
	var alt := City.compile(edit,"0","quick")
	if not alt.ok or alt.recipeDigest == base.recipeDigest:
		return false
	var r: Dictionary = alt.recipe
	if r.slots[3].z != 7*256 or r.sockets[14].z != r.slots[3].z or r.sockets[12].z != -12*256 \
			or r.solids[13].z0 != -13*256 or r.solids[12].x0 != 72*256 or r.spawns[4].x != 72*256 \
			or r.links[5].a[1] != 256 or r.slots[4].y != 256:
		return false
	for key in ["solids","surfaces","spawns","slots","links","sockets","edges","chunks","districts"]:
		var altered := r.duplicate(true)
		altered[key].pop_back()
		if City.validate(altered).ok:
			return false
	var forged := r.duplicate(true)
	forged.slots[3].z = float(forged.slots[3].z)
	if City.validate(forged).ok:
		return false
	forged = r.duplicate(true)
	forged.request.plan.districts[2].height = -1
	if City.validate(forged).ok:
		return false
	forged = r.duplicate(true)
	forged.request.seed = 0
	if City.validate(forged).ok:
		return false
	forged = r.duplicate(true)
	for tag in [true,[],4,"uss-worldgen-001"]:
		forged.request.generatorVersion = tag
		var answer := City.validate(forged)
		if answer.get("ok",true) or not answer.error.get("message"):
			return false
	var copy := City.validate(r)
	if not copy.ok or copy.recipeDigest != alt.recipeDigest:
		return false
	r.slots[3].z = 0
	return not City.validate(r).ok and copy.recipe.slots[3].z == 7*256


func _operation() -> bool:
	var stock := Route.new()
	var route := Route.new()
	if not stock.operation("quick","0","chorus","assist") or not route.custom_operation("quick","0","chorus","assist",{}):
		return false
	if stock.world != route.world or stock.kernel.digest() != route.kernel.digest():
		return false
	var sketch := City.template()
	if not route.custom_operation("quick","0","chorus","assist",sketch):
		return false
	var w := route.world
	var id: Dictionary = route.state.identity
	if id.arenaVersion != "uss-kit-city-001" or id.generatorVersion != "uss-kit-worldgen-001" \
			or id.recipeDigest != w.recipeDigest or id.mode != "quick" or id == stock.state.identity:
		return false
	if Route.Kernel.new().reset(stock.state.identity,w.recipe,true,true,true,true,true,true,true).ok:
		return false
	var dense := Route.Kernel.identity_for(w,"chorus","assist",true)
	if Route.Kernel.new().reset(dense,w.recipe,true,true,true,true,true,true,true).ok:
		return false
	var district := preload("res://city.gd").new()
	root.add_child(district)
	var installed := district.reset(w.recipe,1)
	district.free()
	if not installed:
		return false
	for city in [{},sketch]:
		if Route.new().custom_operation("daily","0","chorus","normal",city):
			return false
	sketch.districts[6].z = 0
	if Route.new().custom_operation("standard","0","chorus","normal",sketch):
		return false
	return w == City.compile(City.template(),"0","quick")


func _crossing(ground: Traversal, start: Dictionary, end: Dictionary, open: bool) -> bool:
	var player := {"surface":start.id,"x":start.x,"y":start.y,"z":start.z,"carryX":0,"carryZ":0}
	var blocked := ground.sweep(player,end.x-start.x,end.z-start.z)
	if not open:
		return not blocked.is_empty() and player.surface == start.id
	return blocked.is_empty() and player.surface == end.id and player.y == end.y


func _paths(r: Dictionary) -> bool:
	# Exercise real collision in both directions and at each campaign lock.
	var entry := ["open","quick"] if r.request.mode == "quick" else ["open"]
	var opened := Traversal.new(r,entry+["restore","daemon","moderate"])
	var initial := Traversal.new(r,entry)
	for link in r.links:
		var a: Dictionary = r.surfaces[int(link.from)-21]
		var b: Dictionary = r.surfaces[int(link.to)-21]
		if not _crossing(opened,a,b,true) or not _crossing(opened,b,a,true) \
				or not _crossing(initial,a,b,link.gate in entry):
			return false
	var court := Traversal.new(r,entry+["daemon"])
	return _crossing(court,r.surfaces[4],r.surfaces[5],true) and _crossing(court,r.surfaces[5],r.surfaces[6],false)


func _fair_start(state: Dictionary, r: Dictionary) -> bool:
	var p: Dictionary = state.player
	if p.surface != "21" or p.x != r.surfaces[0].x-8*256 or state.pulse.enemies.size() != 2:
		return false
	for enemy in state.pulse.enemies:
		var dx: int = enemy.x-p.x
		var dz: int = enemy.z-p.z
		if enemy.surface != p.surface or enemy.y != p.y or dx*dx+dz*dz < 2048*2048:
			return false
		for box in r.solids:
			if enemy.x > box.x0-256 and enemy.x < box.x1+256 and enemy.z > box.z0-256 and enemy.z < box.z1+256:
				return false
	for spawn in r.spawns:
		var pad: Dictionary = r.surfaces[int(spawn.surface)-21]
		if spawn.warningTicks != 60 or absi(spawn.x-pad.x) != 2048 or spawn.z-pad.z != -18*256:
			return false
	return true


func _matrix() -> bool:
	var route := Route.new()
	for mode in ["quick","standard"]:
		for layout in ["standard","compact","harbor"]:
			var sketch := City.template(layout)
			var receipts := PackedStringArray()
			var variants := {}
			for i in 100:
				var seed := str(i) if i < 99 else "18446744073709551615"
				var expected := City.compile(sketch,seed,mode)
				if not expected.ok or not route.custom_operation(mode,seed,"chorus","assist",sketch) \
						or expected != route.world or not _paths(route.world.recipe) or not _fair_start(route.state,route.world.recipe):
					print("matrix failure ",mode," ",layout," ",seed)
					return false
				receipts.append(expected.recipeDigest)
				variants[JSON.stringify(expected.recipe.solids)] = true
			if variants.size() < 2:
				return false
			print(mode," ",layout," seeds ",receipts.size()," cover variants ",variants.size()," digest ","".join(receipts).sha256_text())
		# Mirror the whole city across the origin, including both gated ramps.
		var mirror := City.template()
		for d in mirror.districts:
			d.x = -d.x
			d.z = -d.z
		if not route.custom_operation(mode,"0","chorus","normal",mirror) or not _paths(route.world.recipe):
			return false
	return true


func _initialize():
	_run.call_deferred()


func _run():
	if not _harbor():
		print("FAIL harbor registration")
		quit(1)
		return
	if not _diagnostics():
		print("FAIL invalid layout diagnostics")
		quit(1)
		return
	if not _identity():
		print("FAIL request regeneration")
		quit(1)
		return
	if not _operation():
		print("FAIL custom operation admission")
		quit(1)
		return
	if not _matrix():
		print("FAIL seed matrix")
		quit(1)
		return
	print("PASS SDK city geometry")
	quit()
