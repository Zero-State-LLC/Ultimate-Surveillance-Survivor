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
	settle_and_coat()
	dodge()
	print("Courier planted intervals ",plants," of 39, failures ",failures)
	quit(1 if failures else 0)

func settle_and_coat():
	var runner := Courier.new()
	root.add_child(runner)
	runner.pose(Vector3.ZERO, Vector3.UP, 0)
	var rest_top := _highest_of(runner).y
	var max_tail_rot := 0.0
	var tail_nodes := []
	var back_tail: Node3D = null
	for child in runner.find_children("CoatTail*", "Node3D", true, false):
		tail_nodes.append(child)
		if child.name == "CoatTailBack":
			back_tail = child
	check(tail_nodes.size() >= 2 and back_tail != null, "Courier has hinged lower coat-tail panels")
	var at := Vector3.ZERO
	var trailed_back := false
	for tick in range(1, 21):
		at = Vector3(0, 0, -tick * 0.075)
		runner.pose(at, Vector3.UP, tick)
		for tail: Node3D in tail_nodes:
			max_tail_rot = maxf(max_tail_rot, absf(tail.rotation.x) + absf(tail.rotation.z))
		if back_tail != null and back_tail.rotation.x < -0.18:
			# Negative X rotation trails the hanging back hem toward +Z (behind the -Z-facing runner).
			var hem_world := back_tail.global_transform * Vector3(0, -0.28, 0.03)
			if hem_world.z > back_tail.global_position.z + 0.08:
				trailed_back = true
	check(max_tail_rot > 0.08 and trailed_back, "Hinged coat-tail panels stream backward (+Z) during run stride")
	# Stop cleanly at tick 21..36: expect a subtle damped stop-settle dip, zero foot slip, and full recovery.
	var dipped := false
	for tick in range(21, 37):
		runner.pose(at, Vector3.UP, tick)
		var top_y := _highest_of(runner).y
		if tick <= 26 and top_y < rest_top - 0.008:
			dipped = true
		if tick == 23:
			# Verify repeated capture on the same tick freezes mid-settle, and reduced toggle restores cleanly.
			var mid_state := {"tick": 23, "player": {"facingX": 0, "facingZ": -127, "dodgeTicks": 0}}
			runner.pose(at, Vector3.UP, 23)
			check(is_equal_approx(_highest_of(runner).y, top_y), "Repeated capture freezes mid-settle pose")
			runner.presentation(mid_state, true)
			runner.pose(at, Vector3.UP, 23)
			check(absf(_highest_of(runner).y - rest_top) < 0.001, "Reduced toggle suppresses active settle immediately")
			runner.presentation(mid_state, false)
			runner.pose(at, Vector3.UP, 23)
			check(is_equal_approx(_highest_of(runner).y, top_y), "Unpausing reduced restores exact mid-settle pose")
		var low := INF
		for part: MeshInstance3D in runner.find_children("*", "MeshInstance3D", true, false):
			if part.mesh is BoxMesh and is_equal_approx(part.scale.y, 0.036):
				low = minf(low, (part.global_transform * (Vector3.DOWN * 0.5)).y)
		check(absf(low) < 0.002, "Courier soles stay planted through stop-settle at tick " + str(tick))
	check(dipped, "Stopping from run produces a damped tick-driven settle dip")
	check(absf(_highest_of(runner).y - rest_top) < 0.001, "Courier settles back to exact standing height")
	# Teleport (>= 1.0 m discontinuity) after running must NOT trigger a spurious stop-settle.
	for tick in range(37, 42):
		at = Vector3(0, 0, -20 * 0.075 - (tick - 36) * 0.075)
		runner.pose(at, Vector3.UP, tick)
	var teleported := at + Vector3(5.0, 0, 0)
	runner.pose(teleported, Vector3.UP, 42)
	check(absf(_highest_of(runner).y - rest_top) < 0.001, "Teleport discontinuity does not trigger run stop-settle")
	# Reduced motion prevents new stop-settle when running stops.
	var state := {"tick": 45, "player": {"facingX": 0, "facingZ": -127, "dodgeTicks": 0}}
	runner.presentation(state, true)
	for tick in range(46, 51):
		at = teleported + Vector3(0, 0, -(tick - 45) * 0.075)
		runner.pose(at, Vector3.UP, tick)
	runner.pose(at, Vector3.UP, 51)
	check(absf(_highest_of(runner).y - rest_top) < 0.001, "Reduced motion suppresses stop-settle immediately")
	runner.queue_free()

func _highest_of(node: Node3D) -> Vector3:
	var top := Vector3.DOWN
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if part.global_position.y > top.y:
			top = part.global_position
	return top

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
