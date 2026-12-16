extends SceneTree
## DENSITY-1 (#40, A05/A12/A15): MultiMesh chunked presentation infrastructure,
## setup order, 2048-slot bulk buffer, custom_aabb, 1000-instance projection,
## and bit-identical kernel digest parity when presentation is stubbed.

const HordeMesh := preload("res://horde_mesh.gd")
var failed := false

func check(ok: bool, msg: String):
	if not ok:
		print("FAIL ", msg)
		failed = true

func _initialize():
	call_deferred("_run")

func _run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.patrol = true
	game.network = true
	check(game.reset(), "reset patrol encounter")

	var st: Dictionary = game.horde.stats()
	check(st.max_per_chunk == 2048, "pre-allocated 2048 slots per chunk/archetype")
	check(st.buffer_floats == 2048 * 20, "bulk buffer allocated at instance_count * 20 (40960 floats)")
	check(st.chunks >= 1 and st.allocated_slots >= 2048 * HordeMesh.Vat.ARCH_COUNT, "spatial chunks pre-provisioned")
	check(st.physics_nodes == 0 and st.skeleton_nodes == 0 and st.animation_player_nodes == 0,
		"zero physics/skeleton/AnimationPlayer nodes in MultiMesh layer")

	# Verify tight custom_aabb on every MultiMeshInstance3D.
	var mm_nodes: Array = game.horde.find_children("*", "MultiMeshInstance3D", true, false)
	check(mm_nodes.size() == st.chunks * HordeMesh.Vat.ARCH_COUNT, "one MultiMeshInstance3D per chunk per archetype")
	var aabbs_before := []
	for n: MultiMeshInstance3D in mm_nodes:
		check(n.custom_aabb.has_volume() and n.custom_aabb.size.x == HordeMesh.CHUNK_SIZE,
			"tight custom_aabb set on MultiMeshInstance3D")
		check(n.multimesh.instance_count == 2048, "instance_count locked at 2048")
		check(n.multimesh.transform_format == MultiMesh.TRANSFORM_3D and n.multimesh.use_colors and n.multimesh.use_custom_data,
			"mandatory setup flags preserved")
		aabbs_before.append(n.custom_aabb)

	# Project 1,000 synthetic static instances across multiple spatial chunks.
	var synth := []
	var kinds := ["victorianVendor", "interceptorDrone", "fogAnalyticsCloud", "relayWarden", "autonomousInformant", "sutroSignalWitch"]
	for i in 1000:
		var gx := (i % 40) - 20
		var gz := int(i / 40) - 12
		synth.append({
			"id": str(500 + i),
			"kind": kinds[i % kinds.size()],
			"x": gx * 1024,
			"y": 0,
			"z": gz * 1024,
			"hp": 40,
			"aware": false,
		})
	var t0 := Time.get_ticks_usec()
	game.horde.present_synthetic(synth, 10, true, false, "performance")
	var first_us := Time.get_ticks_usec() - t0
	var s1: Dictionary = game.horde.stats()
	check(s1.visible_instances == 1000, "1000 static instances projected: got " + str(s1.visible_instances))
	check(s1.active_chunks >= 2, "distributed across multiple spatial chunks: " + str(s1.active_chunks))
	check(s1.dirty_uploads > 0, "initial dirty chunk uploads performed")

	# Verify merged vertical bounds on chunk (-1, 0) where Residential Wedge (y=0) and Service Seam (y=4) share a 64m chunk.
	if game.horde._chunks.has(Vector2i(-1, 0)):
		var merged_aabb: AABB = game.horde._chunks[Vector2i(-1, 0)].aabb
		check(merged_aabb.position.y <= 0.0 and merged_aabb.end.y >= 10.0,
			"chunk (-1,0) custom_aabb spans both y=0 Residential Wedge and y=4 Service Seam: " + str(merged_aabb))

	# Repeat identical frame: dirty-chunk filter skips redundant buffer uploads.
	game.horde.present_synthetic(synth, 10, true, false, "performance")
	var s2: Dictionary = game.horde.stats()
	check(s2.visible_instances == 1000 and s2.dirty_uploads == 0,
		"clean chunks skip redundant uploads: got " + str(s2.dirty_uploads))

	# Regression: moving player focus to opposite side under reduced=true changes yaw and MUST trigger dirty upload.
	game.horde.present_synthetic([{"id": "901", "kind": "interceptorDrone", "x": 0, "y": 0, "z": 0, "hp": 34, "aware": true}], 10, true, false, "performance", Vector3(-10, 0, 0))
	var yaw_a: float = game.horde._chunks[Vector2i(0, 0)].batches[1].buf[2]
	game.horde.present_synthetic([{"id": "901", "kind": "interceptorDrone", "x": 0, "y": 0, "z": 0, "hp": 34, "aware": true}], 10, true, false, "performance", Vector3(10, 0, 0))
	var yaw_b: float = game.horde._chunks[Vector2i(0, 0)].batches[1].buf[2]
	check(game.horde.stats().dirty_uploads > 0 and not is_equal_approx(yaw_a, yaw_b),
		"yaw flip under reduced=true triggers dirty upload without stale GPU transform")

	# Verify custom_aabb stayed fixed (no AABB recalculation spikes).
	for idx in mm_nodes.size():
		check(mm_nodes[idx].custom_aabb == aabbs_before[idx], "custom_aabb unchanged after bulk upload")

	# Verify kernel digest is 100% bit-identical when presentation is stubbed/disabled.
	var digests := []
	for stubbed in [false, true]:
		game.horde.disabled = stubbed
		game.projectiles.disabled = stubbed
		game.spectacle.disabled = stubbed
		check(game.reset(), "reset for parity check stubbed=" + str(stubbed))
		for step_i in 90:
			game._advance({"moveX": 127 if step_i < 30 else -127, "moveZ": -127 if step_i < 45 else 127,
				"dodge": step_i == 20, "interact": false, "targetCycle": step_i == 5, "choiceId": null})
			game._show_state()
		digests.append(game.course.kernel.digest())
		if stubbed:
			check(game.horde.stats().visible_instances == 0, "stubbed horde hides all instances")
			check(game.projectiles.stats().visible == 0, "stubbed projectiles hides all instances")
	check(digests[0] == digests[1], "kernel digest identical with presentation stubbed")

	await game.silence()
	game.queue_free()
	await process_frame
	if not failed:
		print("BENCH density infra 1000_us=", first_us)
		print("PASS density infra ", digests[0])
	quit(int(failed))
