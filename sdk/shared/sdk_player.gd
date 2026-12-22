extends Node3D
## A single presentation shared by the player and the Studio turntable.
## Sample the original corridor clip functions directly so pause and timeline seeks are exact.
const Courier := preload("res://sdk_courier.gd")
const Part := preload("res://parts.gd")
const STRIDE := Courier.RUN_SPEED * Courier.RUN_CYCLE
const CLOTH := {
	"slate": ["526781", "768da0", "d4b27c"],
	"harbor": ["236068", "469287", "edb64e"],
	"moss": ["516243", "889257", "dbaa56"],
}

const DODGE_TICKS := 18
const COURIER_ID := "124"
var dodge_ticks := 0
var terminal := ""
var _fire_tick := -100
var _hurt_tick := -100
var body: MeshInstance3D
var _skeleton: Skeleton3D
var _joints := {}
var _run := 0.0
var _phase := 0.0

func _init(decl: Dictionary):
	var figure := Courier.build()
	add_child(figure)
	_skeleton = figure.get_node("Skeleton")
	for bone in Courier.BONES:
		_joints[bone] = _skeleton.find_bone(bone)
	body = _skeleton.get_node("CourierBody")
	var model := Courier.body()
	if decl.shape == "pilot":
		# Brass ear defenders and a short flying collar around the hood.
		for side in [-1, 1]:
			model.box(Vector3(0.148*side, 1.65, 0), Vector3(0.055, 0.135, 0.115), "ochre", "head")
			model.box(Vector3(0.176*side, 1.65, 0), Vector3(0.012, 0.082, 0.064), "hide", "head")
		model.prism(Vector3(0, 1.485, 0), Vector3(0.39, 0.085, 0.34), "bone", 0.91, 0.45, "chest")
	elif decl.shape == "guard":
		for side in [-1, 1]:
			var joint := "upper_arm_L" if side == -1 else "upper_arm_R"
			model.prism(Vector3(0.272*side, 1.41, 0), Vector3(0.224, 0.16, 0.28), "olive", 0.67, 0.43, joint)
			model.box(Vector3(0.367*side, 1.382, 0), Vector3(0.018, 0.033, 0.16), "ochre", joint)
		model.box(Vector3(0, 1.28, 0.17), Vector3(0.29, 0.39, 0.13), "hide", "chest")
	for part in decl.parts:
		var pivot: Vector3 = Courier.BONES[part.bone][0]
		var points := []
		var v: Array = part.vertices
		for i in range(0, v.size(), 3):
			points.append(pivot + Vector3(v[i], v[i+1], v[i+2])/1000.0)
		var indices: Array = part.indices
		for i in range(0, indices.size(), 3):
			# Part.face takes glTF's counter-clockwise winding and builds engine fronts.
			model.face([points[indices[i]], points[indices[i+1]], points[indices[i+2]]], "ochre", part.bone)
	body.mesh = _paint(model.build(Vector3.ZERO, _joints), CLOTH[decl.palette])
	_apply(Courier.idle_pose(0))

func _paint(source: ArrayMesh, palette: Array) -> ArrayMesh:
	var result := ArrayMesh.new()
	var swatches := {}
	for i in 3:
		# The ArrayMesh round trip quantizes color to 8 bits per linear channel.
		var original := Color(Part.PALETTE[["coat", "olive", "ochre"][i]]).srgb_to_linear()
		swatches[original] = Color(palette[i]).srgb_to_linear()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var slot := source.surface_get_name(surface)
		if slot == "matte":
			for i in colors.size():
				var c := colors[i]
				for old: Color in swatches:
					if absf(c.r-old.r) < 0.004 and absf(c.g-old.g) < 0.004 and absf(c.b-old.b) < 0.004:
						colors[i] = swatches[old]
						break
			arrays[Mesh.ARRAY_COLOR] = colors
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_name(surface, slot)
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.69
		material.emission_enabled = true
		material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		material.emission = Color.WHITE
		material.emission_energy_multiplier = 1.7 if slot == "glow" else 0.18
		result.surface_set_material(surface, material)
	return result

func _apply(pose: Dictionary):
	for bone in _joints:
		_skeleton.set_bone_pose_rotation(_joints[bone], Courier.turn(bone, pose.get(bone, Vector3.ZERO)))
	var shift: Vector3 = pose.get("hips_offset", Vector3.ZERO)
	_skeleton.set_bone_pose_position(_joints.hips, Courier.BONES.hips[0] + Vector3(shift.x, shift.y, -shift.z))

func _mix(base: Dictionary, overlay: Dictionary, weight: float, partial := false):
	if weight <= 0.0:
		return
	for joint in (overlay.keys() if partial else _joints.keys() + ["hips_offset"]):
		var start: Vector3 = base.get(joint, Vector3.ZERO)
		base[joint] = start.lerp(overlay.get(joint, Vector3.ZERO), weight)

func consume(events: Array):
	for event in events:
		match event.eventType:
			"launch":
				if event.primaryId == COURIER_ID:
					_fire_tick = event.tick
			"nodeHit":
				if event.secondaryId == COURIER_ID:
					_fire_tick = event.tick
			"damage":
				if event.secondaryId == COURIER_ID:
					_hurt_tick = event.tick

func _accent(pose: Dictionary, motion: String, phase: float, reduced := false):
	if motion == "dodge":
		# Sample the whole 12-frame lab gesture across all 18 accepted dodge ticks.
		var blend := smoothstep(0.0, 4.0/18.0, phase) * (1.0-smoothstep(12.0/18.0, 19.0/18.0, phase))
		_mix(pose, Courier.dodge_pose(0.5 if reduced else phase), 0.27 if reduced else blend)
	else:
		var blend := smoothstep(0.0, 0.15, phase) * (1.0-smoothstep(0.66, 1.0, phase))
		_mix(pose, Courier.pose(motion, phase), blend * (0.24 if reduced else 1.0), true)

func scrub(motion: String, phase: float):
	if motion in ["fire", "hurt", "dodge"]:
		var base := Courier.idle_pose(0.0)
		_accent(base, motion, phase)
		_apply(base)
	else:
		_apply(Courier.pose(motion, phase))

func locomotion(tick: int, elapsed: int, distance: float, reduced: bool):
	# A terminal snapshot freezes the game clock. Show its settled pose immediately.
	if terminal in ["death", "lockdown", "clear", "extracted"]:
		scrub("defeat" if terminal in ["death", "lockdown"] else "complete", 1.0)
		return
	if elapsed < 0:
		_run = 0.0
		_phase = 0.0
		_fire_tick = -100
		_hurt_tick = -100
	if elapsed > 0:
		_run = move_toward(_run, 1.0 if distance > 0.0 else 0.0, elapsed/7.0)
		_phase = fposmod(_phase + distance/STRIDE, 1.0) if _run > 0.0 else 0.0
	var pose := Courier.idle_pose(0.0 if reduced else fposmod(tick / 180.0, 1.0))
	if _run > 0.0 and not reduced:
		_mix(pose, Courier.run_pose(_phase), _run)
	if dodge_ticks > 0:
		_accent(pose, "dodge", (DODGE_TICKS + 1.0 - dodge_ticks) / DODGE_TICKS, reduced)
	if tick >= _fire_tick and tick < _fire_tick + 15:
		_accent(pose, "fire", (tick - _fire_tick + 1.0) / 15.0, reduced)
	if tick >= _hurt_tick and tick < _hurt_tick + 18:
		_accent(pose, "hurt", (tick - _hurt_tick + 1.0) / 18.0, reduced)
	_apply(pose)
