extends SceneTree

const Ghost := preload("res://ghost.gd")


func _initialize() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	var ghost := Ghost.new()
	root.add_child(ghost)
	var track := PackedVector3Array([Vector3(4, 1, 2), Vector3(4.08, 1, 2)])
	if ghost.visible:
		push_error("Ghost must start hidden")
		quit(1)
		return
	for tick in [0, 1, 0]:
		ghost.present(track, tick, Vector3.ZERO, false)
		if not ghost.visible or ghost.position != track[tick]:
			push_error("Ghost must follow verified metres including spawn and rewind")
			quit(1)
			return
	for tick in [-1, 2]:
		ghost.present(track, tick, Vector3.ZERO, false)
		if ghost.visible:
			push_error("Ghost extrapolated past the verified run")
			quit(1)
			return
	ghost.present(track, 1, Vector3.ZERO, true)
	ghost.present(PackedVector3Array(), 1, Vector3.ZERO, true)
	if ghost.visible:
		push_error("Clearing verification must immediately hide the ghost")
		quit(1)
		return
	ghost.present(track, 1, track[1] + Vector3.RIGHT * 0.9, false)
	if ghost.visible:
		push_error("Personal best obscures the playable courier")
		quit(1)
		return
	ghost.present(track, 1, Vector3.ZERO, true)
	var meshes := ghost.find_children("*", "MeshInstance3D", true, false)
	var visible_parts := 0
	for part in meshes:
		if not part.is_visible_in_tree():
			continue
		visible_parts += 1
		var paint := part.get_active_material(0) as StandardMaterial3D
		if not paint or paint.no_depth_test or paint.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA \
				or paint.albedo_color.a <= 0 or paint.albedo_color.a > 0.5 \
				or part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or part.material_overlay:
			push_error("Ghost should be translucent, depth tested, shadowless and free of overlays")
			quit(1)
			return
	if visible_parts == 0 or not ghost.find_children("*", "CollisionObject3D", true, false).is_empty():
		push_error("Reduced motion still needs a visible, nonphysical ghost")
		quit(1)
		return
	ghost.present(track, 1, Vector3.ZERO, true)
	if ghost.find_children("*", "MeshInstance3D", true, false).size() != meshes.size():
		push_error("Repeated frames accumulated ghost geometry")
		quit(1)
		return
	ghost.present(track, 1, track[1] + Vector3.RIGHT * 1.6, false)
	if not ghost.visible:
		push_error("Ghost must fade in outside the player clearance")
		quit(1)
		return
	for part in meshes:
		if part.is_visible_in_tree() and part.get_active_material(0).albedo_color.a >= 0.1:
			push_error("Ghost popped into view at the clearance boundary")
			quit(1)
			return
	ghost.present(PackedVector3Array([Vector3.INF]), 0, Vector3.ZERO, false)
	if ghost.visible or not ghost.position.is_finite():
		push_error("Nonfinite sample leaked into the scene")
		quit(1)
		return
	print("PASS archive ghost")
	quit()
