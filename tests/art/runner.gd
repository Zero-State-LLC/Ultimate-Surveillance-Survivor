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
	locomotion()
	interrupted_run()
	cues()
	budget()
	cast_on_launch()
	twist_limits()
	flinch_blend()
	idle_cycle()
	seekable()
	emitter_socket()
	print("Courier planted intervals ",plants," of 39, failures ",failures)
	quit(1 if failures else 0)

# The standing pose changes with the idle cycle, so standing references are taken at the same accepted tick
# from a fresh Courier that has stood still since it was created.
func _rest_top(tick: int, facing := Vector3(0,0,-127), reduced := false) -> float:
	var ref := Courier.new()
	root.add_child(ref)
	ref.presentation({"tick":tick,"player":{"facingX":int(facing.x),"facingZ":int(facing.z),"dodgeTicks":0}},reduced)
	ref.pose(Vector3.ZERO,Vector3.UP,tick)
	var top := _highest_of(ref).y
	ref.free()
	return top

func _rest_hood(tick: int, reduced := false) -> Vector3:
	var ref := Courier.new()
	root.add_child(ref)
	ref.presentation({"tick":tick,"player":{"facingX":0,"facingZ":-127,"dodgeTicks":0}},reduced)
	ref.pose(Vector3.ZERO,Vector3.UP,tick)
	var hood := _hood_point(ref)
	ref.free()
	return hood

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
	check(absf(_highest_of(runner).y - _rest_top(36)) < 0.001, "Courier settles back to exact standing height")
	# Teleport (>= 1.0 m discontinuity) after running must NOT trigger a spurious stop-settle.
	for tick in range(37, 42):
		at = Vector3(0, 0, -20 * 0.075 - (tick - 36) * 0.075)
		runner.pose(at, Vector3.UP, tick)
	var teleported := at + Vector3(5.0, 0, 0)
	runner.pose(teleported, Vector3.UP, 42)
	check(absf(_highest_of(runner).y - _rest_top(42)) < 0.001, "Teleport discontinuity does not trigger run stop-settle")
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
	check(absf(highest().y-_rest_top(19,Vector3(127,0,0))) < 0.0001,"Blocked courier settles without fake travel")


func _soles(model: Node3D) -> Array:
	var found := []
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.mesh is BoxMesh and is_equal_approx(part.scale.y,0.036):
			found.append(part)
	return found

func _lowest_corner(part: MeshInstance3D) -> float:
	var low := INF
	for x in [-0.5,0.5]:
		for z in [-0.5,0.5]:
			low = minf(low,(part.global_transform*Vector3(x,-0.5,z)).y)
	return low

