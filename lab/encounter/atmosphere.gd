extends Node3D
## Civic Pulse district light, encounter grade v2 (docs/art/CIVIC_PULSE_LIGHTING.md).
## Darkness comes from where light falls, not from exposure: the tonemap and
## the clock's average key and fill match the Civic Seam baseline; districts
## redistribute value around that average, and depth fog, dark upper storeys
## and roofs, local pools under visible fixtures, a cool rim from beyond the
## subject and wet specular shape the frame. Presentation only; reads poses.
const WATER_LEVEL := -4.0
const MOODS := ["clear","overcast","stone","wet","night","dusk","harbor"]
# Civic Seam district accents (cover trim, paving edges); muted, zero neon.
const ACCENTS := ["b4674a","c29a48","4b857e","c6764c","4f9fb2","b55c58","6fa39a"]
# Per-district grade layered on the shared evening clock in evening.gd.
# key/fill tint the clock's key and sky fill (hue only: grades() scales them to
# unit luminance) and the gains set the district's value; each gain column
# averages 1.0, so grading redistributes the baseline's light rather than
# lowering it (docs/art/CIVIC_PULSE_LIGHTING.md). fog is the district's
# depth colour at dusk (mix: share over the clock sky); haze is the depth fog
# ceiling and near its start in metres from the eye (the eye sits 29.5 m from
# the courier, so the play radius stays clear); lamp is the span-wire pool
# colour; glass scales lit windows; rim is the back light from beyond the actor;
# mist scales the volumetric haze that carries the lamp halos (high preset only).
const DISTRICTS := [
	# Residential Wedge: golden-slate dusk, warm sconces against slate fog.
	{"key":"fff0d8","key_gain":1.0,"fill":"f2ebe2","fill_gain":1.0,"fog":"3d3a3c","mix":0.45,
	 "haze":0.6,"near":36.0,"lamp":"ffb866","lamp_gain":1.0,"glass":1.15,"rim":"9fb2c8","rim_gain":0.4,"mist":1.0},
	# Transit Cut: cool fog-veiled coastal overcast, mercury lamps on the wires.
	{"key":"dfe9f5","key_gain":0.75,"fill":"dbe8f2","fill_gain":1.15,"fog":"56646c","mix":0.65,
	 "haze":0.82,"near":32.0,"lamp":"d2e0e2","lamp_gain":0.9,"glass":0.8,"rim":"b3c4d1","rim_gain":0.45,"mist":2.2},
	# Civic Plaza: raking civic key, deep shadow, brass lanterns.
	{"key":"fff1dc","key_gain":1.25,"fill":"e6e9ee","fill_gain":0.8,"fog":"30343a","mix":0.4,
	 "haze":0.5,"near":38.0,"lamp":"ffc47e","lamp_gain":0.95,"glass":1.0,"rim":"c4cbd3","rim_gain":0.42,"mist":1.0},
	# Service Seam: blue-slate downpour under sodium.
	{"key":"c4d4ee","key_gain":0.8,"fill":"c8d6ec","fill_gain":1.0,"fog":"1f2a34","mix":0.65,
	 "haze":0.72,"near":32.0,"lamp":"ff9d45","lamp_gain":1.5,"glass":1.25,"rim":"86a2bc","rim_gain":0.5,"mist":1.6},
	# Grid Junction: foggy civic night, cold white pendants on wet steel.
	{"key":"ccdcef","key_gain":0.9,"fill":"cad9ea","fill_gain":1.0,"fog":"1b2630","mix":0.72,
	 "haze":0.78,"near":32.0,"lamp":"e2eaee","lamp_gain":1.15,"glass":0.9,"rim":"93b3bf","rim_gain":0.55,"mist":1.4},
	# Authority Court: plum fog, amber court lamps, dramatic key.
	{"key":"ffe2cf","key_gain":1.3,"fill":"ecdcef","fill_gain":0.85,"fog":"2f2632","mix":0.55,
	 "haze":0.62,"near":34.0,"lamp":"ffb057","lamp_gain":1.3,"glass":1.15,"rim":"b8a7bd","rim_gain":0.42,"mist":1.0},
	# Phoenix Steps: misty blue-hour harbor, phoenix-gold bollards.
	{"key":"d9e7f5","key_gain":1.0,"fill":"e3edf7","fill_gain":1.2,"fog":"4c6170","mix":0.62,
	 "haze":0.86,"near":27.0,"lamp":"f2b65c","lamp_gain":0.95,"glass":0.8,"rim":"b8cad6","rim_gain":0.5,"mist":2.6},
]
# Hub blend width in metres. Moods cross over between pads, never on one.
const SOFT := 6.0
# The rim travels from beyond the actor toward the eye, nearly level, so it
# catches silhouettes and barely grazes the street (sin 6 degrees is 0.1).
const RIM_PITCH := 6.0
const PAVING := preload("res://pavement.gdshader")
var _sun := DirectionalLight3D.new()
var _rim := DirectionalLight3D.new()
var _weather := Environment.new()
var _index := -1
var _lamps: Array[OmniLight3D] = []
var _hubs := PackedVector2Array()

