extends SceneTree
## P3 SDK-A06/A08. Check the staged game asset and visible poses, including stock restoration.
const Runner := preload("res://courier.gd")
const Actor := preload("res://sdk_actor.gd")

var failures := 0
var runner := Runner.new()
var skeleton: Skeleton3D

func expect(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func _initialize():
	run.call_deferred()

func run():
	root.add_child(runner)
	if not runner.has_method("bind_skin"):
		printerr("FAIL Encounter courier cannot bind a skin")
		quit(1)
		return
	var suit := runner.find_children("*", "MeshInstance3D", true, false)
	runner.bind_skin(Actor.template())
	skeleton = runner.find_child("Skeleton", true, false)
	if not skeleton:
		printerr("FAIL No courier skeleton")
		quit(1)
		return
	expect(skeleton.get_bone_count() == 17, "17 corridor bones")
	var rests := {"hips": [0.0, 0.9, 0.0], "spine": [0.0, 1.02, 0.0], "chest": [0.0, 1.22, 0.0],
		"head": [0.0, 1.5, 0.0], "satchel": [-0.2, 0.98, 0.06]}
	for side in ["L", "R"]:
		var d := -1.0 if side == "L" else 1.0
		rests["coat_" + side] = [0.10*d, 0.90, 0.10]
		rests["upper_arm_" + side] = [0.245*d, 1.42, 0.0]
		rests["forearm_" + side] = [0.26*d, 1.14, 0.0]
		for leg in [["thigh_",0.88],["shin_",0.47],["foot_",0.09]]:
			rests[leg[0] + side] = [0.10*d, leg[1], 0.0]
	for bone in rests:
		var xyz: Array = rests[bone]
		var transform := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
		expect(transform.is_equal_approx(Transform3D(Basis.IDENTITY, Vector3(xyz[0], xyz[1], xyz[2]))), "Rest " + bone)
	var clips: AnimationPlayer = runner.find_child("AnimationPlayer", true, false)
	for clip in ["idle", "run", "hurt", "dodge", "complete", "fire", "defeat"]:
		expect(clips.has_animation(clip) and clips.get_animation(clip).get_track_count() == 18, clip + " keys")
	var mesh: MeshInstance3D = runner.find_child("CourierBody", true, false)
	expect(mesh.skin.get_bind_count() == 17 and mesh.mesh.get_surface_count() == 2, "Skin and named surfaces")
	var triangles := 0
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		triangles += vertices.size() / 3
		for i in vertices.size():
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			expect(weights[i*4] == 1.0 and weights[i*4+1] + weights[i*4+2] + weights[i*4+3] == 0 and joints[i*4] in range(17), "Rigid vertex")
	var box := mesh.mesh.get_aabb()
	expect(absf(box.position.y) < 0.06 and box.end.y < 1.95 and box.end.y > 1.7 and triangles <= 2500, "Ground, scale and budget")
	for part in suit:
		expect(part.is_visible_in_tree() == (part.mesh is TorusMesh), "Preserve only the ground marker")
	_motion()
	_events()
	_accessory()
	runner.bind_skin({})
	expect(not runner.find_child("Skeleton", true, false), "Stock restores without a hidden rig")
	for part in suit:
		expect(part.is_visible_in_tree(), "Restored stock suit")
	print("SDK courier | triangles ", triangles, " | failures ", failures)
	quit(1 if failures else 0)

func _motion():
	var slip := 0.0
	var sink := 0.0
	var normal := Vector3(0, 8, -1).normalized()
	var travel := Vector3(0, -1, -8).normalized()
	for tick in 91:
		var at := travel * tick * 0.075
		runner.pose(at, normal, tick)
		if tick < 30:
			continue
		for side in ["L", "R"]:
			var elapsed := (tick + (15 if side == "R" else 0)) % 30
			if elapsed > 10:
				continue
			var foot := skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + side))
			var ball := skeleton.global_transform * foot * Vector3(0, -0.09, -0.16)
			slip = maxf(slip, absf((ball-at).dot(travel) + 0.075*elapsed - 0.38))
			sink = maxf(sink, absf((ball-at).dot(normal)))
	print("SDK measured slip ", slip, " m | sink ", sink, " m")
	expect(slip <= 0.02 and sink <= 0.02, "Inclined planted foot")

