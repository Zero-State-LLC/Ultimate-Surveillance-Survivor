extends RefCounted
## #24 U-15 A04 A14. One evening clock for the entire encounter, including
## return trips, graded per district (encounter grade v2,
## docs/art/CIVIC_PULSE_LIGHTING.md). The clock sets the time of day; the
## courier's position blends the district grade (atmosphere.gd DISTRICTS),
## continuously across pad boundaries. The frozen district study owns the
## nodes. Override its sample moods only here.
const NIGHT_TICK := 7200
# Pool lamps hang under the span-wire pendants (atmosphere.gd span()).
const CORNERS := [Vector3(-6.7,5.3,6.7),Vector3(6.7,5.3,-6.7),
	Vector3(6.7,5.3,6.7),Vector3(-6.7,5.3,-6.7)]
const PYLON := Color("ffb866")
# Depth fog closes this many metres past its start (grade.near).
const FOG_SPAN := 34.0
# The baseline dropped the fill by 0.21 from dusk to night.
const NIGHT_FILL_DROP := 0.45

static func present(city, tick: int, reduced: bool) -> String:
	var t := clampf(float(tick)/NIGHT_TICK,0,1)
	var afterglow := smoothstep(0.0,0.57,t)
	var blue_hour := smoothstep(0.36,1.0,t)
	var lamps := smoothstep(0.04,0.68,t)
	var rig = city._weather
	rig.dress(city)
	rig.mist_at(tick,reduced)
	var sky: Environment = rig._weather
	var key: DirectionalLight3D = rig._sun
	var at: Vector3 = city._actor.position
	var grade: Dictionary = rig.mood(at)
	# Lower the apricot key, then let cool light take over the same shadow map.
	# The clock's key and fill levels are the Civic Seam baseline's; the
	# district gains average 1.0 and only move value between districts.
	var sun := Color("ffe0a9").lerp(Color("deb394"),afterglow).lerp(Color("a8c3dd"),blue_hour)
	_put(key,&"light_color",sun*grade.key)
	_put(key,&"light_energy",(lerpf(1.015,0.65,afterglow)-0.19*blue_hour)*grade.key_gain)
	_put(key,&"rotation_degrees",Vector3(-25,-49,0) if reduced else Vector3(-25+11*afterglow-26*blue_hour,-49-18*smoothstep(0,1,t),0))
	# The district owns its depth colour; the clock darkens it toward night.
	var clock_sky := Color("926d61").lerp(Color("635c68"),afterglow).lerp(Color("162837"),blue_hour)
	var depth: Color = grade.fog*lerpf(1.0,0.5,blue_hour)
	var background := clock_sky.lerp(depth,grade.mix)
	_put(sky,&"background_color",background)
	var fill := Color("a0a8b6").lerp(Color("8c9bb1"),afterglow).lerp(Color("788ca2"),blue_hour)
	_put(sky,&"ambient_light_color",fill*grade.fill)
	# Dusk fill is the baseline's. The night end drops further than the
	# baseline (0.43 against 0.67) so the pools carry the play area; that is
	# the one global level change, measured in docs/art/CIVIC_PULSE_LIGHTING.md.
	_put(sky,&"ambient_light_energy",(0.88-NIGHT_FILL_DROP*smoothstep(0,1,t))*grade.fill_gain)
	# Depth fog starts past the courier (29.5 m from the eye) and closes within
	# the frame, so the far streets fall into a murk darker than the dusk sky
	# while the play radius stays clear. At night the haze keeps a floor:
	# distance silhouettes the massing, never black.
	var murk := background.darkened(0.45*(1.0-blue_hour)).lightened(0.08*blue_hour)
	var harbor := 0.0
	var index: int = rig._index
	var pad: Dictionary = city._world.recipe.surfaces[index]
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var delta: Vector3 = at-hub
	# The shared sky and night clock stay continuous. Cool, luminous
	# harbor fog supplies the first hint of morning along the sea wall.
	if index == 6:
		harbor = blue_hour*smoothstep(-32.0,-19.0,delta.x)
		var mist := Color("689dbb") if city._world.recipe.has("strips") else Color("849eac")
		murk = murk.lerp(mist,harbor*0.6)
	_put(sky,&"fog_light_color",murk)
	_put(sky,&"fog_density",minf(grade.haze+0.1*harbor,1.0))
	_put(sky,&"fog_depth_begin",grade.near)
	_put(sky,&"fog_depth_end",grade.near+FOG_SPAN)
	_put(sky,&"glow_intensity",0.30+0.14*lamps)
	_put(rig._rim,&"light_color",grade.rim)
	_put(rig._rim,&"light_energy",grade.rim_gain*(0.7+0.5*blue_hour))
	var frontage: ShaderMaterial = city._stream._unit.material
	var luminous: float = (0.34+0.39*lamps)*grade.glass
	if frontage.get_shader_parameter("luminous") != luminous:
		frontage.set_shader_parameter("luminous",luminous)
	rig.lamp_level(lamps)
	# High only: a thin lit haze so lamps carry halos. At most about 24 %
	# extinction over the 30 m to the courier (Phoenix), 6 to 19 % elsewhere.
	_put(sky,&"volumetric_fog_density",0.004*grade.haze*grade.mist)
	_put(sky,&"volumetric_fog_albedo",murk.lightened(0.25))
	_lights(rig._lamps,index,hub,delta,lamps,grade)
	return "night" if t>=1 else ("twilight" if t>=0.4 else "dusk")

static func _lights(pool: Array, index: int, hub: Vector3, delta: Vector3, strength: float, grade: Dictionary):
	# Keep pools in world space. Fade the four intersections before reusing
	# them in the next district. The fifth light picks out the approach pylon.
	var x := absf(delta.x)
	var z := absf(delta.z)
	var edge := maxf(x,z)
	var axis := Vector3.RIGHT*signf(delta.x) if x>z else Vector3.BACK*signf(delta.z)
	var fade := 1.0-smoothstep(23,29,edge)
	var district: Dictionary = preload("res://atmosphere.gd").grades()[index]
	for i in pool.size():
		var lamp: OmniLight3D = pool[i]
		var pylon := i==4
		var offset: Vector3 = axis*24.6+Vector3.UP*4.9 if pylon else CORNERS[i]
		_put(lamp,&"position",hub+offset)
		# Pools match the pendant lens above them; the pylon stays warm.
		_put(lamp,&"light_color",PYLON if pylon else district.lamp)
		# Corner pools stay tight around the pad, so the streets beyond fall dark.
		_put(lamp,&"omni_range",11.5 if pylon else 9.0)
		_put(lamp,&"omni_attenuation",1.35 if pylon else 1.6)
		var gain: float = (0.25+0.75*strength)*fade*grade.lamp_gain
		if pylon:
			gain *= smoothstep(4,14,absf(x-z))
		_put(lamp,&"light_energy",gain*(7.2 if pylon else 8.0))
		_put(lamp,&"visible",lamp.light_energy>0.001)

# Push a value to the renderer only when it changed (the grade and clock hold
# still whenever the courier and the tick do).
static func _put(target: Object, property: StringName, value):
	if target.get(property) != value:
		target.set(property, value)