func _ready():
	var outer := WorldEnvironment.new()
	_weather.background_mode = Environment.BG_COLOR
	_weather.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# The Civic Seam baseline curve and exposure, unchanged.
	_weather.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_weather.tonemap_exposure = 1.04
	_weather.tonemap_white = 4.5
	_weather.fog_enabled = true
	_weather.fog_mode = Environment.FOG_MODE_DEPTH
	_weather.fog_depth_begin = 34.0
	_weather.fog_depth_end = 96.0
	_weather.fog_depth_curve = 1.35
	_weather.fog_density = 0.6
	_weather.fog_sky_affect = 0
	_weather.volumetric_fog_length = 64.0
	_weather.volumetric_fog_anisotropy = 0.55
	_weather.volumetric_fog_density = 0.0
	_weather.glow_enabled = true
	_weather.glow_intensity = 0.3
	_weather.glow_hdr_threshold = 1.05
	_weather.glow_bloom = 0.02
	_weather.ssao_enabled = true
	_weather.ssao_radius = 1.0
	_weather.ssao_intensity = 1.6
	_weather.ssr_max_steps = 48
	_weather.ssr_fade_out = 1.6
	_weather.ssr_depth_tolerance = 0.3
	outer.environment = _weather
	add_child(outer)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 78
	_sun.light_angular_distance = 0.6
	_sun.shadow_bias = 0.035
	_sun.light_volumetric_fog_energy = 0.2
	add_child(_sun)
	var pitch := deg_to_rad(RIM_PITCH)
	var toward := Vector3(1,0,2).normalized()*cos(pitch)+Vector3.DOWN*sin(pitch)
	_rim.basis = Basis.looking_at(toward,Vector3.UP)
	_rim.light_color = Color(DISTRICTS[0].rim)
	_rim.light_energy = DISTRICTS[0].rim_gain
	_rim.light_specular = 0.6
	_rim.light_volumetric_fog_energy = 0.0
	_rim.shadow_enabled = false
	add_child(_rim)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(650,650)
	water.mesh = plane
	water.position = Vector3(68,WATER_LEVEL,0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shore.gdshader")
	water.material_override = mat
	add_child(water)
	for i in 5:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 11.5
		lamp.omni_attenuation = 1.35
		lamp.light_energy = 2.2
		lamp.light_color = Color(DISTRICTS[i].lamp)
		lamp.light_volumetric_fog_energy = 2.4
		lamp.shadow_enabled = false
		# Born hidden; evening.gd places and shows it. A pool lamp that is
		# visible at the origin before its first placement trips Godot
		# 4.7.2's "indexing did not unpair geometries from light" on reset.
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)

func pave(tiles: Dictionary, recipe := {}):
	var asphalt := Shader.new()
	asphalt.code = SURFACE
	var i := 0
	_hubs.clear()
	_mood_at = Vector3.INF
	var civic: bool = recipe.has("strips")
	for id in tiles:
		var node: MeshInstance3D = tiles[id]
		var material := ShaderMaterial.new()
		material.shader = asphalt if i==0 or civic else PAVING
		if civic:
			material.set_shader_parameter("city_finish",true)
			# Ground contact shadows come from the compiled, permanent foundations.
			# Gates disappear and are never baked into the paving.
			var feet := PackedVector4Array()
			for solid in recipe.solids:
				if solid.surface != id or solid.kind not in ["mount","column"]: continue
				var center := Vector2(solid.x0+solid.x1,solid.z0+solid.z1)/512.0
				center -= Vector2(node.position.x,node.position.z)
				var footprint := Vector4(center.x,center.y,(solid.x1-solid.x0)/512.0,(solid.z1-solid.z0)/512.0)
				feet.append(footprint)
				if solid.id=="64":material.set_shader_parameter("intake",footprint)
			while feet.size()<4: feet.append(Vector4(64,64,0,0))
			material.set_shader_parameter("foundations",feet)
		material.set_shader_parameter("district",i)
		material.set_shader_parameter("accent",Color(ACCENTS[i]))
		node.material_override = material
		_hubs.append(Vector2(node.position.x,node.position.z))
		i += 1

# Quality toggles only. The evening clock and mood() own colour every frame.
func set_district(index: int, _hub: Vector3, high: bool) -> String:
	if _weather.ssao_enabled != high or _weather.ssr_enabled != high or _weather.volumetric_fog_enabled != high:
		_weather.ssao_enabled = high
		_weather.ssr_enabled = high
		_weather.volumetric_fog_enabled = high
	_index = index
	return MOODS[index]

# District weights at a world point: a soft nearest-hub partition that is
# continuous everywhere. On a pad its own district holds all but about 0.005 %
# of the weight (the next hub is far more than SOFT metres further away).
func weights(at: Vector3) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(DISTRICTS.size())
	if _hubs.size() != DISTRICTS.size():
		result[maxi(_index,0)] = 1.0
		return result
	var point := Vector2(at.x,at.z)
	var nearest := INF
	for hub in _hubs:
		nearest = minf(nearest,point.distance_to(hub))
	var total := 0.0
	for i in _hubs.size():
		result[i] = exp(-(point.distance_to(_hubs[i])-nearest)/SOFT)
		total += result[i]
	for i in result.size():
		result[i] /= total
	return result

# DISTRICTS parsed once: colours as Color, key and fill at unit luminance.
static var _grades: Array[Dictionary] = []
static func grades() -> Array[Dictionary]:
	if _grades.is_empty():
		for row: Dictionary in DISTRICTS:
			var grade := {}
			for key in row:
				var value = row[key]
				if value is String:
					value = Color(value)
					if key == "key" or key == "fill":
						value = Color(value/value.get_luminance(),1.0)
				grade[key] = value
			_grades.append(grade)
	return _grades

