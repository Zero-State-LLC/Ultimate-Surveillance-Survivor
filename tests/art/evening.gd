extends SceneTree
## #24 U-15 A04/A14. Seek a copy of the Contracts view without advancing the kernel.
var failed := false
# Practical pool lamps in play: 8.0 at full strength times the brightest
# district lamp gain (Service Seam, 1.5). A hotter lamp blows out the pool.
const LAMP_LIMIT := 12.0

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
	var rig = game.city._weather
	var key: DirectionalLight3D = rig._sun
	var sky: Environment = rig._weather
	var frontage: ShaderMaterial = game.city._stream._unit.material
	var lamps := []
	for lamp: OmniLight3D in rig._lamps:
		lamps.append({"at":lamp.position,"colour":lamp.light_color,"energy":lamp.light_energy,
			"range":lamp.omni_range,"on":lamp.visible})
	# Everything the clock and the district grade present, except the shadow
	# angle, which reduced motion holds still on purpose.
	return {"sun":key.light_color,"power":key.light_energy,"sky":sky.background_color,
		"ambient":sky.ambient_light_color,"fill":sky.ambient_light_energy,
		"windows":frontage.get_shader_parameter("luminous"),
		"fog":sky.fog_light_color,"haze":sky.fog_density,"near":sky.fog_depth_begin,"far":sky.fog_depth_end,
		"mist":sky.volumetric_fog_density,"mist_colour":sky.volumetric_fog_albedo,"glow":sky.glow_intensity,
		"rim":rig._rim.light_color,"rim_power":rig._rim.light_energy,"lamps":lamps}

# The largest difference between two grades: colour channels and relative
# float change, so "two districts look the same" cannot pass on noise.
static func gap(a: Dictionary, b: Dictionary) -> float:
	var widest := 0.0
	for key in a:
		var x = a[key]
		var y = b[key]
		if x is String:
			x = Color(x)
			y = Color(y)
		if x is Color:
			widest = maxf(widest,maxf(absf(x.r-y.r),maxf(absf(x.g-y.g),absf(x.b-y.b))))
		elif x is float or x is int:
			widest = maxf(widest,absf(x-y)/maxf(maxf(absf(x),absf(y)),0.001))
	return widest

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
	# Encounter grade v2 (docs/art/CIVIC_PULSE_LIGHTING.md): every district owns
	# a distinct grade over the one shared clock. The table itself must keep the
	# districts apart; on each pad the presented grade is that district's row;
	# the grade is identical on both presets, keeps the clock's dusk-to-night
	# order at every hub and blends continuously between neighbouring hubs.
	var table: Array = preload("res://atmosphere.gd").DISTRICTS
	for i in table.size():
		for j in range(i+1,table.size()):
			check(gap(table[i],table[j])>=0.08,"districts %d and %d share a grade (gap %.3f)" % [i,j,gap(table[i],table[j])])
	var surfaces: Array = game.course.world.recipe.surfaces
	var graded := {}
	for preset in ["performance","high"]:
		game.quality = preset
		var seen := []
		for i in surfaces.size():
			var hub: Dictionary = surfaces[i]
			var early := sample(game,0,hub)
			var middle := sample(game,3600,hub)
			var late := sample(game,7200,hub)
			check(early.sun.r>early.sun.b and late.sun.b>late.sun.r,"clock tint order at %s %s" % [preset,hub.id])
			check(late.power<middle.power and middle.power<early.power,"clock power order at %s %s" % [preset,hub.id])
			check(late.sky.get_luminance()<early.sky.get_luminance(),"clock sky order at %s %s" % [preset,hub.id])
			check(late.windows>early.windows,"windows at %s %s" % [preset,hub.id])
			# Near fog and rim are the grade's own (the Phoenix harbour adds haze).
			check(absf(middle.near-table[i].near)<0.01 and gap({"rim":middle.rim},{"rim":Color(table[i].rim)})<0.002,
				"pad %s does not present its own grade" % hub.id)
			for other in seen:
				check(gap(other,middle)>=0.03,"district %s looks like another (gap %.4f)" % [hub.id,gap(other,middle)])
			seen.append(middle)
			if graded.has(hub.id):
				check(graded[hub.id]==middle,"preset changed district grade %s" % hub.id)
			graded[hub.id] = middle
			# In play, not at creation: night pools at the hub and the pylon
			# near the pad edge stay within the practical-lamp limit.
			var edge := hub.duplicate()
			edge.x += 20*256
			for lit in [late,sample(game,7200,edge)]:
				check(lit.rim_power<=1.0 and lit.glow<=0.45,"rim or glow too hot at %s" % hub.id)
				for lamp in lit.lamps:
					var c: Color = lamp.colour
					var neon_pink := c.r > c.g + 0.25 and c.b > c.g + 0.15
					check(not neon_pink and lamp.energy<=LAMP_LIMIT and lamp.range<=11.5,
						"night lamp %.2f at %s past the practical limit or neon" % [lamp.energy,hub.id])
	for i in surfaces.size()-1:
		var a: Dictionary = surfaces[i]
		var b: Dictionary = surfaces[i+1]
		var span := Vector3(b.x-a.x,b.y-a.y,b.z-a.z)
		var steps := int(ceil(span.length()/256.0))
		var last := sample(game,3600,a)
		for step in range(1,steps+1):
			var f := float(step)/steps
			var probe := {"id":a.id if f<0.5 else b.id,"x":a.x+int(span.x*f),"y":a.y+int(span.y*f),"z":a.z+int(span.z*f)}
			var now := sample(game,3600,probe)
			var jump := maxf(absf(now.sky.get_luminance()-last.sky.get_luminance()),
				maxf(absf(now.power-last.power),absf(now.ambient.get_luminance()*now.fill-last.ambient.get_luminance()*last.fill)))
			check(jump<0.03,"grade stepped %.3f between %s and %s at %.2f" % [jump,a.id,b.id,f])
			last = now
	check(game.course.kernel.digest()==digest,"presentation changed simulation")
	check(game.reset() and game.course.clock()==0 and sample(game,0)==dusk,"retry failed to restore dusk")
	# Regression: staged lab/encounter/atmosphere.gd uses Civic Seam calibrated moods (no cyberpunk neon lamps).
	var rig = preload("res://atmosphere.gd").new()
	root.add_child(rig)
	check(rig._weather.glow_intensity <= 0.35 and rig._weather.tonemap_exposure <= 1.12,
		"atmosphere baseline exposure/glow calibrated to Civic Seam lighting bible")
	for hex in rig.ACCENTS:
		check(Color(hex).s <= 0.72, "district accent stays on muted Civic Seam palette: " + hex)
	for i in rig.MOODS.size():
		check(rig.set_district(i, Vector3.ZERO, true) == rig.MOODS[i], "district mood index " + str(i))
	rig.queue_free()
	await game.silence()
	if not failed:
		print("PASS evening")
	quit(int(failed))