# Starts, turns, a full reversal (pivot), a diagonal and a stop at kernel speed on flat ground.
# A sole must support the Courier every tick, planted soles must not slip more than 2 cm, soles must not
# sink, and both legs must close exactly on their ankles.
func locomotion():
	var model := Courier.new()
	root.add_child(model)
	var at := Vector3.ZERO
	var tick := 0
	var state := {"tick":0,"player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0}}
	var last := {}
	var slip := 0.0
	var sink := 0.0
	var gap := 0.0
	var unsupported := 0
	for leg in [[Vector3.FORWARD,30],[Vector3.BACK,30],[Vector3.RIGHT,24],[Vector3(-1,0,-1).normalized(),24],[Vector3.ZERO,24]]:
		var dir: Vector3 = leg[0]
		for k in int(leg[1]):
			at += dir*Courier.FULL_SPEED
			if dir != Vector3.ZERO:
				state.player.facingX = roundi(dir.x*127)
				state.player.facingZ = roundi(dir.z*127)
			state.tick = tick
			model.presentation(state,false)
			model.pose(at,Vector3.UP,tick)
			var supported := false
			for sole: MeshInstance3D in _soles(model):
				var bottom := sole.global_transform*(Vector3.DOWN*0.5)
				var low := _lowest_corner(sole)
				sink = minf(sink,low)
				if absf(bottom.y) < 0.002:
					supported = true
					if last.has(sole) and absf(last[sole].y) < 0.002:
						slip = maxf(slip,Vector2(bottom.x-last[sole].x,bottom.z-last[sole].z).length())
				last[sole] = bottom
			unsupported += int(not supported)
			for i in 2:
				var shin_end: Vector3 = model._knees[i].global_transform*(Vector3.DOWN*Courier.BONE)
				var ankle: Vector3 = model._heading.global_transform*(model._boots[i].position+Vector3.UP*Courier.ANKLE)
				gap = maxf(gap,shin_end.distance_to(ankle))
			tick += 1
	check(unsupported == 0,"A sole supports the Courier every tick through turns and the pivot: "+str(unsupported))
	check(slip <= 0.02,"Planted soles slip at most 2 cm through turns and the pivot: "+str(slip))
	check(sink >= -0.006,"Soles never sink into the street: "+str(sink))
	check(gap <= 0.01,"Both legs close on their ankles: "+str(gap))
	var resting := _soles(model).all(func(sole): return absf((sole.global_transform*(Vector3.DOWN*0.5)).y) < 0.002)
	check(resting,"Both soles rest on the street after the stop")
	print("Courier locomotion | slip ",snappedf(slip,0.0001)," m | sink ",snappedf(sink,0.0001)," m | leg gap ",snappedf(gap,0.0001)," m")
	model.free()

func _hood_point(model: Node3D) -> Vector3:
	return model._hood.global_position

func _glove_point(model: Node3D, i: int) -> Vector3:
	return model._elbows[i].global_transform*Vector3(0,-0.3,0)

# Hit react, death slump, extraction uplink and the win pose come from snapshot fields alone.
func cues():
	var model := Courier.new()
	root.add_child(model)
	var state := {"tick":100,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0},
		"pulse":{"enemies":[{"id":"9","kind":"autonomousInformant","x":512,"y":0,"z":0,"hp":30}]}}
	model.presentation(state,false)
	model.pose(Vector3.ZERO,Vector3.UP,100)
	var rest_hood := _hood_point(model)
	var rest_glove := _glove_point(model,1)
	state.pulse.lastDamage = {"sourceId":"9","tick":101,"amount":7}
	for t in [101,102,103]:
		state.tick = t
		var before := var_to_bytes(state)
		model.presentation(state,false)
		model.pose(Vector3.ZERO,Vector3.UP,t)
		check(var_to_bytes(state) == before,"Cue poses are read-only")
	check(_hood_point(model).x < _rest_hood(103).x-0.03,"A hit flinches the Courier away from its source: "+str(_hood_point(model)-_rest_hood(103)))
	model.presentation(state,true)
	model.pose(Vector3.ZERO,Vector3.UP,103)
	check(_hood_point(model).distance_to(_rest_hood(103,true)) < 0.002,"Reduced motion shows no hit flinch")
	for t in range(104,125):
		state.tick = t
		model.presentation(state,false)
		model.pose(Vector3.ZERO,Vector3.UP,t)
	check(_hood_point(model).distance_to(_rest_hood(124)) < 0.002,"The flinch recovers to the standing pose")
	state.extraction = {"active":"transitExit","hold":40,"routes":[{"kind":"transitExit","required":90}]}
	model.presentation(state,false)
	model.pose(Vector3.ZERO,Vector3.UP,124)
	check(_glove_point(model,1).y > rest_glove.y+0.25,"Holding an exit raises the uplink arm")
	state.terminal = "extracted"
	model.presentation(state,false)
	model.pose(Vector3.ZERO,Vector3.UP,124)
	check(_glove_point(model,1).y > _hood_point(model).y,"Extraction lifts the uplink arm overhead")
	state.terminal = "death"
	model.presentation(state,false)
	model.pose(Vector3.ZERO,Vector3.UP,124)
	check(_hood_point(model).y < rest_hood.y-0.15,"Death slumps the Courier")
	model.free()

# Character budget: 2,500 triangles for the Courier, excluding its ground ring and tabs.
func budget():
	var triangles := 0
	for part: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if part.mesh is TorusMesh or part.get_parent() == actor:
			continue
		triangles += part.mesh.get_faces().size()/3
	check(triangles > 1200 and triangles <= 2500,"Courier stays inside its 2,500 triangle budget: "+str(triangles))
	print("Courier budget | triangles ",triangles)

