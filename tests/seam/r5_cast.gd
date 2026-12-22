extends SceneTree
## R5-Cast • Read the real staged actors at the public presentation seam.
var failures := 0

func expect(ok: bool, description: String):
	if not ok:
		failures += 1
		printerr("FAIL ",description)

func _initialize():
	run.call_deferred()

func run():
	courier()
	cast()
	shadow()
	principals()
	if failures == 0:
		print("PASS R5 cast")
	quit(int(failures>0))

func courier():
	var actor := preload("res://courier.gd").new()
	var ghost := preload("res://ghost.gd").new()
	root.add_child(actor)
	root.add_child(ghost)
	var player := {"x":0,"y":0,"z":0,"surface":"road","dodgeTicks":18,"invulnerableTicks":10}
	var lure := {"x":768,"z":512,"surface":"road","startedTick":100,"expiresTick":160}
	var state := {"tick":100,"player":player,"contact":{"ghost":{"decoy":lure,"concealedUntil":148}}}
	var lens := actor.find_child("EmitterLens",true,false) as MeshInstance3D
	for reduced in [false,true]:
		actor.bind_skin({})
		for tick in [100,110,118,148,159,160,100]:
			state.tick = tick
			player.dodgeTicks = maxi(0,118-tick)
			player.invulnerableTicks = maxi(0,110-tick)
			lure.surface = "bridge" if tick==148 else "road"
			var copy := state.duplicate(true)
			actor.presentation(state,reduced)
			actor.pose(Vector3.ZERO,Vector3.UP,tick)
			var anchored := false
			var tab := 0.0
			for part in actor.get_children():
				if part is MeshInstance3D and part.visible:
					var p: Vector3 = part.global_position
					if Vector2(p.x,p.z).distance_to(Vector2(3,2))<0.01 and p.y<0.08:
						anchored = true
					elif p.z>0.65 and p.z<1.1:
						tab = maxf(tab,part.scale.z)
			expect(state==copy,"Pose never edits a snapshot")
			expect(anchored==(tick<160 and tick!=148),"Lure appears at its real feet on this surface until expiry")
			expect((tab>0.3)==(tick<118),"Long heel tabs last for motion, separately from protection and concealment")
		var launch := {"tick":101,"eventType":"launch","primaryId":"124","payload":{"vx":0,"vz":-9200}}
		actor.consume([launch])
		actor.pose(Vector3.ZERO,Vector3.UP,101)
		expect(lens.scale.x>0.19 and lens.scale.y>0.06,"Accepted shot presents a wide emitter even edge on")
		actor.pose(Vector3.ZERO,Vector3.UP,130)
		expect(lens.scale.x<0.15,"Wrist closes after release")
	# Surface 3D projection follows the physical ramp, including after a seek.
	state.tick = 105
	var normal := Vector3(0,8,-1).normalized()
	actor.presentation(state,false)
	actor.pose(Vector3.ZERO,normal,state.tick)
	var on_ramp := false
	for part in actor.get_children():
		if part is MeshInstance3D and part.visible and part.position.length()>2.0:
			var contact: Vector3 = part.global_position-normal*0.043
			on_ramp = contact.distance_to(Vector3(3,0.25,2))<0.001
	expect(actor.lure_ground().distance_to(Vector3(3,0.25,2))<0.001,"HUD shares the ramp projection")
	expect(on_ramp,"Same-surface lure holds its accepted position on a grade")
	ghost.present(PackedVector3Array([Vector3(4,0,1)]),0,Vector3.ZERO,true)
	var bars := 0
	for part in ghost.get_children():
		if part is MeshInstance3D and part.visible and part.scale.x>0.35 and part.position.y<0.08:
			bars += 1
	expect(bars==2,"Replay uses two horizontal strokes instead of the four player tabs")
	actor.free()
	ghost.free()

