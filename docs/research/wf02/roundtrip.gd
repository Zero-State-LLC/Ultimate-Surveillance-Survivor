extends SceneTree

# Two sources for one synthetic solid, in metres. Exercise both GLBs through Godot.
func _initialize() -> void:
	var item := MeshInstance3D.new()
	item.name = "Fixture"
	var box := BoxMesh.new()
	box.size = Vector3(2, 1.25, 0.5)
	item.position = Vector3(127, 0.625, 7.25)
	item.mesh = box
	var writer := GLTFDocument.new()
	var output := GLTFState.new()
	var file := ProjectSettings.globalize_path("res://godot.glb")
	var ok := not FileAccess.file_exists(file) and writer.append_from_scene(item, output) == OK
	if ok:
		ok = writer.write_to_filesystem(output, file) == OK
	item.free()
	for name in ["earth.glb", "godot.glb"]:
		var reader := GLTFDocument.new()
		var state := GLTFState.new()
		var path := ProjectSettings.globalize_path("res://" + name)
		if reader.append_from_file(path, state) != OK:
			quit(1)
			return
		var scene := reader.generate_scene(state)
		if scene == null:
			quit(1)
			return
		var points := PackedVector3Array()
		_collect(scene, Transform3D.IDENTITY, points)
		scene.free()
		var valid := _verify(points)
		print(name, " sha256=", FileAccess.get_sha256(path), " triangles=", points.size() / 3, " valid=", valid)
		ok = ok and valid
	quit(0 if ok else 1)

func _collect(n: Node, transform: Transform3D, points: PackedVector3Array) -> void:
	if n is Node3D:
		transform = transform * n.transform
	if n is MeshInstance3D:
		for vertex in n.mesh.get_faces():
			points.append(transform * vertex)
	for child in n.get_children():
		_collect(child, transform, points)

func _verify(p: PackedVector3Array) -> bool:
	if p.size() != 36:
		return false
	var corners := {}
	var area := 0.0
	for v in p:
		if v.x not in [126.0, 128.0] or v.y not in [0.0, 1.25] or v.z not in [7.0, 7.5]:
			return false
		corners[v] = true
	for i in range(0, p.size(), 3):
		var ab := p[i + 1] - p[i]
		var ac := p[i + 2] - p[i]
		var outward := ac.cross(ab) # Godot fronts wind clockwise.
		if outward.dot(p[i] - Vector3(127, 0.625, 7.25)) <= 0:
			return false
		area += outward.length() / 2
	return corners.size() == 8 and is_equal_approx(area, 8.25)