# A run broken by a dodge and then a death: legs stay closed and above the street every tick, soles stay
# planted outside the dodge slide, and the dead figure holds still.
func interrupted_run():
	var model := Courier.new()
	root.add_child(model)
	var at := Vector3.ZERO
	var state := {"tick":0,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0}}
	var last := {}
	var slip := 0.0
	var sink := 0.0
	var gap := 0.0
	var still := 0.0
	var dead_pose := []
	for tick in 90:
		var dodge := 0
		var speed := Courier.FULL_SPEED
		if tick >= 24 and tick < 42:
			dodge = 42-tick
			speed = 0.16
		if tick >= 64:
			state.terminal = "death"
			speed = 0.0
		at += Vector3.FORWARD*speed
		state.tick = tick
		state.player.dodgeTicks = dodge
		model.presentation(state,false)
		model.pose(at,Vector3.UP,tick)
		for sole: MeshInstance3D in _soles(model):
			var bottom := sole.global_transform*(Vector3.DOWN*0.5)
			sink = minf(sink,_lowest_corner(sole))
			if dodge == 0 and model._brace <= 0.0 and absf(bottom.y) < 0.002 and last.has(sole) and absf(last[sole].y) < 0.002:
				slip = maxf(slip,Vector2(bottom.x-last[sole].x,bottom.z-last[sole].z).length())
			last[sole] = bottom
		for i in 2:
			var shin_end: Vector3 = model._knees[i].global_transform*(Vector3.DOWN*Courier.BONE)
			var ankle: Vector3 = model._heading.global_transform*(model._boots[i].position+Vector3.UP*Courier.ANKLE)
			gap = maxf(gap,shin_end.distance_to(ankle))
		if tick >= 80:
			var pose := []
			for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
				pose.append(part.global_transform.origin)
			if not dead_pose.is_empty():
				for k in pose.size():
					still = maxf(still,pose[k].distance_to(dead_pose[k]))
			dead_pose = pose
	check(gap <= 0.01,"Legs close through a mid-run dodge and death: "+str(gap))
	check(sink >= -0.006,"Soles stay above the street through a dodge and death: "+str(sink))
	check(slip <= 0.02,"Soles stay planted outside the dodge slide: "+str(slip))
	check(still < 0.001,"The fallen Courier holds still: "+str(still))
	print("Courier interrupted run | slip ",snappedf(slip,0.0001)," m | sink ",snappedf(sink,0.0001)," m | leg gap ",snappedf(gap,0.0001)," m")
	model.free()


# ---- Combat presentation (lane courier-combat). Kernel events and snapshot fields only. ----
const PLAYER := "124"

func _const(name: String, fallback: Variant) -> Variant:
	var script: Script = Courier
	return script.get_script_constant_map().get(name, fallback)

func _socket(model: Node3D) -> Node3D:
	return model.find_child("HandSocket", true, false) as Node3D

func _glow(model: Node3D) -> float:
	var lens := model.find_child("EmitterLens", true, false) as MeshInstance3D
	if lens == null:
		return 0.0
	var paint := lens.get_active_material(0) as StandardMaterial3D
	return paint.emission_energy_multiplier if paint else 0.0

# Upper-body twist, read from the shoulder line so it does not depend on the rig's internal joints.
# Positive is a turn to the left, as the Courier's yaw is.
func _shoulder_yaw(model: Node3D) -> float:
	var line: Vector3 = model._arms[1].global_position - model._arms[0].global_position
	return atan2(-line.z, line.x)

func _twist(model: Node3D, ref: Node3D) -> float:
	return wrapf(_shoulder_yaw(model) - _shoulder_yaw(ref), -PI, PI)

func _lift(model: Node3D, still: Node3D) -> float:
	var a := _socket(model)
	var b := _socket(still)
	if a == null or b == null:
		return 0.0
	return a.global_position.y - b.global_position.y

# Heading -Z. Positive degrees turn left (counterclockwise from above), as the Courier's yaw does.
func _aim(degrees: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees))

# A kernel launch event (game/pulse.gd _launch): the payload is the shot, its velocity in Q8 per second.
func _launch(tick: int, aim: Vector3, source := PLAYER) -> Dictionary:
	var v := aim.normalized()*9216.0
	return {"tick":tick,"phase":4,"ordinal":0,"insertionSeq":0,"eventType":"launch","primaryId":source,"secondaryId":"130",
		"payload":{"id":"200","targetId":"130","sync":false,"x":0,"z":0,"y":256,"vx":roundi(v.x),"vz":roundi(v.z),
			"carryX":0,"carryZ":0,"launched":tick}}

