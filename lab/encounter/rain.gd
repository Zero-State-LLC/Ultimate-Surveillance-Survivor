extends Node3D
## #24 U-15. Original Service Seam drizzle, local metres on surface 24.
var _half: float
var _rain := ShaderMaterial.new()

func install(recipe: Dictionary):
	var pad: Dictionary = recipe.surfaces[3]
	position = Vector3(pad.x,pad.y,pad.z)/256.0
	_half = (pad.x1-pad.x)/256.0
	_build(pad,recipe.solids)
	hide()

func present(state: Dictionary,reduced: bool):
	var p: Dictionary = state.player
	var player := Vector2(p.x,p.z)/256.0 - Vector2(position.x,position.z)
	var edge := _half - maxf(absf(player.x),absf(player.y))
	visible = not reduced and edge > 0
	if visible:
		_rain.set_shader_parameter("committed_tick",state.tick)
		_rain.set_shader_parameter("player",player)
		_rain.set_shader_parameter("strength",smoothstep(0,4,edge))

func _build(pad: Dictionary,solids: Array):
	var exclusions: Array[Rect2] = []
	for solid in solids:
		if solid.surface == pad.id:
			var low := Vector2(solid.x0-pad.x,solid.z0-pad.z)/256.0
			var size := Vector2(solid.x1-solid.x0,solid.z1-solid.z0)/256.0
			exclusions.append(Rect2(low,size).grow(1.1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 240415
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 420:
		var point := Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))*(_half-1.1)
		if exclusions.any(func(rect): return rect.has_point(point)):
			continue
		var phase := Vector2(rng.randf(),rng.randf())
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			var corner: Vector2 = point + (uv-Vector2(0.5,0.5))*0.40
			mesh.set_uv(uv)
			mesh.set_uv2(phase)
			mesh.add_vertex(Vector3(corner.x,0.012,corner.y))
	var model := MeshInstance3D.new()
	model.mesh = mesh.commit()
	_rain.shader = Shader.new()
	_rain.shader.code = DRIZZLE
	model.material_override = _rain
	model.extra_cull_margin = 5.0
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)

# Each pavement quad spends part of its cycle airborne, then opens at impact.
# Keep the projected streak clear of the courier at the tactical camera angle.
const DRIZZLE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int committed_tick;
uniform vec2 player;
uniform float strength;
varying float opacity;
varying float age;

void vertex() {
	vec2 corner = UV * 2.0 - 1.0;
	vec2 foot = VERTEX.xz - corner * 0.2;
	float cycle = 66.0 + floor(UV2.y * 38.0);
	age = mod(float(committed_tick) + UV2.x * cycle, cycle) - 30.0;
	opacity = strength * (1.0 - smoothstep(19.0, 23.0, max(abs(foot.x), abs(foot.y))));
	vec2 projected = foot;
	if (age < 0.0) {
		float h = -age * 0.135;
		float y = h + UV.y * 0.38;
		VERTEX.y += y;
		VERTEX.xz = foot + vec2(-0.14, 0.04) * y + vec2(0.018,-0.009) * corner.x;
		projected = VERTEX.xz - vec2(7.0,14.0) * y / 25.0;
		opacity *= 0.21 * (1.0 - smoothstep(3.2,4.05,h));
	} else {
		opacity *= 0.22 * (1.0 - smoothstep(0.0,23.0,age));
	}
	opacity *= smoothstep(1.8, 3.4, min(distance(player,foot), distance(player,projected)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float mask;
	if (age < 0.0) {
		mask = (1.0 - p.x*p.x) * (1.0 - UV.y);
	} else {
		float d = length(p) - (0.13 + 0.032 * age);
		float width = max(fwidth(d),0.06);
		mask = (1.0 - smoothstep(0.0,width + 0.06,abs(d))) * (0.42 + 0.58*abs(p.y));
	}
	ALBEDO = vec3(0.51,0.73,0.86);
	ALPHA = opacity * mask;
}
"""
