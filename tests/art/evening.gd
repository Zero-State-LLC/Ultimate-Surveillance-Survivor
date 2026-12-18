extends SceneTree
## #24 U-15 A04/A14. Seek a copy of the Contracts view without advancing the kernel.
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, reason: String):
	if not ok:
		print("FAIL evening ",reason)
		failed = true

func sample(game, tick: int, hub: Dictionary = {}) -> Dictionary:
	var original: Dictionary = game.course.state
	var frame := original.duplicate(true)
	frame.tick = tick
	if hub:
		frame.player.surface = hub.id
		for axis in ["x","y","z"]:
			frame.player[axis] = hub[axis]
	var saved := frame.duplicate(true)
	game.course.state = frame
	game._show_state()
	check(game.course.state == saved,"presentation changed snapshot at %d" % tick)
	game.course.state = original
	var key: DirectionalLight3D = game.city._weather._sun
	var sky: Environment = game.city._weather._weather
	var frontage: ShaderMaterial = game.city._stream._unit.material
	return {"sun":key.light_color,"power":key.light_energy,"sky":sky.background_color,
		"ambient":sky.ambient_light_color,"fill":sky.ambient_light_energy,
		"windows":frontage.get_shader_parameter("luminous")}

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	game.contracts = true
	game.network = true
	if not game.reset():
		quit(1)
		return
	var digest: String = game.course.kernel.digest()
	var dusk := sample(game,0)
	var twilight := sample(game,3600)
	var night := sample(game,7200)
	check(dusk.sun.r>dusk.sun.g and dusk.sun.g>dusk.sun.b and dusk.sun.b<0.7,"warm opening")
	check(night.sun.b>night.sun.r and night.power<dusk.power,"cool night")
	check(twilight.sun!=dusk.sun and twilight.sun!=night.sun,"twilight missing")
	check(night.sky.get_luminance()<dusk.sky.get_luminance(),"sky still bright")
	check(night.ambient.get_luminance()*night.fill<dusk.ambient.get_luminance()*dusk.fill,"ambient still bright")
	check(night.windows>dusk.windows,"windows did not light up")
	var previous := dusk
	for tick in range(60,7201,60):
		var now := sample(game,tick)
		check(absf(now.sky.get_luminance()-previous.sky.get_luminance())<0.05,"sky jumped at %d" % tick)
		previous = now
	game.reduced = true
	check(sample(game,0)==dusk,"reduced dusk")
	var angle: Vector3 = game.city._weather._sun.rotation
	check(sample(game,7200)==night,"reduced night")
	check(game.city._weather._sun.rotation.is_equal_approx(angle),"moving shadows in reduced mode")
	game.reduced = false
	check(sample(game,24000)==night,"night did not hold")
	check(sample(game,3600)==twilight and sample(game,3600)==twilight,"seek or paused frame drift")
	for preset in ["performance","high"]:
		game.quality = preset
		for hub in game.course.world.recipe.surfaces:
			check(sample(game,3600,hub)==twilight,"district changed sky in %s %s" % [preset,hub.id])
	check(game.course.kernel.digest()==digest,"presentation changed simulation")
	check(game.reset() and game.course.clock()==0 and sample(game,0)==dusk,"retry failed to restore dusk")
	# Regression: standalone lab/districts/atmosphere.gd uses Civic Seam calibrated moods (no cyberpunk neon lamps).
	var rig = preload("res://atmosphere.gd").new()
	root.add_child(rig)
	check(rig._weather.glow_intensity <= 0.35 and rig._weather.tonemap_exposure <= 1.12,
		"atmosphere baseline exposure/glow calibrated to Civic Seam lighting bible")
	for hex in rig.ACCENTS:
		check(Color(hex).s <= 0.72, "district accent stays on muted Civic Seam palette: " + hex)
	for lamp: OmniLight3D in rig._lamps:
		var c := lamp.light_color
		var neon_pink := c.r > c.g + 0.25 and c.b > c.g + 0.15
		check(not neon_pink and lamp.light_energy <= 2.8,
			"atmosphere practical lamps avoid hot-pink neon and stay restrained")
	for i in rig.MOODS.size():
		check(rig.set_district(i, Vector3.ZERO, true) == rig.MOODS[i], "district mood index " + str(i))
	rig.queue_free()
	await game.silence()
	if not failed:
		print("PASS evening")
	quit(int(failed))