var _mood_at := Vector3.INF
var _mood := {}
func mood(at: Vector3) -> Dictionary:
	if at == _mood_at and _hubs.size() == DISTRICTS.size():
		return _mood
	var w := weights(at)
	var rows := grades()
	var blend := {}
	for key in rows[0]:
		var sum = Color(0,0,0,0) if rows[0][key] is Color else 0.0
		for i in w.size():
			if w[i] > 0.0:
				sum += rows[i][key]*w[i]
		blend[key] = sum
	_mood_at = at
	_mood = blend
	return blend

# A new presentation root owns a fresh set of solids even on same-seed retry.
var _finish: ShaderMaterial
var _overhead: ShaderMaterial

func dress(city):
	var streets: ShaderMaterial = city._stream._unit.material
	var sight: Vector3 = city._camera.position-city._actor.position
	var ray := Vector2(sight.x,sight.z)/maxf(sight.y,0.1)
	if not _finish:
		_install_kit(city,streets)
	streets.set_shader_parameter("ray",ray)
	for material in [_finish,_overhead]:
		material.set_shader_parameter("ray",ray)
		material.set_shader_parameter("feet",city._actor.position)

# Short spans hang over the walkable district instead of adding new walls.
# Prefer dropping the whole span to hiding a threat in the dense study.
var _protection := PackedVector3Array()
func clear_span(actors: Array, surface: String):
	if not _overhead or not _overhead.get_shader_parameter("spans"):return
	if _protection.size()!=16:
		_protection.resize(16)
	var count := 0
	for actor in actors:
		if actor.hp<=0 or actor.surface!=surface:continue
		if count==16:
			count = -1
			break
		_protection[count] = Vector3(actor.x,actor.y,actor.z)/256.0
		count += 1
	_overhead.set_shader_parameter("count",count)
	if count>0:
		_overhead.set_shader_parameter("keep",_protection)

func lamp_level(level: float):
	if _overhead:
		_overhead.set_shader_parameter("lamp_level",level)

func _install_kit(city,streets: ShaderMaterial):
	var wall := Shader.new()
	wall.code = FRONTAGE
	streets.shader = wall
	streets.set_shader_parameter("feet",city._actor.position)
	var pad: Dictionary = city._world.recipe.surfaces[0]
	streets.set_shader_parameter("residential",Vector2(pad.x,pad.z)/256.0)
	var service: Dictionary = city._world.recipe.surfaces[3]
	streets.set_shader_parameter("service",Vector2(service.x,service.z)/256.0)
	_finish = ShaderMaterial.new()
	_finish.shader = Shader.new()
	_finish.shader.code = ENAMEL
	_overhead = ShaderMaterial.new()
	_overhead.shader = _finish.shader
	_overhead.set_shader_parameter("overhead",true)
	if city._world.recipe.has("strips"):
		_overhead.set_shader_parameter("spans",true)
		var streets_kit := preload("res://street_detail.gd")
		streets_kit.crossarms(self,city._world.recipe,_overhead)
		preload("res://transit.gd").waiting_room(streets_kit.Kit.new(),streets_kit.Kit.new(),streets_kit.Kit.new(),
			self,city._world.recipe,_finish,_overhead)
		preload("res://rain.gd").dispatch(streets_kit.Kit.new(),streets_kit.Kit.new(),
			self,city._world.recipe.surfaces[3],_finish,_overhead)
		preload("res://quay.gd").moorings(streets_kit.Kit.new(),self,city._world.recipe.surfaces[6],_finish,WATER_LEVEL)
	preload("res://street_detail.gd").dress(city,_finish)
	vent(city._world.recipe.get("screens",[]))
	var surfaces: Array = city._world.recipe.surfaces
	for i in surfaces.size():
		var hub := Vector3(surfaces[i].x,surfaces[i].y,surfaces[i].z)/256.0
		span(hub,Color(DISTRICTS[i].lamp),i)

