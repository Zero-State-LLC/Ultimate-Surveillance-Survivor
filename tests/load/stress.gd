extends SceneTree
## U-20. Synthetic CPU component probes. No rendered frames or shipping density claims.
const Director := preload("res://director.gd")
const Route := preload("res://route.gd")


# Pre-index actor snapshots, including yield decisions and patrol targets.
const EXPECTED := {
	25:"5bb9433ea3e4ca8194e0543ed42c0b76017629f9590681c8ac39d98bd1aec5f7",
	100:"895d6500c6c3cdeda7e6e740ee4b124df35006b08b4d88afebed17096bd00a92",
	500:"a711ae3b6f8415e1c6a144f3e95f096091a7151390fd8fe43851dd3f100ccc3b",
	1000:"273a1a9e83712b4d59c419b2b79c183277b6cd423dbe3b23459d1d93c3ba5e75",
}

func _initialize():
	var route := Route.new()
	if not route.operation("standard","20261212","chorus","assist"):
		quit(1)
		return
	for count in [10000,50000,100000]:
		if not instances(route.world.recipe.chunks,count):
			quit(1)
			return
	for count in [25,100,500,1000]:
		if not coordinate(route.world.recipe,route.state.player,count):
			quit(1)
			return
	print("PASS load stress")
	quit()


func instances(chunks: Array, count: int) -> bool:
	var start := Time.get_ticks_usec()
	var buffers := []
	var total := 0
	for chunk in chunks:
		var batch := MultiMesh.new()
		batch.mesh = BoxMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.instance_count = ceili(float(count-total)/(chunks.size()-buffers.size()))
		var base := Vector3(chunk.x*128,0,chunk.z*128)
		for i in batch.instance_count:
			var pos := base + Vector3((i%256)*0.5,0,floori(i/256.0)*0.5)
			batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
		buffers.append(batch)
		total += batch.instance_count
	print("static ",JSON.stringify({"count":total,"chunks":buffers.size(),"setup_us":Time.get_ticks_usec()-start}))
	return total == count


func coordinate(recipe: Dictionary, player: Dictionary, count: int) -> bool:
	var director := Director.new()
	var live := {"nextId":125}
	director.reset(recipe,"assist",live)
	# Extend the admitted actor templates for this probe only. One shared squad
	# across all seven pads exercises actual perception, patrol and separation.
	var actors := []
	var i := 0
	while actors.size() < count:
		var pad: Dictionary = recipe.surfaces[i%7]
		var cell := floori(i/7.0)
		var actor: Dictionary = live.enemies[i%2].duplicate()
		actor.id = str(125+actors.size())
		actor.surface = pad.id
		actor.y = pad.y
		actor.x = pad.x + ((cell%16)*2-15)*256
		actor.z = pad.z + (floori(cell/16.0)*2-15)*256
		actor.mode = "patrol"
		actor.lostAt = 0
		actor.goalX = actor.x
		actor.goalZ = actor.z
		i += 1
		if Director.visible(actor,actor,recipe.solids):
			actors.append(actor)
	live.enemies = actors
	var start_hash := JSON.stringify(actors).sha256_text()
	var samples := []
	for tick in range(1,25):
		var start := Time.get_ticks_usec()
		director.coordinate(tick,player,{},live)
		samples.append(Time.get_ticks_usec()-start)
	var digest := JSON.stringify(actors).sha256_text()
	print("coordinate ",JSON.stringify({"count":actors.size(),"digest":digest,"us":samples}))
	return actors.size() == count and digest != start_hash and digest == EXPECTED[count]