# Sample the actual displacement texture used at all three levels.
func cast():
	var vat := preload("res://vat.gd").new()
	for role in vat.ARCH_COUNT:
		var data: Array = vat.meshes[role].surface_get_arrays(0)
		var image := vat.pos_textures[role].get_image()
		var shape := AABB()
		var fresh := true
		var lead := 0.0
		var settled := 0.0
		for i in data[Mesh.ARRAY_VERTEX].size():
			var v: Vector3 = data[Mesh.ARRAY_VERTEX][i]
			var a := image.get_pixel(i,40)
			var b := image.get_pixel(i,44)
			var c := image.get_pixel(i,47)
			var p := v+Vector3(a.r,a.g,a.b)
			shape = AABB(p,Vector3.ZERO) if fresh else shape.expand(p)
			fresh = false
			lead = maxf(lead,p.distance_to(v+Vector3(b.r,b.g,b.b)))
			settled = maxf(settled,Vector3(c.r,c.g,c.b).length())
		print("Street role, anticipation, maximum throw and rest error ",[role,shape,lead,settled])
		expect(settled<0.001 and lead>0.6,"Each action must break its silhouette and return to rest")
		match role:
			vat.ARCH_VENDOR: expect(shape.position.x < -1.10,"Ticket peels wide of the left elbow")
			vat.ARCH_DRONE: expect(shape.end.y>2.76,"Scout folds its long rotors up in a steep V")
			vat.ARCH_CLOUD: expect(shape.end.y>2.20,"Fog core rises above compressed vapour")
			vat.ARCH_WARDEN: expect(shape.end.y>2.26,"Lift the shield above the helmet")
			vat.ARCH_INFORMANT: expect(shape.position.z< -0.86,"Bend the antenna into a long backswing")
			vat.ARCH_WITCH: expect(shape.end.x>0.98,"Witch fans the dish clear of her shoulder")
	print("Cast bake ",vat.vat_digest()," ",vat.vat_summary().lod_triangles)

func shadow():
	var batch := preload("res://horde_mesh.gd").new()
	root.add_child(batch)
	batch.reset()
	var drone := {"id":"142","kind":"interceptorDrone","x":512,"z":768,"y":256,"hp":30}
	var state := {"identity":{"rulesetVersion":"uss-rules-003"},"tick":11,
		"pulse":{"enemies":[drone]},"player":{"x":0,"z":0}}
	for quality in ["high","performance"]:
		for health in [30,0]:
			drone.hp = health
			batch.present(state,{},true,false,quality)
			var shadow_count := 0
			for node in batch.get_children():
				if node is MeshInstance3D and node.visible and node.position.distance_to(Vector3(2,1,3))<0.05:
					shadow_count += 1
			expect(shadow_count==int(health>0),"Only a live Drone casts a double rotor contact shadow")
	batch.free()


func principals():
	var bell := preload("res://daemon_view.gd").new()
	var court := preload("res://moderate_view.gd").new()
	root.add_child(bell)
	root.add_child(court)
	var state := {"tick":99,"daemon":{"phase":2,"forecast":{"dueTick":100},"transitionUntil":0,"vulnerableUntil":0},
		"moderate":{"phase":2,"forecast":{},"transitionUntil":0,"vulnerableUntil":0,"vulnerableFrom":0,
		"policy":"","nextPolicy":"safety","changeTick":100}}
	for reduced in [true,false]:
		var before := state.duplicate(true)
		bell.present(state,reduced)
		court.present(state,reduced)
		expect(state==before,"No policy, timing or event edits")
		var shift := 0.0
		for mesh in bell.find_children("*","MeshInstance3D",true,false):
			if mesh.get_active_material(0)==bell.light:
				for v in mesh.mesh.get_faces():
					var p: Vector3 = bell.bell.to_local(mesh.global_transform*v)
					if p.y<0.51:
						shift=maxf(shift,absf(p.x))
		expect(shift>0.46,"The striker swings clear of the axle before the due tick")
		var spans := 0
		for mesh in court.pans[1].get_children():
			if mesh is MeshInstance3D and mesh.get_active_material(0)==court.enamel:
				for v in mesh.mesh.get_faces():
					var p: Vector3 = mesh.transform*v
					if p.z>0.53 and p.y> -0.94:
						spans |= 1 if p.x< -0.18 else (2 if p.x>0.18 else 4)
		expect(spans==7,"Three dark apertures project in front of their housings")
		expect(absf(court.beam.rotation.z)>0.275,"Policy tilt survives reduced motion")
	court.free()
	bell.free()