# A kernel damage event against the Courier (game/pulse.gd _resolve_disks).
func _damage(tick: int, source: String) -> Dictionary:
	return {"tick":tick,"phase":5,"ordinal":0,"insertionSeq":0,"eventType":"damage","primaryId":source,"secondaryId":PLAYER,
		"payload":{"sourceId":source,"tick":tick,"amount":7,"kind":"victorianVendor","attempted":7,"id":"300"}}

func _pose_of(model: Node3D) -> Array:
	var pose := []
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		pose.append(part.global_transform)
	return pose

func _difference(a: Array, b: Array) -> float:
	if a.size() != b.size():
		return INF
	var worst := 0.0
	for k in a.size():
		var x: Transform3D = a[k]
		var y: Transform3D = b[k]
		worst = maxf(worst, x.origin.distance_to(y.origin))
		for c in 3:
			worst = maxf(worst, (x.basis[c]-y.basis[c]).length())
	return worst

# The cast lands on the exact tick of each kernel launch, blends over locomotion, and never writes the snapshot.
func cast_on_launch():
	var model := Courier.new()
	var still := Courier.new()
	root.add_child(model)
	root.add_child(still)
	check(_socket(model) != null and model.find_child("EmitterLens",true,false) != null,"The Courier carries a wrist emitter on a hand socket")
	var launches := {200:_aim(-40.0), 224:_aim(-40.0), 242:_aim(25.0)}
	var state := {"tick":0,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0},
		"pulse":{"enemies":[{"id":"130","kind":"victorianVendor","x":1280,"y":0,"z":-1536,"hp":40}],"projectiles":[]}}
	var lift := {}
	var glow := {}
	var pure := true
	var twist_hold := 0.0
	var pointing := INF
	var full_204 := []
	for t in range(190, 272):
		var events := []
		if launches.has(t):
			events.append(_launch(t, launches[t]))
		if t == 195:
			# Another actor's launch never moves the Courier.
			events.append(_launch(t, _aim(0.0), "130"))
		state.tick = t
		var before := var_to_bytes([state, events])
		model.consume(events)
		model.presentation(state, false)
		model.pose(Vector3.ZERO, Vector3.UP, t)
		still.presentation(state, false)
		still.pose(Vector3.ZERO, Vector3.UP, t)
		pure = pure and before == var_to_bytes([state, events])
		lift[t] = _lift(model, still)
		glow[t] = _glow(model)
		if t == 204 and _socket(model):
			twist_hold = _twist(model, still)
			var axis: Vector3 = -_socket(model).global_basis.y
			axis.y = 0.0
			pointing = axis.normalized().angle_to(_aim(-40.0)) if axis.length() > 0.01 else INF
			full_204 = _pose_of(model)
			# Reduced motion: a small arm raise and a steady glow, no twist.
			model.presentation(state, true)
			model.pose(Vector3.ZERO, Vector3.UP, t)
			var calm := Courier.new()
			root.add_child(calm)
			calm.presentation(state, true)
			calm.pose(Vector3.ZERO, Vector3.UP, t)
			var calm_lift := _lift(model, calm)
			check(calm_lift > 0.01 and calm_lift < 0.5*lift[t], "Reduced motion keeps a small cast raise: "+str(calm_lift)+" of "+str(lift[t]))
			check(absf(_twist(model, calm)) < 0.0001, "Reduced motion does not twist the torso")
			check(_glow(model) < glow[t] and _glow(model) > glow[190], "Reduced motion keeps a dimmer, steady emitter glow")
			calm.free()
			model.presentation(state, false)
			model.pose(Vector3.ZERO, Vector3.UP, t)
			check(_difference(_pose_of(model), full_204) < 0.00001, "Returning to full motion restores the same cast pose")
	check(pure, "Casting never changes the snapshot or the event journal")
	for t: int in launches:
		check(lift[t] > 0.25, "The cast pose is up on the launch tick "+str(t)+": "+str(lift[t]))
		check(glow[t] > glow[t-1] + 0.8, "The emitter flashes on the launch tick "+str(t)+": "+str(glow[t-1])+" -> "+str(glow[t]))
	check(absf(lift[199]) < 0.001 and absf(lift[195]) < 0.001 and absf(glow[199]-glow[190]) < 0.0001, "No cast before the first launch, and another actor's launch is ignored")
	check(absf(lift[264]) < 0.001 and absf(glow[264]-glow[190]) < 0.0001, "The cast expires on its release tick: "+str(lift[264])+", glow "+str(glow[264]))
	# Extraction releases the cast and its flash together, even one tick after a launch.
	var exiting := Courier.new()
	root.add_child(exiting)
	exiting.consume([_launch(242, _aim(25.0))])
	var done := state.duplicate(true)
	done.terminal = "extracted"
	done.tick = 243
	exiting.presentation(done, false)
	exiting.pose(Vector3.ZERO, Vector3.UP, 243)
	var lens_scale: Vector3 = (exiting.find_child("EmitterLens",true,false) as Node3D).scale
	var rest_scale: Vector3 = (still.find_child("EmitterLens",true,false) as Node3D).scale
	check(absf(_glow(exiting)-glow[190]) < 0.0001 and lens_scale.is_equal_approx(rest_scale), "Extraction leaves the lens steady: glow "+str(_glow(exiting))+", scale "+str(lens_scale))
	exiting.free()
	check(twist_hold < -0.3 and twist_hold >= -float(_const("TWIST_LIMIT",0.9))-0.0001, "The torso twists toward an aim on the right: "+str(twist_hold))
	check(pointing < 0.26, "The emitter points along the shot: "+str(pointing)+" rad")
	print("Courier combat | cast lift ",snappedf(lift[200],0.001)," m | twist ",snappedf(twist_hold,0.001)," rad | emitter aim error ",snappedf(pointing,0.001)," rad")
	model.free()
	still.free()

