extends SceneTree
## USS-TATAMI-01 A05/A12/A14. Inspect the actual mesh and material used by each MultiMesh.
const Vat := preload("res://vat.gd")

# Before subdivision in the study viewer. Each box has 12 triangles, each prism 28.
const COATED_FACES := {
	"victorianVendor": 72,       # Six folds of the ticket strip, leaving the stamp uncoated.
	"interceptorDrone": 12,     # Cowl.
	"fogAnalyticsCloud": 168,   # Six upper pods.
	"relayWarden": 52,          # Shield, free fist and chest, excluding legs.
	"autonomousInformant": 56,  # Enclosure and battery, excluding steel shins.
	"sutroSignalWitch": 56,     # Cloak and hood.
}
# Top-facing landmarks on the R3 silhouettes. Keep the same masked face counts.
const REGISTRATION := {
	"victorianVendor": [Vector3(-0.447,1.913,-0.213),Vector2(-0.548214,-0.170357)],
	"interceptorDrone": [Vector3(0.231,2.0955,-0.275),Vector2(1,0)],
	"fogAnalyticsCloud": [Vector3(0.477279,1.479334,0.101728),Vector2(2.054762,0.692201)],
	"relayWarden": [Vector3(0.38025,1.526,-0.14976),Vector2(1.309191,0.399765)],
	"autonomousInformant": [Vector3(0.296096,1.369134,-0.053972),Vector2(1.509221,0.611611)],
	"sutroSignalWitch": [Vector3(0.15561,1.14,-0.062671),Vector2(0.805118,0.377115)],
}
var failed := false


func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)


func _initialize():
	call_deferred("run")


func run():
	var vat := Vat.new()
	for kind: String in COATED_FACES:
		var mesh := vat.meshes[Vat.archetype_for(kind)]
		check(mesh.get_surface_count() == 1, kind + " remains a single draw surface")
		check_faces(kind, mesh.surface_get_arrays(0))
	check_switch(vat)
	if not failed:
		print("PASS Tatami VAT ", vat.vat_digest())
	quit(int(failed))


func check_faces(kind: String, arrays: Array):
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var vat_ids: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	if not arrays[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array:
		check(false, kind + " needs separate rest UVs and face mask")
		return
	var coating: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	if coating.size() != vertices.size() * 3:
		check(false, kind + " must provide U, V, mask per vertex")
		return
	var coated := 0
	var registered := false
	for first in range(0, vertices.size(), 3):
		var mask := coating[first * 3 + 2]
		check(mask == 0.0 or mask == 1.0, kind + " needs a binary mask")
		for i in range(first, first + 3):
			check(coating[i * 3 + 2] == mask, kind + " mask must be constant on a face")
			check(vat_ids[i].x == float(i), kind + " must keep the original VAT address")
			check(mask == 0.0 or vat_ids[i].y == 0.0, kind + " practicals must stay uncoated")
			if mask > 0.0 and normals[i].y > 0.85 and vertices[i].distance_to(REGISTRATION[kind][0]) < 0.0001:
				var uv := Vector2(coating[i * 3], coating[i * 3 + 1])
				registered = uv.distance_to(REGISTRATION[kind][1]) < 0.0002
		coated += int(mask)
	check(coated == COATED_FACES[kind], "%s coated %d faces" % [kind, coated])
	check(registered, kind + " must keep the study's UV registration at rest")


func check_switch(vat: Vat):
	var mat := vat.materials[Vat.ARCH_WARDEN]
	var uniforms := mat.shader.get_shader_uniform_list().map(func(entry): return entry.name)
	check("tatami_enabled" in uniforms and mat.get_shader_parameter("tatami_enabled") == false,
		"Tatami is optional and off by default")
	var surface := StandardMaterial3D.new()
	var pixel := Image.create(1, 1, false, Image.FORMAT_RGB8)
	surface.albedo_texture = ImageTexture.create_from_image(pixel)
	surface.normal_enabled = true
	surface.normal_texture = ImageTexture.create_from_image(pixel)
	surface.roughness_texture = ImageTexture.create_from_image(pixel)
	surface.ao_enabled = true
	surface.ao_texture = ImageTexture.create_from_image(pixel)
	surface.metallic = 0.09
	surface.normal_scale = 0.8
	surface.roughness = 0.65
	var bindings := {
		"tatami_albedo": surface.albedo_texture,
		"tatami_normal": surface.normal_texture,
		"tatami_roughness": surface.roughness_texture,
		"tatami_ao": surface.ao_texture,
		"tatami_metallic": surface.metallic,
		"tatami_normal_scale": surface.normal_scale,
		"tatami_roughness_scale": surface.roughness,
	}
	vat.set_time(0.375)
	vat.set_flags(true, true)
	vat.set_tatami("relayWarden", surface, true)
	for key: String in bindings:
		check(key in uniforms and mat.get_shader_parameter(key) == bindings[key], "Missing " + key)
	for other: ShaderMaterial in vat.materials:
		check(other.get_shader_parameter("tatami_enabled") == (other == mat), "Only the Warden was enabled")
	check(mat.get_shader_parameter("high_contrast") and mat.get_shader_parameter("reduced_motion"),
		"Switching surfaces must preserve accessibility settings")
	vat.set_tatami("relayWarden", surface, false)
	check(not mat.get_shader_parameter("tatami_enabled") and mat.get_shader_parameter("vat_time") == 0.375,
		"Switching off restores original shading without resetting the clock")
	check(surface.albedo_texture == bindings.tatami_albedo and is_equal_approx(surface.metallic, 0.09),
		"Binding must leave the supplied material intact")
	vat.set_tatami("relayWarden", surface, true)
	var incomplete := surface.duplicate() as StandardMaterial3D
	incomplete.normal_texture = null
	vat.set_tatami("relayWarden", incomplete, true)
	check(mat.get_shader_parameter("tatami_enabled") == false,
		"Incomplete presets must fall back to the original palette")
	vat.set_tatami("relayWarden", surface, true)
	vat.set_tatami("relayWarden", null, true)
	check(mat.get_shader_parameter("tatami_enabled") == false,
		"Missing presets must not leave a stale finish active")
