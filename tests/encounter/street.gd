extends SceneTree
## U-05 A03. Check registration on a translated Residential pad.
const Street := preload("res://street_detail.gd")

func _initialize():
	call_deferred("_check")

func _check():
	var street := Street.new()
	root.add_child(street)
	var recipe := {"surfaces":[{"id":"21","x":2560,"y":512,"z":-768}]}
	var before := recipe.duplicate(true)
	street.install(recipe)
	var meshes := street.find_children("*","MeshInstance3D",true,false)
	if recipe != before or meshes.size() != 1 or not _registered(meshes[0]):
		print("FAIL street registration")
		quit(1)
		return
	print("PASS street")
	quit()

func _registered(node: MeshInstance3D) -> bool:
	if node.mesh.get_surface_count() != 1:
		return false
	var corners := {}
	var west_foundation := false
	var approach := false
	for point in node.mesh.get_faces():
		var p: Vector3 = node.to_global(point) - Vector3(10,2,-3)
		if p.x < -25 and p.y < 0 and absf(p.z) > 3:
			west_foundation = true
		if p.x < -10 and p.x > -16 and p.z > 0.2 and p.z < 3.1:
			approach = true
		if not p.is_finite() or p.y > 0.03:
			return false
		if absf(absf(p.x)-6.85)<1.16 and absf(absf(p.z)-5.55)<0.35:
			corners[Vector2(signf(p.x), signf(p.z))] = true
	return corners.size() == 4 and west_foundation and approach