# Aim all around the Courier: the twist is clamped, follows the aim side, and never flips across the back.
func twist_limits():
	var model := Courier.new()
	root.add_child(model)
	var state := {"tick":0,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0}}
	var limit := float(_const("TWIST_LIMIT",0.9))
	var twists := []
	var clear := INF
	var tick := 1000
	for k in 36:
		var degrees := -170.0 + 10.0*k
		tick += 40
		model.consume([_launch(tick, _aim(degrees))])
		state.tick = tick+4
		model.presentation(state,false)
		model.pose(Vector3.ZERO,Vector3.UP,tick+4)
		var ref := Courier.new()
		root.add_child(ref)
		ref.presentation(state,false)
		ref.pose(Vector3.ZERO,Vector3.UP,tick+4)
		var twist := _twist(model, ref)
		ref.free()
		twists.append(twist)
		check(absf(twist) <= limit+0.0001,"Torso twist is clamped at "+str(degrees)+" degrees: "+str(twist))
		if absf(degrees) >= 10.0 and absf(degrees) <= 110.0:
			check(signf(twist) == signf(degrees),"The torso twists toward the aim side at "+str(degrees)+" degrees")
		# Shooting back while running away: rear aims turn the torso toward the emitter (right) shoulder.
		var rear := degrees <= -120.0 or degrees >= 175.0
		if rear:
			check(twist < -0.5,"A rear aim turns the torso toward the emitter shoulder at "+str(degrees)+" degrees: "+str(twist))
		var socket := _socket(model)
		if socket == null:
			continue
		if absf(degrees) <= 60.0 or rear:
			var axis: Vector3 = -socket.global_basis.y
			axis.y = 0.0
			check(axis.length() > 0.01 and axis.normalized().angle_to(_aim(degrees)) < 0.26,"The emitter points along the shot at "+str(degrees)+" degrees")
		var chest: Vector3 = model._coat.global_position
		clear = minf(clear, Vector2(socket.global_position.x-chest.x, socket.global_position.z-chest.z).length())
	var jump := 0.0
	for k in twists.size():
		jump = maxf(jump, absf(wrapf(twists[(k+1)%twists.size()]-twists[k],-PI,PI)))
	check(jump <= 0.35,"The twist changes smoothly with the aim, including directly behind: "+str(jump))
	check(clear > 0.3,"The casting hand stays clear of the torso: "+str(clear))
	print("Courier combat | twist limit ",limit," rad | largest 10-degree step ",snappedf(jump,0.001)," rad | hand clearance ",snappedf(clear,0.001)," m")
	model.free()

