extends SceneTree
## U-02. Exercise the presenters with a real snapshot from the private, pinned oracle.
## godot --headless --path lab/corridor --script <absolute test path> -- <absolute PCK>

const PIN := "d8e6b8f691f46cf0929ac3cb2da2015e081c5ee88b8ed1cc3c8a74b456bedf4c"

func _initialize() -> void:
	_check.call_deferred()

func _fail(message: String) -> void:
	printerr(message)
	quit(1)

func _check() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path() or FileAccess.get_sha256(args[0]) != PIN:
		return _fail("Expected the verified U-01 Windows oracle")
	if not ProjectSettings.load_resource_pack(args[0], false):
		return _fail("Cannot mount the oracle")
	var kernel = load("res://sim/kernel.gd").new()
	kernel.reset(-8287381782512239048)
	var s: Dictionary = kernel.snapshot()
	var original := s.duplicate(true)
	var digest: String = kernel.digest()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 43.0
	camera.position = Vector3(10, 25, 10.4)
	camera.look_at(Vector3(3, 0, -3.6))
	if not ResourceLoader.exists("res://cast.gd"):
		return _fail("Expected a 3D courier on the registered spawn")
	var cast = load("res://cast.gd").new()
	root.add_child(cast)
	cast.present(s, camera, "running")
	var courier := cast.get_node_or_null("Courier") as Node3D
	if not courier or not courier.global_position.is_equal_approx(Vector3(3, 0, -3.6)):
		return _fail("Courier must stand at the registered spawn")
	if courier.find_children("*", "MeshInstance3D", true, false).is_empty():
		return _fail("Missing courier geometry")
	for lens in s.cameras:
		var socket := cast.get_node_or_null("Socket%d" % lens.id) as Node3D
		var zone := cast.get_node_or_null("Field%d" % lens.id) as MeshInstance3D
		if not socket or not zone or not zone.is_visible_in_tree():
			return _fail("Missing live camera and field for " + lens.socketId)
		if not socket.global_position.is_equal_approx(Vector3(lens.pos.x, 0, -lens.pos.y) * 0.01875):
			return _fail("Unregistered socket")
		if not (-socket.global_basis.z).is_equal_approx(Vector3(lens.facing.x, 0, -lens.facing.y)):
			return _fail("Camera faces away from snapshot heading")
		var faces: PackedVector3Array = zone.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if faces.size() != (lens.field.size() - 2) * 3:
			return _fail("Camera field missing fan triangles")
		var i := 0
		for j in range(2, lens.field.size()):
			for p in [lens.origin, lens.field[j-1], lens.field[j]]:
				var vertex := zone.to_global(faces[i])
				if not vertex.is_equal_approx(Vector3(p.x * 0.01875, 0.04, -p.y * 0.01875)):
					return _fail("Camera fan does not follow clipped geometry %d %s %s" % [i,vertex,Vector3(p.x * 0.01875, 0.04, -p.y * 0.01875)])
				i += 1
	if original != s or digest != kernel.digest():
		return _fail("Presentation modified a snapshot or gameplay")
	kernel.step({"tick":1, "moveX":29767, "moveY":13693, "dodgePressed":true})
	s = kernel.snapshot()
	cast.present(s, camera, "running")
	for enemy in s.enemies:
		var actor := cast.get_node_or_null("Hostile%d" % enemy.id) as MeshInstance3D
		if not actor or not actor.visible or not actor.mesh:
			return _fail("Missing patrol geometry")
		var p := actor.global_position
		if not Vector2(p.x, -p.z).is_equal_approx(enemy.pos * 0.01875):
			return _fail("Misplaced patrol")
	if not ResourceLoader.exists("res://overlay.gd"):
		return _fail("Expected live status and pause feedback")
	var overlay = load("res://overlay.gd").new()
	root.add_child(overlay)
	var after: Dictionary = s.duplicate(true)
	overlay.present(s, camera, "running")
	await process_frame
	if not _shows(overlay, "HIDDEN") or not _shows(overlay, "Civic Plaza"):
		return _fail("Missing detection state or first objective")
	overlay.present(s, camera, "paused")
	await process_frame
	if not _shows(overlay, "Paused") or after != s:
		return _fail("Pause must be visible and preserve the snapshot")
	for tick in range(2,200):
		kernel.step({"tick":tick,"moveX":29767 if tick%30 != 0 else 0,"moveY":13693 if tick%30 != 0 else 0})
		s = kernel.snapshot()
		if s.cameras.any(func(lens): return lens.contact):
			break
	if not s.cameras.any(func(lens): return lens.contact):
		return _fail("Contact fixture missed its camera")
	cast.present(s,camera,"running")
	overlay.present(s,camera,"running")
	await process_frame
	if not _shows(overlay, "CAMERA CONTACT"):
		return _fail("Local camera contact must remain visible alongside the detection state")
	print("PASS U-02 cast presentation")
	quit(0)

func _shows(layer: Node, text: String) -> bool:
	for label in layer.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text.contains(text):
			return true
	return false
