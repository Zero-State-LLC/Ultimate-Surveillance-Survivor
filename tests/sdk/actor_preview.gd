extends SceneTree
## P3 SDK-A06. Preview real renderable models and seek the same pose more than once.
const Actor := preload("res://sdk_actor.gd")
const Preview := preload("res://sdk_preview.gd")
var failures := 0

func expect(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func _initialize():
	run.call_deferred()

func run():
	var model := Preview.new()
	root.add_child(model)
	var player := Actor.template()
	var enemy := Actor.template("enemy")
	var boss := Actor.template("boss")
	model.show_actor(player, "run", 0.25)
	var original := model.find_child("Skeleton", true, false) as Skeleton3D
	if not original:
		printerr("FAIL Preview did not bind the actual player")
		quit(1)
		return
	var pose := original.get_bone_global_pose(original.find_bone("foot_L"))
	for motion in ["idle","run","hurt","fire","dodge","complete","defeat"]:
		model.show_actor(player, motion, 0.84)
		expect(original.get_bone_global_pose(0).is_finite(), motion + " preview")
	model.show_actor(player, "run", 0.25)
	expect(original.get_bone_global_pose(original.find_bone("foot_L")).is_equal_approx(pose), "Seek restores pose")
	for role in [enemy, boss]:
		for motion in ["spawn", "warning", "attack", "recovery", "defeat"]:
			model.show_actor(role, motion, 0.3)
			var actual := false
			for item in model.find_children("*", "GeometryInstance3D", true, false):
				if item.is_visible_in_tree():
					if motion == "defeat":
						actual = actual or (item is MeshInstance3D and item.mesh is ImmediateMesh)
					elif role.role == "enemy":
						actual = actual or (item is MultiMeshInstance3D and item.multimesh.visible_instance_count == 1)
					else:
						actual = actual or (item is MeshInstance3D and item.mesh is CylinderMesh)
			expect(actual, role.role + " projects " + motion)
	model.show_actor(enemy, "warning", 0.5)
	var surface := model.find_children("*", "MultiMeshInstance3D", true, false)[0] as MultiMeshInstance3D
	var detailed: int = surface.multimesh.mesh.surface_get_array_len(0)
	model.show_actor(enemy, "warning", 0.5, true)
	expect(surface.multimesh.mesh.surface_get_array_len(0) < detailed, "Studio can inspect the real distant canopy")
	model.show_actor(enemy, "warning", 0.5)
	expect(surface.multimesh.mesh.surface_get_array_len(0) == detailed, "Studio returns to full detail")
	seekable(enemy, boss)
	model.show_actor(player, "idle", 0)
	expect(model.find_children("*", "MultiMeshInstance3D", true, false).is_empty(), "Clean swap")
	expect(model.find_children("*", "Skeleton3D", true, false).size() == 1, "Single player after swap")
	print("SDK actor preview | failures ", failures)
	quit(1 if failures else 0)

# The pose a preview shows: the enemy instance's animation data and transform, or every boss part's transform.
func signature(model: Node3D) -> Array:
	var sig := []
	for item in model.find_children("*", "GeometryInstance3D", true, false):
		if not item.is_visible_in_tree():
			continue
		if item is MultiMeshInstance3D and item.multimesh.visible_instance_count > 0:
			# The horde uploads whole instance buffers: 12 transform floats, 4 color, then (code, track, blend, hit).
			var data: PackedFloat32Array = item.multimesh.buffer
			sig.append(Color(data[16], data[17], data[18], data[19]))
			sig.append(Transform3D(Basis(Vector3(data[0], data[4], data[8]), Vector3(data[1], data[5], data[9]),
				Vector3(data[2], data[6], data[10])), Vector3(data[3], data[7], data[11])))
		elif item is MeshInstance3D:
			sig.append(item.global_transform)
	return sig

func same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not (a[i] == b[i] or (a[i] is Transform3D and (a[i] as Transform3D).is_equal_approx(b[i]))
				or (a[i] is Color and (a[i] as Color).is_equal_approx(b[i]))):
			return false
	return true

# SDK-A06 seekable timeline: an attack or warning pose depends only on (motion, t), never on what the
# preview showed before. A fresh preview is the reference; a long-used one must match it exactly.
func seekable(enemy: Dictionary, boss: Dictionary):
	var history := [["warning", 0.3], ["attack", 0.9], ["recovery", 1.0], ["idle", 0.5], ["warning", 0.9],
		["spawn", 0.2], ["attack", 0.0], ["recovery", 0.4], ["warning", 1.0]]
	for role in [enemy, boss]:
		var used := Preview.new()
		root.add_child(used)
		for motion in ["spawn", "idle", "warning", "attack", "recovery"]:
			for t in [0.0, 0.3, 0.9]:
				var fresh := Preview.new()
				root.add_child(fresh)
				fresh.show_actor(role, motion, t)
				var reference := signature(fresh)
				if role.role == "enemy" and motion == "attack":
					var data: Color = reference[0]
					expect(data.g == 2.0 and data.b > 0.99 and data.r >= 2.0 + 0.8 - 1e-4,
						"A fresh enemy preview shows the strike clip on attack " + str(t) + ": " + str(data))
				if role.role == "enemy" and motion == "warning":
					var data: Color = reference[0]
					expect(data.g == 2.0 and data.r >= 2.0 and data.r < 2.0 + 0.8,
						"A fresh enemy preview winds up on warning " + str(t) + ": " + str(data))
				fresh.free()
				for step in history:
					used.show_actor(role, step[0], step[1])
					used.show_actor(role, motion, t)
					expect(same(signature(used), reference),
						role.role + " " + motion + " " + str(t) + " is the same after " + str(step))
		used.free()