func _flinch_series(hits: Array, reduced := false) -> Dictionary:
	var model := Courier.new()
	var still := Courier.new()
	root.add_child(model)
	root.add_child(still)
	var state := {"tick":0,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0},
		"pulse":{"enemies":[{"id":"9","kind":"autonomousInformant","x":512,"y":0,"z":0,"hp":30}]}}
	var d := {}
	var pure := true
	for t in range(96, 141):
		var events := []
		if t in hits:
			events.append(_damage(t,"9"))
			state.pulse.lastDamage = {"sourceId":"9","tick":t,"amount":7,"kind":"victorianVendor","attempted":7,"id":"300"}
		state.tick = t
		var before := var_to_bytes([state,events])
		model.consume(events)
		model.presentation(state,reduced)
		model.pose(Vector3.ZERO,Vector3.UP,t)
		still.presentation({"tick":t,"player":{"facingX":0,"facingZ":-127,"dodgeTicks":0}},reduced)
		still.pose(Vector3.ZERO,Vector3.UP,t)
		pure = pure and before == var_to_bytes([state,events])
		# The source stands at +X, so the flinch moves the hood toward -X.
		d[t] = (_hood_point(model)-_hood_point(still)).dot(Vector3.LEFT)
	model.free()
	still.free()
	return {"d":d,"pure":pure}

# Two hits 8 ticks apart: the second blends into the first instead of restarting it.
func flinch_blend():
	var one: Dictionary = _flinch_series([101])
	var two: Dictionary = _flinch_series([101,109])
	var calm: Dictionary = _flinch_series([101,109],true)
	var step_one := 0.0
	var step_two := 0.0
	var peak_one := 0.0
	var peak_two := 0.0
	var quiet := 0.0
	for t in range(96,140):
		step_one = maxf(step_one,absf(one.d[t+1]-one.d[t]))
		step_two = maxf(step_two,absf(two.d[t+1]-two.d[t]))
		peak_one = maxf(peak_one,one.d[t])
		peak_two = maxf(peak_two,two.d[t])
		quiet = maxf(quiet,absf(calm.d[t]))
	var held := true
	for t in range(102,124):
		held = held and two.d[t] > 0.01
	var settled := true
	for t in range(127,141):
		settled = settled and absf(two.d[t]) < 0.002
	check(one.pure and two.pure,"Flinch poses are read-only")
	check(two.d[109] >= two.d[108]-0.001,"A second hit blends instead of restarting the flinch: "+str(two.d[108])+" -> "+str(two.d[109]))
	check(step_two <= step_one+0.003,"Consecutive hits move the hood no faster than one hit: "+str(step_two)+" vs "+str(step_one))
	check(held,"The Courier stays flinched between the two hits")
	check(peak_two > peak_one*1.04,"The second hit registers on top of the first: "+str(peak_two)+" vs "+str(peak_one))
	check(settled,"The blended flinch recovers 18 ticks after the last hit")
	check(quiet < 0.002,"Reduced motion shows no flinch for consecutive hits: "+str(quiet))
	print("Courier combat | double hit at 101 and 109 | hood ",snappedf(two.d[108],0.001)," -> ",snappedf(two.d[109],0.001)," m | largest step ",snappedf(step_two,0.001)," m (one hit ",snappedf(step_one,0.001),")")

# A standing Courier breathes and shifts its weight from the accepted tick alone, with its soles planted.
func idle_cycle():
	var model := Courier.new()
	root.add_child(model)
	var state := {"tick":0,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0}}
	var rest := Vector3.ZERO
	var spread := 0.0
	var slip := 0.0
	var start := {}
	for t in range(0,301):
		state.tick = t
		model.presentation(state,false)
		model.pose(Vector3.ZERO,Vector3.UP,t)
		if t == 0:
			rest = _hood_point(model)
		spread = maxf(spread,_hood_point(model).distance_to(rest))
		for sole: MeshInstance3D in _soles(model):
			var bottom := sole.global_transform*(Vector3.DOWN*0.5)
			if not start.has(sole):
				start[sole] = bottom
			slip = maxf(slip,bottom.distance_to(start[sole]))
	check(spread > 0.004 and spread < 0.03,"A standing Courier breathes and shifts weight subtly: "+str(spread))
	check(slip < 0.0005,"Idle keeps both soles planted: "+str(slip))
	model.presentation(state,true)
	model.pose(Vector3.ZERO,Vector3.UP,300)
	check(_hood_point(model).distance_to(rest) < 0.0005,"Reduced motion holds the standing pose")
	print("Courier combat | idle hood travel ",snappedf(spread,0.0001)," m | idle sole slip ",snappedf(slip,0.0001)," m")
	model.free()