# Span-wire luminaires: the visible fixtures for the evening pool lamps. Two
# sagging diagonals cross each hub; a pendant hangs above each corner pool
# (evening.gd CORNERS) and a municipal sensor pod watches the crossing.
const PENDANT := 5.6
const WIRE := Color("3b444b")
func span(hub: Vector3, glow: Color, index: int):
	var kit := preload("res://street_detail.gd").Kit.new()
	var civic: bool = _overhead.get_shader_parameter("spans")==true
	for s: int in [-1,1]:
		var a := Vector3(-23.2,7.9,-23.2*s)
		var b := Vector3(23.2,7.9,23.2*s)
		var mid := Vector3(0,7.25,0)
		# Rig the west guy to the upper storey on the hoist and the
		# waterfront. At standard eye height the lower chord would
		# cross both the perched birds and the ferry in silhouette.
		if civic and index in [3,6] and s<0:
			a.y = 14.78
		kit.beam(a,mid,0.022,0.022,WIRE,kit.CABLE)
		kit.beam(mid,b,0.022,0.022,WIRE,kit.CABLE)
		for t: int in [-1,1]:
			# A small cap and a lit globe: reads as a lamp from 45° above.
			var at := Vector3(6.7*t,0,6.7*t*s)
			var top := lerpf(mid.y,a.y if t<0 else b.y,6.7/23.2)
			kit.box(at.x,(top+PENDANT+0.3)*0.5,at.z,0.025,top-PENDANT-0.3,0.025,WIRE,kit.CABLE)
			if civic:
				kit.drum(Vector3(at.x,PENDANT+0.27,at.z),0.304,0.096,kit.IRON,kit.METAL,10)
				kit.drum(Vector3(at.x,PENDANT+0.332,at.z),0.177,0.071,kit.BRASS,kit.METAL,10)
				kit.drum(Vector3(at.x,PENDANT-0.182,at.z),0.129,0.079,kit.IRON,kit.METAL,8)
				for x in [-1,1]:
					kit.box(at.x+x*0.172,PENDANT+0.051,at.z,0.042,0.43,0.064,kit.IRON,kit.METAL)
			else:
				kit.drum(Vector3(at.x,PENDANT+0.27,at.z),0.12,0.07,WIRE,kit.METAL,8)
			for ring in 4:
				var y := PENDANT+0.2-ring*0.1
				var r: float = [0.11,0.17,0.17,0.11][ring]
				kit.drum(Vector3(at.x,y,at.z),r,0.1,glow,LAMP,10)
	if not civic and index not in [4,5]:
		# Grid and Court keep the crossing clear for their bosses' rings.
		kit.box(0,6.98,0,0.025,0.5,0.025,WIRE,kit.CABLE)
		kit.drum(Vector3(0,6.62,0),0.26,0.22,kit.IRON,kit.METAL,12)
		kit.drum(Vector3(0,6.42,0),0.2,0.18,kit.GLASS,kit.PANE,12)
		kit.box(0.21,6.58,0,0.045,0.045,0.045,Color("ffb238"),LAMP)
	var model: MeshInstance3D = kit.facade(self,hub,0,_overhead)
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.visibility_range_end = 110
# Kit finish for luminaire lenses (street_detail.gd Kit uses 0..5).
const LAMP := 6

