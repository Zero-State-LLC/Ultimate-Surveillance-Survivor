extends SceneTree
## P3 SDK-A06/A08/A13. Confirm a real custom VAT mesh, unchanged cues and bounded batching.
const Horde := preload("res://horde_mesh.gd")
const Actor := preload("res://sdk_actor.gd")
var failures := 0

func expect(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func _initialize():
	run.call_deferred()

# The headless renderer exposes the uploaded buffer even where its instance getter is a stub.
func _instance(active: MultiMeshInstance3D) -> Color:
	var data := active.multimesh.buffer
	return Color(data[16], data[17], data[18], data[19])

func run():
	var horde := Horde.new()
	root.add_child(horde)
	if not horde.has_method("bind_skin") or not horde.has_method("consume"):
		printerr("FAIL The horde has no custom role or event binding")
		quit(1)
		return
	var original_vat = horde.vat
	var original: ArrayMesh = horde.vat.meshes[0]
	var drone: ArrayMesh = horde.vat.meshes[1]
	var digest := horde.vat.vat_digest()
	# R5 revises the six visual bakes. R4 was 170e4b9fe9fc30beac79a10c9d345ad9671f72a12cd502d2b676533a7d3610d6.
	expect(digest == "c7f3ce437eb424d3d99643e34a20ce79b9c364c20cf84cc93ffcdf231ea62c94", "R6 six-role VAT position and normal pin")
	var decl := Actor.template("enemy")
	var saved := var_to_bytes(decl)
	horde.bind_skin(decl)
	horde.reset()
	expect(saved == var_to_bytes(decl), "Skin input is immutable")
	var selected_vat = horde.vat
	var clerk: ArrayMesh = horde.vat.meshes[0]
	var geo := clerk.surface_get_arrays(0)
	var v: PackedVector3Array = geo[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = geo[Mesh.ARRAY_NORMAL]
	expect(clerk.get_aabb().end.y < 2.6 and absf(clerk.get_aabb().position.y) < 0.06, "Vendor scale and ground")
	expect(v.size() <= 5400 and v.size() > original.surface_get_array_len(0), "Custom clerk stays inside triangle budget")
	for i in range(0, v.size(), 3):
		expect((v[i+2]-v[i]).cross(v[i+1]-v[i]).dot(normals[i]) > 0, "Outward clockwise clerk triangle")
	expect(geo[Mesh.ARRAY_COLOR][0] != original.surface_get_arrays(0)[Mesh.ARRAY_COLOR][0], "Custom palette")
	var stock := original.surface_get_arrays(0)
	for i in original.surface_get_array_len(0):
		if stock[Mesh.ARRAY_TEX_UV2][i].y > 0.5:
			expect(geo[Mesh.ARRAY_COLOR][i] == stock[Mesh.ARRAY_COLOR][i] and v[i] == stock[Mesh.ARRAY_VERTEX][i], "Unchanged Vendor signal color and position")
	expect(drone.surface_get_arrays(0) == horde.vat.meshes[1].surface_get_arrays(0), "Other archetypes are unchanged")
	var vendor := {"id": "125", "kind": "victorianVendor", "x": 256, "z": 256, "y": 0, "hp": 40, "aware": true}
	var state := {"tick": 40, "pulse": {"enemies": [vendor], "forecasts": [{"sourceId": "125", "hitTick": 41}]}}
	var before := var_to_bytes(state)
	horde.present(state, {}, false, true, "high")
	expect(var_to_bytes(state) == before, "Warning projection is read-only")
	var active := horde.get_child(0) as MultiMeshInstance3D
	expect(active.multimesh.mesh == clerk and active.multimesh.visible_instance_count == 1, "Actual chunk uses the selected vendor")
	var data := _instance(active)
	expect(is_equal_approx(data.g, 2.0) and data.b > 0.99, "Warning track precedes hit")
	state.tick = 41
	state.pulse.forecasts.clear()
	horde.consume([{"tick": 41, "eventType": "evaded", "primaryId": "125", "payload": {"kind": "victorianVendor"}}])
	horde.present(state, {}, false, false, "high")
	data = _instance(active)
	expect(is_equal_approx(data.g, 2.0) and data.b > 0.99, "Confirmed release through the cast")
	state.tick = 53
	horde.present(state, {}, false, false, "high")
	data = _instance(active)
	expect(data.b > 0.0 and data.b < 1.0, "Recovery blends out")
	state.tick = 59
	horde.present(state, {}, false, false, "high")
	expect(is_equal_approx(_instance(active).g, 1.0), "Pursuit resumes")
	horde.present(state, {}, false, false, "performance", Vector3(-30,25,0))
	var far_mesh: ArrayMesh = active.multimesh.mesh
	var far := far_mesh.surface_get_arrays(0)
	var count := far_mesh.surface_get_array_len(0)
	expect(count < v.size() and count == original.surface_get_array_len(0), "Distant Vendor drops just the extra clerk trim")
	expect(far[Mesh.ARRAY_VERTEX] == v.slice(0,count) and far[Mesh.ARRAY_TEX_UV2] == geo[Mesh.ARRAY_TEX_UV2].slice(0,count), "Far mesh preserves all lamp and VAT indices")
	horde.present(state, {}, false, false, "high", Vector3(-30,25,0))
	expect(active.multimesh.mesh == clerk, "High retains detail at the same distance")
	horde.present(state, {}, false, false, "high", Vector3(-50,25,0))
	expect(active.multimesh.mesh == far_mesh, "High switches to reduced detail farther away")
	horde.present(state, {}, false, false, "performance", Vector3(150,0,0))
	expect(horde.stats().visible_instances == 0, "Respect culling at 140 m")
	var entities := []
	for id in 1000:
		var enemy := vendor.duplicate()
		enemy.id = str(1000+id)
		enemy.x = (id%32)*512
		enemy.z = (id/32)*512
		entities.append(enemy)
	state.pulse.enemies = entities
	horde.present(state, {}, true, true, "performance")
	var stats := horde.stats()
	expect(stats.visible_instances == 1000 and stats.skeleton_nodes == 0 and stats.animation_player_nodes == 0 and stats.physics_nodes == 0, "Instanced horde only")
	expect(horde.vat.materials[0].get_shader_parameter("reduced_motion") and horde.vat.materials[0].get_shader_parameter("high_contrast"), "Retain access flags")
	horde.bind_skin({})
	horde.reset()
	expect(digest == horde.vat.vat_digest() and horde.vat.meshes[0].surface_get_arrays(0) == original.surface_get_arrays(0), "Restored official vendor")
	expect(original_vat == horde.vat, "Title does not rebake six unchanged stock meshes")
	horde.bind_skin(decl)
	horde.reset()
	expect(selected_vat == horde.vat, "Retry reuses the selected cast")
	for palette in ["slate", "harbor", "moss"]:
		for shape in ["guard", "pilot", "standard"]:
			decl.palette = palette
			decl.shape = shape
			horde.bind_skin(decl)
			horde.reset()
			var mesh: ArrayMesh = horde.vat.meshes[0]
			var size := mesh.surface_get_array_len(0)
			expect(size <= 700*3 and (size == count) == (shape == "standard"), "Distinct and bounded finish")
			expect((horde.vat.distant_vendor == null) == (shape == "standard"), "Drop only optional trim")
			expect(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].slice(0,count) == stock[Mesh.ARRAY_VERTEX], "All stock articulations retained")
	print("SDK horde | visible ", stats.visible_instances, " | triangles ", v.size()/3, " | failures ", failures)
	quit(1 if failures else 0)
