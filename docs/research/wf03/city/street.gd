extends Node3D

# Synthetic street in metres. Each static batch uses one mesh and a color per instance.
var camera := Camera3D.new()
var tram := Node3D.new()
var people := MultiMesh.new()
var boxes: Array = []
var leaves: Array = []
var static_count := 0
var environment := Environment.new()
const PAINT := ["c46c54", "e4ba76", "7ab0af", "7d93ab", "e3c59d", "af7e83"]
const SHIRTS := ["ffc04f", "336c77", "fb7863", "eee5cf", "396596", "c75a78"]


func box(x: float, y: float, z: float, w: float, h: float, d: float, color: String) -> void:
	boxes.append([Vector3(x, y, z), Vector3(w, h, d), Color(color)])


func batch(parent: Node3D, mesh: Mesh, entries: Array) -> MultiMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.72
	var instances := MultiMesh.new()
	instances.mesh = mesh
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.instance_count = entries.size()
	# Compatibility expects sRGB here. Feeding it linear colors crushes dark tones.
	var srgb := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for i in entries.size():
		var item: Array = entries[i]
		instances.set_instance_transform(i, Transform3D(Basis.from_scale(item[1]), item[0]))
		instances.set_instance_color(i, item[2] if srgb else item[2].srgb_to_linear())
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	node.material_override = material
	parent.add_child(node)
	return instances


func building(side: int, z: int, index: int) -> void:
	var paint: String = PAINT[index % PAINT.size()]
	var floors := 2 + ((index * 7) % 3)
	var roof := 3.15 * floors
	box(side * 13.75, roof / 2, z, 12, roof, 7.96, paint)
	box(side * 13.75, roof, z, 12.55, 0.35, 8, "eee5cc")
	box(side * 13.75, roof + 0.19, z, 11.8, 0.1, 7.45, "526171")
	box(side * 15, roof + 0.63, z + 1.85, 2.2, 1.1, 1.6, "829293")
	for v in 5:
		box(side * 15, roof + 1.2, z + 1.25 + v * 0.3, 1.8, 0.05, 0.12, "384559")
	for floor_index in floors:
		var y := floor_index * 3.15 + 1.55
		box(side * 7.65, y + 1.47, z, 0.5, 0.23, 7.95, "ffedc9")
		for pane in [-2.5, 0, 2.5]:
			box(side * 7.68, y, z + pane, 0.28, 2.1, 1.74, "f1debc")
			box(side * 7.53, y, z + pane, 0.12, 1.82, 1.48, "2d4b60")
			box(side * 7.45, y + 0.33, z + pane, 0.06, 0.1, 1.54, "8eacaf")
			box(side * 7.45, y, z + pane, 0.06, 1.9, 0.08, "8eacaf")
			box(side * 7.45, y - 1, z + pane, 0.62, 0.17, 1.95, "fff5dc")
	for stripe in 12:
		var cloth: String = "fff2cd" if stripe % 2 else SHIRTS[index % SHIRTS.size()]
		box(side * 7, 2.7, z - 3.3 + stripe * 0.6, 1.5, 0.12, 0.59, cloth)
		box(side * 6.28, 2.55, z - 3.3 + stripe * 0.6, 0.1, 0.28, 0.59, cloth)


func street() -> void:
	box(0, -0.18, 0, 120, 0.32, 140, "445362")
	for side in [-1, 1]:
		box(side * 0.75, 0.01, 0, 0.12, 0.05, 126, "a3b2b5")
		box(side * 4.05, 0, 0, 0.09, 0.04, 126, "f4c56d")
		for i in range(-30, 30):
			var z := i * 2 + 1
			box(side * 6.1, 0.04, z, 3.3, 0.17, 1.98, "c0bdb3")
			box(side * 4.45, 0.055, z, 0.24, 0.2, 1.98, "e2dcc7")
			if i % 3 == 0:
				box(side * 2, -0.006, z, 0.1, 0.04, 2.2, "dbd8bc")
		for i in range(-7, 7):
			var z := i * 8 + 4
			building(side, z, i + 12 + side)
			if i % 2 == 0:
				box(side * 5.15, 0.3, z, 1.05, 0.43, 1.45, "aa7c5a")
				box(side * 5.15, 1.58, z, 0.23, 3.1, 0.23, "644536")
				for k in 3:
					leaves.append([Vector3(side * (5.5 - k * 0.28), 3.25 + k * 0.25, z + k * 0.75 - 0.75),
							Vector3(2.1, 2.4, 1.9), Color(["305d57", "467764", "79a365"][k])])
			else:
				box(side * 4.88, 2, z, 0.12, 4, 0.12, "213641")
				box(side * 4.42, 4, z, 1.06, 0.12, 0.13, "213641")
				box(side * 3.86, 3.91, z, 0.78, 0.22, 0.42, "ffe4a4")
	for z in [-32, -9, 9, 32]:
		for band in 12:
			box(-3.85 + band * 0.7, 0.008, z, 0.36, 0.03, 2.2, "e1dbbf")
	static_count = boxes.size() + leaves.size()
	batch(self, BoxMesh.new(), boxes)
	boxes.clear()
	var crown := SphereMesh.new()
	crown.radial_segments = 8
	crown.rings = 4
	batch(self, crown, leaves)


func transport() -> void:
	add_child(tram)
	box(0, 0.4, 0, 2.35, 0.61, 7.4, "1a2934")
	box(0, 1, 0, 2.6, 0.95, 7.8, "cb462e")
	box(0, 2, 0, 2.45, 1.1, 7.62, "213e52")
	for i in 9:
		box(0, 2.05, -3.82 + i * 0.955, 2.53, 1.24, 0.09, "fbe9b6")
	box(0, 2.73, 0, 2.7, 0.27, 8, "f6c064")
	box(0, 2.98, 0, 1.7, 0.32, 5.4, "f1dfb5")
	for i in 6:
		box(0, 3.15, -1.85 + 0.3 * i, 1.3, 0.05, 0.14, "80776a")
	batch(tram, BoxMesh.new(), boxes)
	boxes.clear()
	var bodies := []
	for i in 32:
		bodies.append([Vector3.ZERO, Vector3.ONE, Color(SHIRTS[i % SHIRTS.size()])])
	var proxy := CapsuleMesh.new()
	proxy.radius = 0.28
	proxy.height = 1.65
	proxy.radial_segments = 12
	proxy.rings = 4
	people = batch(self, proxy, bodies)


func build(high: bool) -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("c2d6dc")
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d9e7ff")
	environment.ambient_light_energy = 0.61
	environment.ssao_enabled = high
	var light := DirectionalLight3D.new()
	light.light_color = Color("ffe7bd")
	light.light_energy = 1.3
	light.rotation_degrees = Vector3(-53, -32, 0)
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 70
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(light)
	camera.environment = environment
	camera.fov = 43
	add_child(camera)
	street()
	transport()
	pose(0)


func pose(frame: int) -> void:
	var t := frame * TAU / 720.0
	var focus := Vector3(0, 0, 14 * sin(t))
	camera.position = focus + Vector3(7, 25, 14)
	camera.look_at(focus)
	tram.position.z = 8 * sin(t + 0.3)
	for i in people.instance_count:
		var side := 1 if i % 2 else -1
		var sidewalk := i % 4 < 2
		var z := (i / 4 - 3.5) * 6 + 4 * sin(t + (0.5 if sidewalk else 1.3)) * side
		var at := Vector3(side * (6.15 if sidewalk else 3.28), 0.95 if sidewalk else 0.81, z)
		people.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
