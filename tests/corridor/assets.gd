extends SceneTree
## Cast budgets and animation contract, measured on the generated assets.
## godot --headless --path lab/corridor --script <absolute test path>
## Budgets are the ones in docs/art/ASSET_BUDGETS.md.

const HOSTILE_TRIANGLES := 1800
const BOSS_TRIANGLES := 2500
const COURIER_TRIANGLES := 2500
const BONES := 24
const SLIP := 0.02
## kind: [lowest top, highest top, parts]
const HOSTILES := {
	"autonomousInformant": [0.9, 1.9, ["antenna", "leg_L", "leg_R", "shin_L", "shin_R"]],
	"fogAnalyticsCloud": [1.0, 2.4, ["pod_0", "pod_1", "pod_2", "pod_3", "pod_4", "pod_5", "ring"]],
	"cableCarCorrelator": [1.2, 2.6, ["bell", "leg_L", "leg_R", "shin_L", "shin_R"]],
	"sutroSignalWitch": [1.6, 3.4, ["dish", "head", "mast"]],
	"victorianVendor": [1.2, 2.6, ["awning", "drawer", "leg_L", "leg_R", "shin_L", "shin_R"]],
	"improperSearchDaemon": [1.6, 3.2, ["crown", "ring"]],
	"algorithmicModerate": [2.0, 4.2, ["pylons", "scales"]],
}
const CLIPS := {"idle": 3.0, "run": 0.5, "dodge": 0.2, "hurt": 0.3, "fire": 0.25, "defeat": 1.1, "complete": 1.0}

var _problems: PackedStringArray = []

func _initialize() -> void:
	_check.call_deferred()

func _triangles(node: Node) -> int:
	var total := 0
	for item in [node] + node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = item.mesh
		for i in mesh.get_surface_count():
			var label: String = mesh.surface_get_name(i)
			if label != "matte" and label != "glow":
				_problems.append("%s: unexpected surface %s" % [item.name, label])
			var arrays: Array = mesh.surface_get_arrays(i)
			if arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_COLOR] == null:
				_problems.append("%s: surface needs normals and vertex colour" % item.name)
			total += arrays[Mesh.ARRAY_VERTEX].size() / 3
	return total

func _span(node: Node3D, origin := Transform3D.IDENTITY) -> Vector2:
	var here := origin * node.transform
	var span := Vector2(INF, -INF)
	if node is MeshInstance3D and node.mesh:
		var box: AABB = here * node.mesh.get_aabb()
		span = Vector2(box.position.y, box.end.y)
	for child in node.get_children():
		if child is Node3D:
			var inner := _span(child, here)
			span = Vector2(minf(span.x, inner.x), maxf(span.y, inner.y))
	return span

## Forward kinematics for one leg from a pose: the ball of the foot in root space.
func _ball(courier, pose: Dictionary, side: String) -> Vector3:
	var at := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	var chain := ["hips", "thigh_" + side, "shin_" + side, "foot_" + side]
	for i in chain.size():
		var bone: String = chain[i]
		var head: Vector3 = courier.BONES[bone][0]
		var parent: Vector3 = courier.BONES[chain[i - 1]][0] if i > 0 else Vector3.ZERO
		at += turn * (head - parent)
		if i == 0:
			var shift: Vector3 = pose.get("hips_offset", Vector3.ZERO)
			at += Vector3(shift.x, shift.y, -shift.z)
		turn = turn * courier.turn(bone, pose.get(bone, Vector3.ZERO))
	return at + turn * Vector3(0, courier.BALL.y, -courier.BALL.x)

func _check() -> void:
	var hostiles = load("res://hostiles.gd")
	var courier = load("res://courier.gd")
	var facts := {}
	for kind in hostiles.KINDS:
		var root: MeshInstance3D = hostiles.build(kind)
		if root == null or root.name != kind:
			_problems.append("%s: not built" % kind)
			continue
		var count := _triangles(root)
		facts[kind] = count
		var limit := BOSS_TRIANGLES if kind == "algorithmicModerate" else HOSTILE_TRIANGLES
		if count > limit:
			_problems.append("%s: %d triangles over budget %d" % [kind, count, limit])
		if HOSTILES.has(kind):
			var rule: Array = HOSTILES[kind]
			var span := _span(root)
			if span.x < -0.06 or span.y < rule[0] or span.y > rule[1]:
				_problems.append("%s: stands %.2f..%.2f m" % [kind, span.x, span.y])
			var parts := []
			for child in root.find_children("*", "MeshInstance3D", true, false):
				parts.append(String(child.name))
			parts.sort()
			if parts != rule[2]:
				_problems.append("%s: parts %s" % [kind, parts])
		root.free()

	var figure: Node3D = courier.build()
	root.add_child(figure)
	var skeleton := figure.get_node_or_null("Skeleton") as Skeleton3D
	var player := figure.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if skeleton == null or player == null or figure.get_node_or_null("Skeleton/CourierBody") == null:
		_problems.append("courier: expected Figure > Skeleton > CourierBody and an AnimationPlayer")
	else:
		var body := figure.get_node("Skeleton/CourierBody") as MeshInstance3D
		facts["courier"] = _triangles(body)
		if facts["courier"] > COURIER_TRIANGLES:
			_problems.append("courier: %d triangles over budget" % facts["courier"])
		if skeleton.get_bone_count() != courier.BONES.size() or skeleton.get_bone_count() > BONES or body.skin == null:
			_problems.append("courier: skeleton or skin mismatch")
		var span := _span(figure)
		if span.x < -0.06 or span.y < 1.7 or span.y > 1.95:
			_problems.append("courier: stands %.2f..%.2f m" % [span.x, span.y])
		for clip in CLIPS:
			var found := player.get_animation(clip)
			if found == null or not is_equal_approx(found.length, CLIPS[clip]):
				_problems.append("courier: clip %s missing or wrong length" % clip)
			elif found.get_track_count() != courier.BONES.size() + 1:
				_problems.append("courier: clip %s must key every bone and the hip position" % clip)
		# Planted-foot slip: while a foot is in stance, its ball must stay fixed on the ground as
		# the root travels at the gameplay run speed.
		var slip := 0.0
		var sink := 0.0
		for i in 240:
			var t := i / 240.0
			var pose: Dictionary = courier.run_pose(t)
			for side in ["L", "R"]:
				var q := fposmod(t + (0.0 if side == "L" else 0.5), 1.0)
				if q >= courier.STANCE:
					continue
				var ball := _ball(courier, pose, side)
				var forward: float = -ball.z + courier.RUN_SPEED * courier.RUN_CYCLE * q
				slip = maxf(slip, absf(forward - courier.FRONT))
				sink = maxf(sink, absf(ball.y))
		facts["slip_m"] = snappedf(slip, 0.0001)
		facts["sink_m"] = snappedf(sink, 0.0001)
		if slip > SLIP or sink > SLIP:
			_problems.append("courier: planted foot slips %.3f m and leaves the ground by %.3f m" % [slip, sink])
	figure.free()

	for line in _problems:
		printerr("FAIL ", line)
	if not _problems.is_empty():
		quit(1)
		return
	print(JSON.stringify(facts))
	print("PASS cast assets")
	quit()