func _seek_events(t: int) -> Array:
	var events := []
	if t in [100, 262, 286]:
		events.append(_launch(t, _aim(70.0 if t == 286 else -30.0)))
	if t in [110, 290]:
		events.append(_damage(t, "9"))
	return events

func _seek_state(t: int) -> Dictionary:
	var state := {"tick":t,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0},
		"pulse":{"enemies":[{"id":"9","kind":"autonomousInformant","x":512,"y":0,"z":-256,"hp":30}]}}
	if t >= 110:
		var last := 290 if t >= 290 else 110
		state.pulse.lastDamage = {"sourceId":"9","tick":last,"amount":7,"kind":"victorianVendor","attempted":7,"id":"300"}
	return state

func _view(model: Node3D, t: int):
	model.presentation(_seek_state(t),false)
	model.pose(Vector3.ZERO,Vector3.UP,t)

# A journal event that is neither the Courier's launch nor a hit on it.
func _note(t: int) -> Dictionary:
	return {"tick":t,"phase":3,"ordinal":0,"insertionSeq":0,"eventType":"spawn","primaryId":"9","secondaryId":"","payload":{}}

# Feed one journal from tick 0 to last, viewing every tick or only the last. hurt is the run's lastDamage tick, or -1.
func _play(model: Node3D, journal: Dictionary, hurt: int, last: int, each := true):
	for t in range(0, last+1):
		model.consume(journal.get(t, []))
		if each or t == last:
			var state := _seek_state(t)
			state.pulse.erase("lastDamage")
			if hurt >= 0 and t >= hurt:
				state.pulse.lastDamage = {"sourceId":"9","tick":hurt,"amount":7,"kind":"victorianVendor","attempted":7,"id":"300"}
			model.presentation(state,false)
			model.pose(Vector3.ZERO,Vector3.UP,t)

# Poses depend on the accepted tick and the consumed journal, never on which frames were viewed before.
func seekable():
	var every := Courier.new()
	var sparse := Courier.new()
	var back := Courier.new()
	for model in [every, sparse, back]:
		root.add_child(model)
	var at_120 := []
	for t in range(0,301):
		every.consume(_seek_events(t))
		_view(every,t)
		if t == 120:
			at_120 = _pose_of(every)
		sparse.consume(_seek_events(t))
		if t in [0,137,300]:
			_view(sparse,t)
		if t <= 250:
			back.consume(_seek_events(t))
	_view(back,250)
	# A replay seek re-simulates from the start, so the journal arrives again in order.
	for t in range(0,121):
		back.consume(_seek_events(t))
	_view(back,120)
	var back_120 := _pose_of(back)
	for t in range(121,301):
		back.consume(_seek_events(t))
	_view(back,300)
	var every_300 := _pose_of(every)
	var sparse_gap := _difference(_pose_of(sparse),every_300)
	var back_gap := _difference(_pose_of(back),every_300)
	var seek_gap := _difference(back_120,at_120)
	check(sparse_gap < 0.00001,"Skipping frames gives the same pose: "+str(sparse_gap))
	check(back_gap < 0.00001 and seek_gap < 0.00001,"Seeking back and forth gives the same poses: "+str(back_gap)+", "+str(seek_gap))
	for model in [every, sparse, back]:
		model.free()
	# The same Courier reused for a rewind or a retry: records from the abandoned journal never play in the new one.
	var first := {100:[_launch(100,_aim(-30.0))], 110:[_damage(110,"9")]}
	var quiet := {3:[_note(3)]}
	var phantom := 0.0
	for at in [104, 112]:
		for each in [true, false]:
			# Viewed every tick, the rewound pose drops the records; viewed only at the end, the earlier journal event does.
			var reused := Courier.new()
			var fresh := Courier.new()
			root.add_child(reused)
			root.add_child(fresh)
			_play(reused, first, 110, 130)
			_play(reused, quiet, -1, at, each)
			_play(fresh, quiet, -1, at, each)
			phantom = maxf(phantom, _difference(_pose_of(reused), _pose_of(fresh)))
			reused.free()
			fresh.free()
	check(phantom < 0.00001,"Rewinding to before the first launch or hit leaves no phantom cast or flinch: "+str(phantom))
	var retry := Courier.new()
	var again := Courier.new()
	root.add_child(retry)
	root.add_child(again)
	_play(retry, {100:[_launch(100,_aim(-30.0))]}, -1, 130)
	_play(retry, {100:[_launch(100,_aim(70.0))]}, -1, 104)
	_play(again, {100:[_launch(100,_aim(70.0))]}, -1, 104)
	var diverged := _difference(_pose_of(retry), _pose_of(again))
	check(diverged < 0.00001,"A retry with a different launch on the same tick plays the new aim: "+str(diverged))
	retry.free()
	again.free()
	print("Courier combat | seek differences ",snappedf(maxf(maxf(sparse_gap,maxf(back_gap,seek_gap)),maxf(phantom,diverged)),0.000001)," m")

