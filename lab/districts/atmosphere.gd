extends Node3D

const WATER_LEVEL := -4.0
const MOODS := ["clear","overcast","stone","wet","night","dusk","harbor"]
# Civic Seam calibrated district palettes (docs/art/LIGHTING_BIBLE.md); muted civic hues, zero cyberpunk neon.
const ACCENTS := ["b4674a","c29a48","4b857e","c6764c","4f9fb2","b55c58","6fa39a"]
const AMBIENT := ["9ea7ae","a3a9ab","98a2aa","84929c","5e6e85","a88e8b","9eb1ba"]
const LIGHT := ["e2d8c8","c9cfd4","dfe0d5","bec9d1","8ea6c2","d6a88c","d9d0be"]
const ENERGY := [1.18,0.84,1.08,0.72,0.52,1.06,1.14]
const SKY := ["6a7c8a","5c676b","6f7b85","58666e","222d3f","5d4854","6c838e"]
const PAVING := preload("res://pavement.gdshader")
var _sun := DirectionalLight3D.new()
var _weather := Environment.new()
var _index := -1
var _lamps: Array[OmniLight3D] = []

func _ready():
	var outer := WorldEnvironment.new()
	_weather.background_mode = Environment.BG_COLOR
	_weather.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_weather.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_weather.tonemap_exposure = 1.04
	_weather.tonemap_white = 4.5
	_weather.fog_enabled = true
	_weather.fog_sky_affect = 0
	_weather.glow_enabled = true
	_weather.glow_intensity = 0.28
	_weather.glow_hdr_threshold = 1.15
	_weather.ssao_enabled = true
	_weather.ssao_radius = 1.0
	_weather.ssao_intensity = 1.45
	outer.environment = _weather
	add_child(outer)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 78
	_sun.light_angular_distance = 0.6
	_sun.shadow_bias = 0.035
	add_child(_sun)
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
		lamp.omni_range = 10.5
		lamp.light_energy = 2.2
		lamp.light_color = Color("c8a272") if i%2 == 0 else Color("7daab8")
		add_child(lamp)
		_lamps.append(lamp)

func pave(tiles: Dictionary):
	var i := 0
	for node in tiles.values():
		var material := ShaderMaterial.new()
		material.shader = PAVING
		material.set_shader_parameter("district",i)
		material.set_shader_parameter("accent",Color(ACCENTS[i]))
		node.material_override = material
		i += 1

func set_district(index: int, hub: Vector3, high: bool) -> String:
	_weather.ssao_enabled = high
	if _index == index:
		return MOODS[index]
	_index = index
	_sun.light_energy = ENERGY[index]
	_sun.light_color = Color(LIGHT[index])
	_sun.rotation_degrees = Vector3(-39 if index != 5 else -23, -42,0)
	_weather.background_color = Color(SKY[index])
	_weather.ambient_light_color = Color(AMBIENT[index])
	_weather.ambient_light_energy = 0.93 if index != 4 else 0.75
	_weather.fog_light_color = Color(SKY[index])
	_weather.fog_density = 0.0045 if index == 3 else 0.0016
	for i in _lamps.size():
		var lamp := _lamps[i]
		lamp.visible = index == 4 or index == 3
		lamp.position = hub + [Vector3(-9,2,3),Vector3(8,3,-8),Vector3(4,2,7),Vector3(-7,2,-9),Vector3(15,3,11)][i]
	return MOODS[index]
