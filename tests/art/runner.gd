extends SceneTree
## #25 U-16 A02/A05/A14. Measure the staged courier's visible shoes in world space.
const Courier := preload("res://courier.gd")
var actor := Courier.new()
var failures := 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func _initialize():
	call_deferred("run")

func run():
	root.add_child(actor)
	var normal := Vector3(0,8,-1).normalized()
	var travel := Vector3(0,-1,-8).normalized()
	var last := {}
	var plants := 0
	var lifts := {}
	for tick in 40:
		var at := travel * tick * 0.075
		actor.pose(at,normal,tick)
		var low := INF
		var planted := false
		for part: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
			if not (part.mesh is BoxMesh and is_equal_approx(part.scale.y,0.036)):
				continue
			var foot := part.global_transform * (Vector3.DOWN * 0.5)
			var above := normal.dot(foot-at)
			low = minf(low,above)
			if above > 0.12:
				lifts[part] = true
			if absf(above)<0.002 and last.has(part) and foot.distance_to(last[part]) < 0.002:
				planted = true
			last[part] = foot
		plants += int(planted)
		check(absf(low)<0.002,"One sole rests flat on the inclined street")
	check(plants>=32 and lifts.size()==2,"Alternating feet must stay planted through support and clear the ground in swing")
	# Regression: unshaded ground halo must not mutate the shared CYAN suit material used by visor/chevron.
	var halo_part: MeshInstance3D = null
	var cyan_suit_parts := 0
	for part: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if part.mesh is TorusMesh:
			halo_part = part
			continue
		var mat := part.material_override as StandardMaterial3D
		if mat and mat.albedo_color.is_equal_approx(Color(Courier.CYAN)):
			cyan_suit_parts += 1
			check(mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and mat.emission_enabled,
				"Courier cyan visor/chevron retains shaded emissive material")
	check(halo_part != null and (halo_part.material_override as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"Ground halo stays unshaded")
	check(cyan_suit_parts >= 3, "Courier visor and parcel chevron use shaded cyan material")
	dodge()
	print("Courier planted intervals ",plants," of 39, failures ",failures)
	quit(1 if failures else 0)

func highest() -> Vector3:
	var top := Vector3.DOWN
	for part: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if part.global_position.y>top.y:
			top = part.global_position
	return top

func dodge():
	var state := {"tick":0,"player":{"facingX":127,"facingZ":0,"dodgeTicks":0}}
	actor.pose(Vector3.ZERO,Vector3.UP,0)
	var standing := highest()
	state.tick = 9
	state.player.dodgeTicks = 10
	var saved := var_to_bytes(state)
	var at := Vector3(2,0,0)
	actor.presentation(state,false)
	actor.pose(at,Vector3.UP,9)
	var tuck := highest()-at
	check(tuck.y<standing.y-0.28 and tuck.x>0.4,"Dodge loads low into accepted facing")
	actor.presentation(state,false)
	actor.pose(at,Vector3.UP,9)
	check((highest()-at).is_equal_approx(tuck),"Repeated capture freezes the dodge")
	actor.presentation(state,true)
	actor.pose(at,Vector3.UP,9)
	var reduced := highest()-at
	check(reduced.y>tuck.y+0.2 and reduced.y<standing.y-0.035,"Reduced motion keeps a shallower brace immediately")
	actor.presentation(state,false)
	actor.pose(at,Vector3.UP,9)
	check((highest()-at).is_equal_approx(tuck),"Returning to full motion restores the same accepted pose")
	check(saved==var_to_bytes(state),"Presentation preserves snapshot")
	state.tick = 17
	state.player.dodgeTicks = 2
	actor.presentation(state,false)
	actor.pose(at,Vector3.UP,17)
	var recovering := highest()-at
	check(recovering.y>tuck.y+0.2 and recovering.y<standing.y,"A blocked dodge eases upright before expiry")
	state.tick = 19
	state.player.dodgeTicks = 0
	actor.presentation(state,false)
	actor.pose(at,Vector3.UP,19)
	check(is_equal_approx(highest().y,standing.y),"Blocked courier settles without fake travel")
