extends SceneTree
## R4-Cast · A02 A05 A06 A08 A09 A14. Inspect the game factories, not a mock.
var failures := 0

func expect(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", reason)

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	check_courier()
	check_street()
	await check_correlator()
	check_bench()
	if not failures:
		print("PASS R4 actor profiles")
	quit(int(failures > 0))

func check_courier() -> void:
	var model := preload("res://courier.gd").new()
	root.add_child(model)
	var state := {"tick":0,"terminal":"","player":{"x":0,"y":0,"z":0,"facingX":0,"facingZ":-127,"dodgeTicks":0}}
	model.presentation(state,false)
	model.pose(Vector3.ZERO,Vector3.UP,0)
	var shoulder := 0.0
	var faces := 0
	for m: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if m.get_parent() == model:
			continue
		var points := m.mesh.get_faces()
		faces += points.size()/3
		for v in points:
			var p := m.global_transform * v
			if p.y > 1.29 and p.y < 1.52 and absf(p.z)<0.23:
				shoulder = maxf(shoulder,absf(p.x))
	var hand := model.find_child("HandSocket",true,false) as Node3D
	expect(shoulder >= 0.49 and shoulder < 0.57,"Break the shoulder outline without widening the stance ring")
	expect(faces <= 2500,"Stay within the suit budget")
	var launch := {"eventType":"launch","primaryId":"124","tick":1,"payload":{"vx":0,"vz":-9216}}
	var nearest := INF
	for reduced in [false,true]:
		model.consume([launch])
		for tick in range(1,10):
			state.tick = tick
			var before := state.duplicate(true)
			model.presentation(state,reduced)
			model.pose(Vector3.ZERO,Vector3.UP,tick)
			nearest = minf(nearest,hand.global_position.x)
			expect(before==state,"The arm reads the accepted frame")
	expect(nearest > 0.39,"Wrist reads beyond the torso during a forward release")
	print("Courier half shoulder, minimum hand offset, triangles ",[shoulder,nearest,faces])
	model.free()

func check_street() -> void:
	var vat := preload("res://vat.gd").new()
	for tier in 3:
		var guard := vat.tier_mesh(vat.ARCH_WARDEN,tier).get_aabb()
		expect(guard.end.x>0.80 and guard.end.z>0.65,"Warden extends shield forward and clear of the shoulder")
		var witch := vat.tier_mesh(vat.ARCH_WITCH,tier).get_aabb()
		expect(witch.size.x>1.39 and witch.end.x>0.82,"Witch dish separates from her casting shoulder")
		var scout := vat.tier_mesh(vat.ARCH_DRONE,tier).get_aabb()
		expect(scout.position.y>1.57 and scout.size.z>0.92,"Drone has a long eye and a raised tail clear of the street")
		var fog := vat.tier_mesh(vat.ARCH_CLOUD,tier)
		var surface := fog.surface_get_arrays(0)
		var eye := 0.0
		var crest := 0.0
		for i in surface[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = surface[Mesh.ARRAY_VERTEX][i]
			if surface[Mesh.ARRAY_TEX_UV2][i].y>0.5 and surface[Mesh.ARRAY_COLOR][i].g>0.2:
				eye=maxf(eye,p.y)
			if surface[Mesh.ARRAY_CUSTOM0][3*i+2]>0.5:
				crest=maxf(crest,p.y)
		expect(eye>crest,"Fog eye peeks over the highest bank at rest")
		for role in vat.ARCH_COUNT:
			var mesh := vat.tier_mesh(role,tier)
			expect(mesh.get_surface_count()==1,"One surface per role")
			var arrays := mesh.surface_get_arrays(0)
			var finish = arrays[Mesh.ARRAY_TEX_UV]
			if finish == null:
				expect(false,"Each actor needs its own roughness range")
				break
			var lo := 1.0
			var hi := 0.0
			for point in finish:
				lo=minf(lo,point.x)
				hi=maxf(hi,point.x)
			expect(lo>=0.25 and hi<=1.0 and hi-lo>0.28,"Distinct finishes throughout LOD")
	print("Six-role bake ",vat.vat_digest()," ",vat.vat_summary().lod_triangles)

func check_correlator() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var car: Node3D = game._actor("cableCarCorrelator")
	var glow := AABB()
	var fresh := true
	var total := 0
	for part: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		total += part.mesh.get_faces().size()/3
		var finish := part.get_active_material(0) as StandardMaterial3D
		if finish == null or finish.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		for v in part.mesh.get_faces():
			var p := part.global_transform*v
			glow = AABB(p,Vector3.ZERO) if fresh else glow.expand(p)
			fresh = false
	print("Cable car lamp and triangle count ",glow," ",total)
	expect(glow.size.x>0.28 and glow.size.z>0.09 and glow.position.z>0.77,"Correlator beam projects forward and reads from above")
	expect(total<=1800,"Correlator stays within the 1,800 triangle budget")
	await game.silence()

# Vertical screen separation in metres at the current street camera.
# Measure actual visible geometry including the reduced-motion pose.
func high_low(parent: Node3D, paint: Material, up: Vector3) -> Vector2:
	var y := Vector2(-INF,INF)
	for mesh in parent.get_children():
		if not mesh is MeshInstance3D or not mesh.is_visible_in_tree():
			continue
		if mesh.get_active_material(0) != paint:
			continue
		for point in mesh.mesh.get_faces():
			var height := up.dot(mesh.global_transform*point)
			y = Vector2(maxf(y.x,height),minf(y.y,height))
	return y

func check_bench() -> void:
	var court := preload("res://moderate_view.gd").new()
	var bell := preload("res://daemon_view.gd").new()
	root.add_child(court)
	root.add_child(bell)
	var frame := {"tick":100,"moderate":{"phase":2,"policy":"","transitionUntil":0,"vulnerableFrom":0,
			"vulnerableUntil":0,"forecast":{},"nextPolicy":"safety","changeTick":160},
			"daemon":{"phase":2,"forecast":{},"transitionUntil":0,"vulnerableUntil":0,"hold":0,"relayOpen":true}}
	var gap := Vector2(INF,INF)
	var page_height := INF
	var lens_height := INF
	var hook_margin := INF
	for reduced in [false,true]:
		for heading in [-1.1,2.0]:
			court.rotation.y = heading
			bell.rotation.y = heading
			for elevation in [40.0,45.0]:
				var up := Vector3(-1,sqrt(5.0)/tan(deg_to_rad(elevation)),-2).normalized()
				for tick in [100,125,158]:
					frame.tick = tick
					court.present(frame,reduced)
					bell.present(frame,reduced)
					var page := high_low(court.pans[0],court.ivory,up)
					var optics := high_low(court.pans[1],court.signal_light,up)
					var bowl := high_low(court.pans[1],court.gold,up)
					hook_margin = minf(hook_margin,bowl.y)
					page_height = minf(page_height,page.x-page.y)
					lens_height = minf(lens_height,optics.x-optics.y)
					var cap := high_low(court.court,court.plum,up)
					var seal := high_low(court.court,court.signal_light,up)
					gap.x = minf(gap.x,seal.y-cap.x)
					var clapper := high_low(bell._clapper,bell.light,up)
					var rim := INF
					for mesh in bell._shell.get_children():
						if mesh is MeshInstance3D:
							rim = minf(rim,high_low(bell._shell,mesh.get_active_material(0),up).y)
					gap.y = minf(gap.y,rim-clapper.y)
	print("Court cap to emitter, exposed striker, paper and three-lens span ",[gap.x,gap.y,page_height,lens_height])
	expect(hook_margin>1.46 and is_finite(hook_margin),"Lift the loaded Safety bowl above the projected standing body")
	expect(gap.is_finite() and gap.x>0.17,"Court diamond clears cap and visor")
	expect(gap.y>0.31,"Bell striker shows fully beneath the skirt at 45 degrees")
	expect(page_height>0.84 and lens_height>0.72,"Folded petition and grouped lenses read from both camera heights")
	court.free()
	bell.free()
