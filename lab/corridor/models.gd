extends RefCounted
## Cast assets. Geometry, skeleton and clips are generated at load by hostiles.gd and courier.gd;
## this file instances them and owns the two shared materials. Colour is per vertex (linear). The
## "glow" surface is the only emissive one, and each instance can scale it (flare) or flash (hit).
const Hostiles := preload("res://hostiles.gd")
const Courier := preload("res://courier.gd")
const SHADER := """
shader_type spatial;
uniform float glow = 0.0;
uniform vec3 rim_tint : source_color = vec3(0.45, 0.6, 0.75);
uniform float rim = 0.0;
uniform float lift = 0.0;
instance uniform float flare = 1.0;
instance uniform float flash = 0.0;
void fragment(){
	vec3 paint = mix(COLOR.rgb, vec3(1.0, 0.9, 0.78), flash * 0.22);
	ALBEDO = paint * (glow > 0.0 ? 0.3 : 1.0);
	ROUGHNESS = 0.68;
	SPECULAR = 0.35;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = COLOR.rgb * (glow * flare + lift) + rim_tint * rim * edge + vec3(1.0, 0.8, 0.6) * flash * (0.12 + 1.4 * edge);
}
"""

var _library := {}
var _sets := {}

func _materials(role: String) -> Dictionary:
	if not _sets.has(role):
		var shader := Shader.new()
		shader.code = SHADER
		var pair := {}
		for slot in ["matte", "glow"]:
			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("glow", 2.6 if slot == "glow" else 0.0)
			# A thin view-dependent rim keeps silhouettes legible against dark paving.
			material.set_shader_parameter("rim", 0.3 if role == "courier" else 0.26)
			# Self-lift stops dark hulls sinking into unlit asphalt between lamp pools.
			material.set_shader_parameter("lift", 0.0 if slot == "glow" else (0.12 if role == "courier" else 0.08))
			material.set_shader_parameter("rim_tint", Color("ffe6b8") if role == "courier" else Color("8fb4d6"))
			pair[slot] = material
		_sets[role] = pair
	return _sets[role]

func dress(node: Node, role: String) -> Array[MeshInstance3D]:
	var pair := _materials(role)
	var found: Array[MeshInstance3D] = []
	var queue: Array[Node] = [node]
	while not queue.is_empty():
		var item: Node = queue.pop_back()
		queue.append_array(item.get_children())
		var part := item as MeshInstance3D
		if part == null or part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			var slot := "glow" if part.mesh.surface_get_name(i) == "glow" else "matte"
			part.set_surface_override_material(i, pair[slot])
		found.append(part)
	return found

## A rigid prop or opponent. The returned root is the body mesh; animated parts are its named
## descendants. Meshes are built once per kind and shared between instances.
func attach(parent: Node, kind: String, offset := Vector3.ZERO) -> MeshInstance3D:
	if not _library.has(kind):
		_library[kind] = Hostiles.build(kind)
	var source: MeshInstance3D = _library[kind]
	if source == null:
		push_error("Unknown cast kind " + kind)
		return null
	var part := source.duplicate() as MeshInstance3D
	part.transform = Transform3D(Basis.IDENTITY, offset)
	parent.add_child(part, true)
	dress(part, "hostile")
	return part

func courier(parent: Node) -> Node3D:
	var figure := Courier.build()
	parent.add_child(figure)
	dress(figure, "courier")
	return figure

func free_library() -> void:
	for source in _library.values():
		if source:
			source.free()
	_library.clear()