const ENAMEL := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 feet;
uniform vec2 ray;
// Overhead fixtures clear the whole courier sightline, not only cables.
uniform bool overhead = false;
uniform bool spans = false;
uniform int count = 0;
uniform vec3 keep[16];
uniform float lamp_level = 1.0;
varying vec3 local;
varying vec3 axis;
varying vec3 point;
void vertex() {
	local = VERTEX;
	axis = NORMAL;
	point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1371,0.1021,0.1567));
	q += dot(q, q.zyx + 33.13);
	return fract((q.x + q.y) * q.z);
}
void fragment() {
	vec3 delta = point-feet;
	bool cable = UV.x>4.5 && UV.x<5.5;
	if ((cable || (overhead && delta.y>0.5)) && length(delta.xz-ray*delta.y)<3.4) discard;
	if (spans && overhead) {
		// Project through the eye to the feet plane. This protects the full
		// actor column, including the bell and the elevated scales.
		if (count<0 || CAMERA_POSITION_WORLD.y-point.y<.1) discard;
		float scale = (CAMERA_POSITION_WORLD.y-feet.y)/(CAMERA_POSITION_WORLD.y-point.y);
		vec2 foot = CAMERA_POSITION_WORLD.xz+(point.xz-CAMERA_POSITION_WORLD.xz)*scale;
		if (distance(foot,feet.xz)<6.25) discard;
		for (int i=0;i<count;i++) {
			if (distance(foot,keep[i].xz)<4.6) discard;
		}
	}
	vec2 uv = abs(axis.y)>0.6 ? local.xz : vec2((abs(axis.x)>0.6 ? local.z : local.x),local.y);
	float fleck = hash(floor(uv*19.0));
	float patina = sin(uv.x*5.3 + sin(uv.y*2.7))*sin(uv.y*3.22);
	float metal = float(UV.x>0.5 && UV.x<1.5);
	ALBEDO = COLOR.rgb*(0.94+0.12*fleck+0.08*patina);
	ROUGHNESS = mix(0.83,0.47+0.12*patina,metal);
	// Up-facing kit tops (warehouse roofs, cabinet lids) sit a value step below
	// the street, over a slate floor that keeps them from reading as holes.
	float lid = smoothstep(0.7,0.9,axis.y);
	ALBEDO = mix(ALBEDO,max(ALBEDO*0.55,vec3(0.05,0.055,0.065)),lid);
	ROUGHNESS = mix(ROUGHNESS,0.45,lid);
	METALLIC = metal*0.32;
	if (UV.x>1.5 && UV.x<3.5) {
		float pane = smoothstep(0.25,0.49,abs(fract(uv.x*0.7 - uv.y*0.4)-0.5));
		ROUGHNESS = 0.24;
		ALBEDO += vec3(0.032,0.048,0.066)*pane;
		if (UV.x>2.5) EMISSION = COLOR.rgb*(0.42+0.11*patina);
	}
	if (UV.x>3.5 && UV.x<4.5) {
		vec2 tile = uv/vec2(0.38,0.18);
		tile.x += 0.5*mod(floor(tile.y),2.0);
		vec2 edge = (0.5-abs(fract(tile)-0.5))*vec2(0.38,0.18);
		float joint = min(edge.x,edge.y);
		ALBEDO *= (0.69+0.47*hash(floor(tile)));
		ALBEDO = mix(vec3(0.21,0.16,0.14),ALBEDO,smoothstep(0.0,0.014,joint));
	}
	if (UV.x>5.5) {
		// Luminaire lens: the fixture behind a pool light. Blooms at night.
		ALBEDO = COLOR.rgb*0.3;
		ROUGHNESS = 0.4;
		METALLIC = 0.0;
		EMISSION = COLOR.rgb*(0.35+3.2*lamp_level);
	}
}
"""

# Encounter-only grade for the streamed boxes. Hide the two replaced lots by
# their instance centres. The cosmetic job tokens and cell ownership stay intact.
const FRONTAGE := """
shader_type spatial;
uniform vec3 feet;
uniform vec2 ray;
uniform vec2 residential;
uniform vec2 service;
uniform float luminous;
varying vec3 point;
varying vec3 axis;
void vertex() {
	vec2 cell = MODEL_MATRIX[3].xz-residential;
	vec2 loading = MODEL_MATRIX[3].xz-service;
	if ((cell.y < -24.0 && cell.y > -32.0 && abs(abs(cell.x)-14.0)<3.5) ||
	    (loading.y < -24.0 && loading.y > -32.0 && abs(abs(loading.x)-7.0)<3.5)) {
		VERTEX = vec3(0.0);
	}
	point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 delta = point-feet;
	if (delta.y>0.0 && length(delta.xz-ray*delta.y)<3.4) discard;
	vec3 tint = COLOR.rgb;
	float window = step(0.71,tint.r)*step(0.47,tint.g)*(1.0-step(0.26,tint.b));
	float grey = dot(tint,vec3(0.25,0.61,0.14));
	vec2 uv = vec2(abs(axis.x)>0.6 ? point.z : point.x,point.y);
	vec2 seam = abs(fract(uv*vec2(0.82,2.1))-0.5);
	float joint = smoothstep(0.44,0.5,max(seam.x,seam.y));
	float mottled = sin(uv.x*7.5+sin(uv.y*4.3))*sin(uv.y*4.7);
	// Street level holds the light; upper floors fall away into the dark.
	float storey = smoothstep(5.0,24.0,point.y-feet.y);
	ALBEDO = mix(vec3(grey),tint,0.42)*(0.6+0.045*mottled-0.09*joint)*(1.0-0.5*storey);
	// Roofs sit a value step below the street. Dark masonry and roofs keep a
	// slate floor, so night districts read as massing rather than black holes.
	float roof = smoothstep(0.7,0.9,axis.y);
	ALBEDO = max(ALBEDO*(1.0-0.45*roof),mix(vec3(0.045,0.05,0.06),vec3(0.06,0.065,0.075),roof));
	EMISSION = tint*luminous*window;
	ROUGHNESS = mix(0.76,0.42,roof);
}
"""

const SURFACE := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform int district;
uniform vec3 accent : source_color;
uniform bool city_finish = false;
uniform vec4 foundations[4];
uniform vec4 intake;
varying vec3 pos;
varying vec3 axis;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.131,0.123,0.149));
	q += dot(q, q.zyx + 31.15);
	return fract((q.x+q.y)*q.z);
}
float blur(vec2 p) {
	vec2 cell = floor(p);
	vec2 q = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),q.x),
	           mix(hash(cell+vec2(0,1)),hash(cell+vec2(1)),q.x),q.y);
}
float line(float d, float width) {
	float aa = clamp(fwidth(d)*0.54,0.005,0.05);
	return 1.0-smoothstep(width-aa,width+aa,abs(d));
}
float stripe(float p, float interval, float width) {
	return line(mod(p+interval*0.5,interval)-interval*0.5,width);
}
// Broad wet paint, paved borders and low-value joints carry shape while
// the high-contrast edges are reserved for the screen-space danger layer.
vec3 civic_stone(vec2 p, float patch, float grit, bool court) {
	vec2 a = abs(p);
	float seal = court ? max(a.x,a.y) : length(p);
	vec2 tile = vec2(2.0,1.4);
	float chisel = mod(floor(p.y/tile.y),2.0);
	vec2 bond = vec2(p.x+chisel,p.y);
	vec3 base = court ? vec3(.118,.099,.118) : vec3(.36,.325,.274);
	base *= .81+.28*hash(floor(bond/tile));
	float joint = max(stripe(bond.x,tile.x,.017),stripe(bond.y,tile.y,.017));
	base *= 1.0-.58*joint;
	float scratch = line(blur(p*.62)+.12*patch+.039*grit-.5,.006);
	base *= 1.0-.45*scratch*smoothstep(.35,.65,patch);
	float rim = line(seal-10.8,.59)+line(seal-17.2,1.06);
	vec3 stone = court ? vec3(.05,.037,.063) : vec3(.113,.133,.143);
	base = mix(base,stone*(.75+.26*patch),rim);
	float bronze = line(abs(seal-10.8)-.46,.037)+line(seal-10.8,.052)+line(seal-17.2,.053);
	if (court) {
		// Stair-step brass borders and ribbed fins around the inlaid dais.
		vec2 u = vec2(min(a.x,a.y),max(a.x,a.y));
		float fillet = floor(clamp((u.x-4.2)*1.45,0.0,3.0));
		float corner = u.y-8.4+fillet*.39;
		bronze += line(corner,.074)+line(corner+.24,.027);
		bronze += step(8.35,u.y)*step(u.y,10.39)*line(u.x-4.14,.36)*stripe(u.x,.24,.026);
	} else {
		// Two weathered bronze strings lead from the north portico.
		float spoke = abs(sin(atan(p.y,p.x+.001)*4.0))*seal;
		bronze += line(spoke-.29,.041)*step(3.9,seal)*step(seal,10.36);
		base *= 1.0-.31*line(seal-6.1,.125);
	}
	return mix(base,vec3(.55,.333,.147)*(.63+.46*grit),clamp(bronze,0.0,.81));
}

vec3 tramway(vec2 p,float patch,float grit) {
	// A curved approach winds down the crossing into the transverse rails.
	float bend = smoothstep(-11.0,-2.0,p.y);
	float offset = p.x+2.45-bend*7.6;
	float curb = abs(offset);
	float trunk = min(curb,abs(p.y));
	float way = abs(p.y);
	float seam = max(stripe(p.x,1.48,.014),stripe(p.y,1.48,.017));
	vec3 stone = vec3(.263,.255,.233)*(.84+.23*hash(floor(p/1.48)))*(1.0-.63*seam);
	vec3 road = vec3(.083,.094,.098);
	vec3 base = mix(road,stone,smoothstep(5.0,5.14,trunk));
	base *= 1.0-.6*line(trunk-4.99,.115);
	base = mix(base,vec3(.31,.29,.27),line(trunk-5.23,.135));
	base = mix(base,vec3(.42,.389,.324),line(trunk-4.59,.047)*(.61+.39*grit));
	float across = abs(way-2.18);
	float track = min(curb,across);
	float bedding = line(track,1.71);
	// The longitudinal railway is flush and passable. Only the charge lane
	// painted by the actual forecast indicates an imminent attack.
	float setts = max(stripe(p.x+.194*mod(floor(p.y*4.7),2.0),.384,.011),stripe(p.y,.213,.012));
	base = mix(base,vec3(.211,.115,.087)*(.8+.34*patch)*(1.0-.32*setts),bedding*.88);
	float flange = abs(track-.87);
	float tie = stripe(mix(p.y,p.x,step(across,curb)),.86,.086);
	base = mix(base,vec3(.092,.069,.061),tie*line(track,1.19)*.76);
	base = mix(base,vec3(.019,.021,.028),line(flange,.202));
	base = mix(base,vec3(.233,.198,.157),line(flange-.183,.03)*tie);
	base = mix(base,vec3(.29,.308,.322),line(flange,.077));
	base = mix(base,vec3(.63,.627,.59),line(track-.818,.018));
	// Deliberately broken sleepers and two bands of faded road paint.
	float marks = line(way-8.85,1.08)*stripe(curb,.74,.181)*step(curb,4.55);
	marks += line(abs(p.x)-8.85,1.08)*stripe(way,.74,.181)*step(way,4.55);
	// Fine, broken shadows of the two insulated span wires. Keep the shared
	// charge strip clear at y = -15.5 and avoid a second rail highlight.
	float wire = line(abs(p.y+21.70-0.027*p.x)-0.162,.042)*step(-23.0,p.x)*step(p.x,8.0);
	base = mix(base,vec3(.54,.519,.433),marks*(1.0-smoothstep(.4,1.0,bedding))*(.55+.4*grit));
	return base*(1.0-.30*wire*(.63+.37*patch));
}

vec3 service(vec2 p,float grit,float patch) {
	float lane = abs(p.x);
	float wall = smoothstep(4.55,4.59,lane);
	vec2 bond = vec2(p.x+.228*mod(floor(p.y/.21),2.0),p.y);
	vec3 brick = vec3(.148,.077,.057)*(.67+.67*hash(floor(bond/vec2(.455,.21))));
	brick *= 1.0-.6*max(stripe(bond.x,.455,.012),stripe(bond.y,.21,.012));
	vec3 road = vec3(.064,.083,.105);
	vec3 base = mix(road,brick,wall);
	base = mix(base,vec3(.191,.19,.178),line(lane-4.76,.171)*(1.0-.47*stripe(p.y,1.52,.022)));
	// Loading-bay aprons, paired iron gutter channels and repair trenches.
	float bay = line(lane-9.1,3.91)*stripe(p.y,10.0,3.15);
	vec3 cement = vec3(.139,.15,.159);
	base = mix(base,cement*(.6+.41*patch),bay*(1.0-.55*max(stripe(p.x,1.64,.022),stripe(p.y,2.0,.024))));
	base *= 1.0-.36*line(lane-2.1,.24);
	vec3 grate = vec3(.039,.052,.058)*(.44+1.61*stripe(p.y,.197,.06));
	base = mix(base,grate,line(lane-4.2,.223));
	base *= 1.0-.49*line(abs(lane-4.2)-.216,.035);
	float hatch = line(lane-3.64,.301)*stripe(p.y+lane,.886,.199);
	hatch += line(abs(lane-3.64)-.294,.038);
	hatch += line(lane-7.63,2.39)*stripe(p.y+3.12,10.0,.075);
	// Limited box at the north arrival leaves the central lane clear.
	hatch += line(lane,3.28)*line(p.y+17.1,3.59)*max(stripe(p.y+p.x,2.41,.061),stripe(p.y-p.x,2.41,.061));
	return mix(base,vec3(.685,.393,.096),clamp(hatch*(.48+.47*grit),0.0,.77));
}

vec3 junction(vec2 p,float patch,float grit) {
	vec2 a=abs(p);
	float lane=min(a.x,a.y);
	float lengthwise=max(a.x,a.y);
	vec3 road = vec3(.066,.081,.096)*(.81+.36*hash(floor(p/2.0)));
	road *= 1.0-.38*max(stripe(p.x,2.0,.016),stripe(p.y,2.0,.016));
	vec3 base=mix(road,vec3(.025,.033,.043),line(lane-4.1,.384));
	base=mix(base,vec3(.269,.285,.289),line(abs(lane-4.1)-.415,.045));
	float crosswalk = stripe(lane,.76,.165)*line(lengthwise-8.18,.86)*step(lane,3.71);
	base=mix(base,vec3(.34,.341,.328),crosswalk*grit);
	base=mix(base,vec3(.049,.108,.122),line(abs(lane-4.1)-.18,.042));
	float studs=line(abs(lane-4.1)-.31,.053)*stripe(lengthwise,1.16,.06);
	return mix(base,vec3(.371,.306,.216),studs)*(.93+.28*patch);
}

vec3 pier(vec2 p,float patch,float grit) {
	float plank = floor(p.y*3.14);
	vec2 st = vec2(p.x+plank*1.85,p.y);
	float vein = .52+.48*blur(st*vec2(.47,26.0)+patch*.83);
	vec3 base = mix(vec3(.187,.116,.079),vec3(.389,.281,.196),hash(floor(st*vec2(.25,3.14))));
	base *= vein*(1.0-.74*max(stripe(st.x,4.0,.016),stripe(st.y,1.0/3.14,.012)));
	// Salt catches the raised grain. Break the varnish at board ends.
	float grain = stripe(p.y+patch*.021,1./3.14,.029);
	base = mix(base,vec3(.229,.207,.181),grain*(.34+.49*grit));
	base *= 1.-.35*stripe(st.x+.08,4.,.079)*smoothstep(.34,.63,patch);
	float lane = abs(p.x);
	float bolt = stripe(st.x-.11,4.0,.027)*stripe(st.y+.156,1.0/3.14,.027);
	base=mix(base,vec3(.058,.066,.059),bolt);
	base=mix(base,vec3(.067,.088,.111),line(lane,3.1));
	base=mix(base,vec3(.459,.454,.419),line(lane-3.05,.062)*grit);
	base=mix(base,vec3(.431,.249,.085),line(lane-2.57,.131)*stripe(p.y,1.2,.29));
	return base;
}

void vertex() {
	pos = VERTEX;
	axis = NORMAL;
}
void fragment() {
	vec2 p = pos.xz;
	vec2 a = abs(p);
	float lane = min(a.x,a.y);
	float span = max(a.x,a.y);
	float grit = blur(p*20.4);
	float patch = blur(p*2.64);
	float stain = blur(p*0.45+patch*0.18);
	float puddle = smoothstep(0.47,0.6,stain*0.73+patch*0.22+grit*0.05);
	float abrasion = smoothstep(0.14,0.44,grit*0.76+patch*0.24);
	float rough = 0.79;
	vec3 ink = vec3(0.035,0.042,0.052);
	vec3 paint = vec3(0.58,0.56,0.48);
	vec3 gold = vec3(0.64,0.38,0.11);
	vec3 road = vec3(0.086,0.098,0.115);
	vec3 slab = vec3(0.218,0.214,0.205);
	vec3 dye = road;
	float white = 0.0;
	float ochre = 0.0;
	float joint = max(stripe(p.x,2.0,0.016),stripe(p.y,2.0,0.016));
	// A curb bends around the corner. The flush cuts and crosswalks line
	// up with tactile studs and iron storm grates from street_detail.
	float bend = 6.12-length(max(vec2(6.12)-a,vec2(0)));
	float walk = smoothstep(4.98,5.02,bend);
	slab *= 0.84+0.21*hash(floor(p*0.5));
	dye = mix(road,slab*(1.0-0.61*joint),walk);
	dye *= 1.0-0.13*line(lane-1.89,0.27);
	dye = mix(dye,ink,line(bend-4.95,0.084)*0.81);
	float curb = line(bend-5.16,0.12);
	dye = mix(dye,vec3(0.31,0.31,0.3)*(1.0-0.5*joint),curb);
	dye *= 1.0-0.18*line(bend-5.33,0.039);
	white = line(span-6.85,1.15)*stripe(lane,0.77,0.193)*step(lane,4.63);
	white += line(span-8.66,0.125)*step(lane,4.55);
	white += step(9.2,span)*(line(lane-4.55,0.05)+line(lane-3.18,0.055)*stripe(span,4.8,1.4));
	ochre = line(lane-0.115,0.036)*step(9.2,span)+curb*stripe(span,8.0,1.15);
	if (city_finish && district>0) {
		ochre = 0.0;
		white = 0.0;
		if (district==1) dye = tramway(p,patch,grit);
		if (district==2 || district==5) dye = civic_stone(p,patch,grit,district==5);
		if (district==3) dye = service(p,grit,patch);
		if (district==4) dye = junction(p,patch,grit);
		if (district==6) dye = pier(p,patch,grit);
	}
	// Shrinkage cracks cluster on worn patches. Keep paint and tactical
	// geometry separate. The only highlights here come from incident light.
	float crack = line(blur(p*0.75)+0.13*patch+0.029*grit-0.47,0.0033);
	dye *= 1.0-0.6*crack*smoothstep(0.49,0.7,patch);
	dye = mix(dye,paint,clamp(white*abrasion,0.0,0.89));
	dye = mix(dye,gold,clamp(ochre*abrasion,0.0,0.82));
	dye *= 0.65+grit*0.30+patch*0.18+stain*0.18;
	dye *= 1.0-puddle*0.25;
	float edge = line(span-23.81,0.068);
	dye = mix(dye,accent,edge*0.52);
	if (city_finish) {
		float foundation = 46.0;
		for (int i=0;i<4;i++) {
			vec4 post = foundations[i];
			foundation = min(foundation,length(max(abs(p-post.xy)-post.zw,vec2(0.0))));
		}
		float toe = 1.0-smoothstep(.28,1.84,foundation);
		float dust = smoothstep(.48,.77,patch*grit+stain*.21);
		float wash = smoothstep(.52,.67,stain+patch*.138+grit*.05);
		// Cut the far pools into the wet film. Worn concrete and wheel
		// tracks keep a different roughness even in the fallback renderer.
		if (district==3) wash = max(wash,smoothstep(.39,.57,patch+stain*.17));
		puddle = max(wash,puddle*.61);
		if (district==3) {
			// Warm dry pocket under the loading gallery, opposite the blue rain.
			vec2 pocket = abs(p-vec2(-11.28,4.92));
			float dry = 1.0-smoothstep(.12,1.18,max(pocket.x-5.37,pocket.y-2.02)+.36*patch);
			float riser = p.x-.54*(p.y-5.91)+13.34;
			float stair = line(riser,2.61)*line(p.y-5.91,.76)*stripe(riser,.45,.132);
			dye *= mix(vec3(1.),vec3(1.52,1.39,1.21),dry)*(1.-.49*stair);
			puddle *= .78*(1.0-.94*dry);
		}
		dye *= (1.0-.54*toe)*(1.0-.19*dust)*(1.0-.17*wash);
		if (district==0) {
			// Arch the broken kerb into the vent corner, without adding a lip.
			vec2 lip = abs(p-intake.xy)-intake.zw;
			float block = max(lip.x,lip.y);
			float verge = line(block-1.16,.078)*(1.0-stripe(p.x+p.y,1.13,.028));
			dye = mix(dye,vec3(.34,.294,.25),verge*(.47+.41*patch));
			float contact = 1.-smoothstep(.68,1.13,length(max(lip,vec2(0.))));
			dye *= 1.0-.74*contact;
			puddle *= 1.0-.9*contact;
		}
		vec2 glint = abs(fract(p*vec2(.195,.08)+vec2(.09,.33)+.019*patch)-.5);
		float skylight = 1.0-smoothstep(.115,.33,glint.x+.49*glint.y);
		dye += puddle*skylight*vec3(.046,.059,.079)*(.79+.27*patch);
		if (district==6) {
			// Blue-hour sky reflected in damp planks toward the harbor.
			float coast = smoothstep(5.4,20.0,-p.y)*smoothstep(2.9,6.2,p.x);
			float glimmer = .7+.3*sin(p.y*17.+patch*3.);
			// Keep a quiet value behind the north end of the landing.
			puddle *= 1.-.68*coast;
			dye += vec3(.063,.174,.231)*coast*(.51+puddle*.85)*glimmer;
			rough -= .21*coast;
		}
	}
	if (axis.y<0.5) dye = ink;
	ALBEDO = dye;
	ROUGHNESS = mix(rough,0.16,puddle);
	METALLIC = 0.11*puddle;
	NORMAL_MAP = vec3(0.5+(grit-0.5)*0.11,0.5+(patch-0.5)*0.12,1.0);
	NORMAL_MAP_DEPTH = 0.45;
}
"""