# The emitter rides the right hand through a casting run, a pivot, a dodge and a death; the feet stay planted.
func emitter_socket():
	var model := Courier.new()
	root.add_child(model)
	var socket := _socket(model)
	check(socket != null and socket.get_parent() == model._elbows[1],"The emitter hangs on the right hand socket")
	if socket == null:
		model.free()
		return
	var hand: Vector3 = _const("HAND_SOCKET",Vector3(0,-0.4,0))
	var offsets := {}
	for part: MeshInstance3D in socket.find_children("*","MeshInstance3D",true,false):
		offsets[part] = socket.global_transform.affine_inverse()*part.global_position
	check(offsets.size() >= 2,"The emitter has a collar and a lens")
	var at := Vector3.ZERO
	var state := {"tick":0,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0},"pulse":{"enemies":[]}}
	var error := 0.0
	var drift := 0.0
	var last := {}
	var slip := 0.0
	var sink := 0.0
	var gap := 0.0
	var casts := 0
	for tick in 140:
		var dir := Vector3.ZERO
		var speed := Courier.FULL_SPEED
		var dodge := 0
		if tick < 40:
			dir = Vector3.FORWARD
		elif tick < 80:
			dir = Vector3.BACK
		elif tick < 98:
			dir = Vector3.RIGHT
			dodge = 98-tick
			speed = 0.16
		elif tick < 110:
			dir = Vector3.RIGHT
		if tick >= 116:
			state.terminal = "death"
		at += dir*speed
		if dir != Vector3.ZERO:
			state.player.facingX = roundi(dir.x*127)
			state.player.facingZ = roundi(dir.z*127)
		state.tick = tick
		state.player.dodgeTicks = dodge
		var events := []
		if tick % 20 == 3 and tick < 116:
			events.append(_launch(tick,_aim(-60.0+7.0*tick)))
			casts += 1
		model.consume(events)
		model.presentation(state,false)
		model.pose(at,Vector3.UP,tick)
		var expected: Vector3 = model._elbows[1].global_transform*hand
		error = maxf(error,socket.global_position.distance_to(expected))
		for part: MeshInstance3D in offsets:
			drift = maxf(drift,(socket.global_transform*offsets[part]).distance_to(part.global_position))
		for sole: MeshInstance3D in _soles(model):
			var bottom := sole.global_transform*(Vector3.DOWN*0.5)
			sink = minf(sink,_lowest_corner(sole))
			if dodge == 0 and model._brace <= 0.0 and absf(bottom.y) < 0.002 and last.has(sole) and absf(last[sole].y) < 0.002:
				slip = maxf(slip,Vector2(bottom.x-last[sole].x,bottom.z-last[sole].z).length())
			last[sole] = bottom
		for i in 2:
			var shin_end: Vector3 = model._knees[i].global_transform*(Vector3.DOWN*Courier.BONE)
			var ankle: Vector3 = model._heading.global_transform*(model._boots[i].position+Vector3.UP*Courier.ANKLE)
			gap = maxf(gap,shin_end.distance_to(ankle))
	check(error <= 0.001,"Emitter socket error through run, pivot, dodge and death: "+str(error))
	check(drift <= 0.001,"Emitter parts stay on their socket: "+str(drift))
	check(slip <= 0.02 and sink >= -0.006 and gap <= 0.01,"Casting keeps planted feet and closed legs: slip "+str(slip)+" sink "+str(sink)+" gap "+str(gap))
	print("Courier combat | ",casts," casts through run, pivot, dodge and death | socket error ",snappedf(error,0.0001)," m | slip ",snappedf(slip,0.0001)," m | sink ",snappedf(sink,0.0001)," m | leg gap ",snappedf(gap,0.0001)," m")
	model.free()
