extends RefCounted
## #24 U-15 A04 A14. One sky for the entire encounter, including return trips.
## The frozen district study owns the nodes. Override its sample moods only here.
const NIGHT_TICK := 7200
const CORNERS := [Vector3(-6.7,3.2,6.7),Vector3(6.7,3.2,-6.7),
	Vector3(6.7,3.2,6.7),Vector3(-6.7,3.2,-6.7)]
# Muted Civic Seam motivated practical street lamps (docs/art/LIGHTING_BIBLE.md); zero cyberpunk neon.
const PRACTICAL := ["c8a272","8eaab8","c4aa82","8ca4ab","7daab8","b88474","88adaa"]

static func present(city, tick: int, reduced: bool) -> String:
	var t := clampf(float(tick)/NIGHT_TICK,0,1)
	var afterglow := smoothstep(0.0,0.57,t)
	var blue_hour := smoothstep(0.36,1.0,t)
	var lamps := smoothstep(0.04,0.68,t)
	var rig = city._weather
	var sky: Environment = rig._weather
	var key: DirectionalLight3D = rig._sun
	# Lower the apricot key, then let cool light take over the same shadow map.
	key.light_color = Color("ff995c").lerp(Color("ff7991"),afterglow).lerp(Color("9dbdff"),blue_hour)
	key.light_energy = lerpf(1.38,0.52,afterglow)-0.16*blue_hour
	key.rotation_degrees = Vector3(-25,-49,0) if reduced else Vector3(-25+11*afterglow-26*blue_hour,-49-18*smoothstep(0,1,t),0)
	sky.background_color = Color("c76b74").lerp(Color("594574"),afterglow).lerp(Color("0c1736"),blue_hour)
	sky.ambient_light_color = Color("a093c4").lerp(Color("8586cb"),afterglow).lerp(Color("637ebd"),blue_hour)
	sky.ambient_light_energy = 0.83-0.30*smoothstep(0,1,t)
	sky.fog_light_color = sky.background_color
	sky.fog_density = 0.0022-0.0009*blue_hour
	sky.glow_intensity = 0.30+0.14*lamps
	city._stream._unit.material.set_shader_parameter("luminous",0.32+1.22*lamps)
	var index: int = rig._index
	var pad: Dictionary = city._world.recipe.surfaces[index]
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var delta: Vector3 = city._actor.position-hub
	_lights(rig._lamps,index,hub,delta,lamps)
	return "night" if t>=1 else ("twilight" if t>=0.4 else "dusk")

static func _lights(pool: Array, index: int, hub: Vector3, delta: Vector3, strength: float):
	# Keep pools in world space. Fade the four intersections before reusing
	# them in the next district. The fifth light picks out the approach pylon.
	var x := absf(delta.x)
	var z := absf(delta.z)
	var edge := maxf(x,z)
	var axis := Vector3.RIGHT*signf(delta.x) if x>z else Vector3.BACK*signf(delta.z)
	var fade := 1.0-smoothstep(23,29,edge)
	for i in pool.size():
		var lamp: OmniLight3D = pool[i]
		var pylon := i==4
		var warm := i==0 or i==1 or pylon
		var offset: Vector3 = axis*24.6+Vector3.UP*4.9 if pylon else CORNERS[i]
		lamp.position = hub+offset
		lamp.light_color = Color("ffb866") if warm else Color(PRACTICAL[index])
		lamp.omni_range = 11.5 if pylon else 9.0
		lamp.omni_attenuation = 1.45
		var gain := (0.10+0.78*strength)*fade
		if pylon:
			gain *= smoothstep(4,14,absf(x-z))
		lamp.light_energy = gain*(7.2 if pylon else 3.2)
		lamp.visible = lamp.light_energy>0.001
