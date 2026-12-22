extends "priority_view.gd"
## R3-Cast A02/A05/A08/A14. Observe the posed meshes on the same accepted charge as crossing.gd.
func _run():
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.shooting = true
	g.operation = "standard"
	g.network = true
	g.patrol = true
	g.contracts = true
	g.captions = true
	if not g.civic_rules or not g.reset():
		quit(2)
		return
	var r = g.course
	var courier := preload("res://courier.gd").new()
	root.add_child(courier)
	courier.pose(Vector3.ZERO,Vector3.UP,0)
	# Read physical extents rather than assuming one primitive per garment.
	var peak := -INF
	var chin := -INF
	var hem := 0.0
	var pack := 0.0
	for m: MeshInstance3D in courier.find_children("*","MeshInstance3D",true,false):
		if m.mesh is TorusMesh or m.get_parent() == courier:
			continue
		for v in m.mesh.get_faces():
			var p: Vector3 = m.global_transform * v
			if p.y > 1.82:
				peak = maxf(peak,-p.z)
			if p.y > 1.58 and p.y < 1.65:
				chin = maxf(chin,-p.z)
			if p.y < 0.57 and p.y > 0.405:
				hem = maxf(hem,absf(p.x))
			if p.y > 1.0 and p.y < 1.55:
				pack = maxf(pack,p.z)
	check(peak > chin+0.05 and peak >= 0.37,"An overhanging brow shades the hood opening")
	check(hem > 0.385 and pack > 0.365,"The raincoat flares clear of the boots and the roll breaks up the old pack")
	print("Courier peak / chin / hem / parcel ",[peak,chin,hem,pack])
	courier.free()
	# Mass actors must keep their landmarks when density selects a cheaper level.
	var vat = g.horde.vat
	for tier in 3:
		var clerk: AABB = vat.tier_mesh(0,tier).get_aabb()
		check(clerk.end.y > 1.80 and clerk.position.z < -0.445,"Vendor carries a tall receipt reel behind the bowler")
		var aircraft: AABB = vat.tier_mesh(1,tier).get_aabb()
		check(aircraft.position.y >= 1.57,"Drone hangs above the Warden's arms")
		var fog: AABB = vat.tier_mesh(2,tier).get_aabb()
		check(fog.size.x > 1.2 and fog.position.y < 0.54,"Fog orbit and hanging counterweight")
		var guard: ArrayMesh = vat.tier_mesh(3,tier)
		var shield := 0
		for v in guard.get_faces():
			if v.z > 0.36 and v.y > 0.3 and v.x > 0.05:
				shield += 1
		check(shield >= 6,"Warden presents a broad forward shield")
		var informer: AABB = vat.tier_mesh(4,tier).get_aabb()
		check(informer.size.x >= 0.57,"Informant has a broad reading head")
		var witch: AABB = vat.tier_mesh(5,tier).get_aabb()
		check(witch.end.x > 0.58,"Witch dish is separate from her mantle")
	var start_height := 0.0
	var stride := 0.0
	var locked := 0
	for step in 1030:
		if r.clock() >= 1011:
			break
		g._advance(_bait_cmd(r))
		g.signals.present(r.state,r.events,false,not r.state.build.pending.is_empty())
		for e in r.events:
			if e.eventType == "warning" and e.payload.kind == "cableCarCorrelator" and not _first_warn:
				_first_warn = e.tick
		if r.clock() < 946:
			continue
		var digest: String = r.kernel.digest()
		g._show_state()
		for f in r.state.pulse.forecasts:
			if f.kind != "cableCarCorrelator" or not g.vendors.has(f.sourceId):
				continue
			var car: Node3D = g.vendors[f.sourceId]
			var pose := silhouette(car)
			if r.clock() == 946:
				start_height = pose.y
			if r.clock() == 987:
				check(start_height - pose.y > 0.12,"Cab squats before commitment")
			if r.clock() >= f.hitTick:
				stride = maxf(stride,pose.z)
			var heading := Vector3(f.x-f.originX,0,f.z-f.originZ).normalized()
			check(heading.dot(car.basis.z) > 0.98,"Car faces fixed lane through the sidestep")
			locked += 1
			if r.clock() == 996:
				g.reduced = true
				g._show_state()
				check(silhouette(car).z < 0.01,"Reduced stance keeps both feet down")
				g.reduced = false
				g._show_state()
				check(silhouette(car).is_equal_approx(pose),"Repeated projection restores the exact pose")
		check(digest == r.kernel.digest(),"Rendering cannot change the accepted route")
	check(_first_warn == 946 and locked >= 60 and stride > 0.08,"A walking charge has clearance and lands on the existing T1 tape")
	await g.silence()
	if not failed:
		print("PASS R3 cast ",locked," ticks of committed heading, maximum step ",stride)
	quit(int(failed))

# Local heights of the whole model and the support points on either side.
func silhouette(car: Node3D) -> Vector3:
	var lo := Vector2(INF,INF)
	var peak := 0.0
	for m: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		var basis_in_car := car.global_transform.affine_inverse() * m.global_transform
		for v in m.mesh.get_faces():
			var p: Vector3 = basis_in_car * v
			peak = maxf(peak,p.y)
			var side := 0 if p.x < 0 else 1
			lo[side] = minf(lo[side],p.y)
	return Vector3(minf(lo.x,lo.y),peak,maxf(lo.x,lo.y))