# The vent is passable even when vapor blocks sight. Steam rises from a
# flush grate, never from an opaque prop. No physics nodes or shadow pass.
var _steam: ShaderMaterial

func vent(screens: Array):
	for screen in screens:
		if screen.kind != "mist":
			continue
		if not _steam:
			_steam = ShaderMaterial.new()
			_steam.shader = Shader.new()
			_steam.shader.code = VAPOR
		var low := Vector3(screen.x0,screen.y0,screen.z0)/256.0
		var high := Vector3(screen.x1,screen.y1,screen.z1)/256.0
		var size := high-low
		var vapor := MeshInstance3D.new()
		vapor.mesh = BoxMesh.new()
		vapor.mesh.size = size
		vapor.position = (low+high)*0.5
		vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vapor.material_override = _steam
		vapor.visibility_range_end = 70
		add_child(vapor)
		var metal := preload("res://street_detail.gd").Kit.new()
		metal.box(0,0.006,0,size.x,0.012,size.z,metal.IRON,metal.METAL)
		for i in 16:
			metal.box(0,0.016,size.z*((i+0.5)/16-0.5),size.x*0.84,0.009,size.z*0.035,metal.STEEL,metal.METAL)
		metal.facade(self,Vector3(vapor.position.x,low.y,vapor.position.z),0,_finish)

func mist_at(tick: int,reduced: bool):
	if _steam:
		_steam.set_shader_parameter("phase",0.0 if reduced else (tick%360)*TAU/360.0)

const VAPOR := """
shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform float phase;
varying vec3 axis;
void vertex() { axis=NORMAL; }
void fragment() {
	vec2 p = UV;
	float ripple = sin(19.0*p.x+1.3*sin(5.0*p.y+phase*2.0)+phase);
	float veil = 0.26 + 0.12*ripple + 0.054*sin(p.x*39.0+p.y*4.0+phase);
	vec3 fog = vec3(0.69,0.77,0.79);
	ALBEDO = fog;
	ALPHA = veil*(0.22+0.78*smoothstep(0.0,0.5,p.y));
	if (axis.y>0.5) {
		ALPHA = veil*0.43;
	} else if (p.y>0.991) {
		ALBEDO = vec3(0.51,0.52,0.47);
		ALPHA = 0.68;
	}
}
"""