func _head() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin

func _events():
	if not runner.has_method("consume"):
		expect(false, "Missing event binding")
		return
	var state := {"tick": 0, "player": {"facingX": 127, "facingZ": 0, "dodgeTicks": 0}}
	runner.presentation(state, false)
	runner.pose(Vector3.ZERO, Vector3.UP, 0)
	var standing := _head()
	for tick in range(1, 20):
		state.tick = tick
		state.player.dodgeTicks = 19 - tick
		var saved := var_to_bytes(state)
		runner.presentation(state, false)
		runner.pose(Vector3.ZERO, Vector3.UP, tick)
		var head := _head()
		if tick == 9:
			expect(head.y < standing.y - 0.32 and head.x > 0.4, "Dodge loads low along committed facing")
			runner.presentation(state, true)
			runner.pose(Vector3.ZERO, Vector3.UP, tick)
			expect(_head().y > head.y + 0.15 and _head().y < standing.y - 0.03, "Static reduced-motion dodge")
			runner.presentation(state, false)
			runner.pose(Vector3.ZERO, Vector3.UP, tick)
			expect(_head().is_equal_approx(head), "Repeat capture freezes the dodge")
		elif tick == 16:
			expect(head.y > standing.y - 0.25 and head.y < standing.y - 0.06, "Dodge is recovering at 16/18")
		elif tick == 19:
			expect(absf(head.y - standing.y) < 0.015, "After 18 ticks the normal idle returns")
		expect(saved == var_to_bytes(state), "Pose preserves committed state")
	var arm := skeleton.find_bone("forearm_R")
	var spine := skeleton.find_bone("spine")
	var fire := [{"tick": 20, "eventType": "launch", "primaryId": "124", "secondaryId": "128"}]
	var saved := var_to_bytes(fire)
	runner.consume(fire)
	runner.pose(Vector3.ZERO, Vector3.UP, 24)
	expect(skeleton.get_bone_pose_rotation(arm).get_angle() > 1.0, "A committed shot raises the arm")
	expect(var_to_bytes(fire) == saved, "Pose preserves the event journal")
	runner.pose(Vector3.ZERO, Vector3.UP, 35)
	expect(skeleton.get_bone_pose_rotation(arm).get_angle() < 0.4, "Fire one-shot expires")
	runner.consume([{"tick": 36, "eventType": "damage", "primaryId": "124", "secondaryId": "128"}])
	runner.pose(Vector3.ZERO, Vector3.UP, 40)
	expect(skeleton.get_bone_pose_rotation(spine).get_angle() < 0.10, "Hostile damage does not flinch the courier")
	runner.consume([{"tick": 41, "eventType": "damage", "primaryId": "128", "secondaryId": "124"}])
	runner.pose(Vector3.ZERO, Vector3.UP, 50)
	expect(skeleton.get_bone_pose_rotation(spine).get_angle() > 0.15, "Incoming damage flinches the courier")
	for outcome in ["death", "extracted"]:
		state.terminal = outcome
		runner.presentation(state, false)
		runner.pose(Vector3.ZERO, Vector3.UP, 51)
		expect((_head().y < 0.9) == (outcome == "death"), "Terminal pose " + outcome)

func _accessory():
	var decl := Actor.template()
	decl.parts = [{"bone": "head", "sha256": "a".repeat(64),
		"vertices": [-110,300,0, 0,390,0, 110,300,0], "indices": [0,1,2]}]
	runner.bind_skin(decl)
	var mesh: MeshInstance3D = runner.find_child("CourierBody", true, false)
	var arrays := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	skeleton = runner.find_child("Skeleton", true, false)
	var tip := vertices.find(Vector3(0,1.89,0))
	expect(tip >= 0 and bones[4*tip] == skeleton.find_bone("head"), "Imported geometry follows the selected bone at its rest origin")
