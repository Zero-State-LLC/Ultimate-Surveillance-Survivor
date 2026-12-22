extends SceneTree
## R6-Cast | Inspect the projected stock actors. No controller, renderer or clock overrides.
var failures := 0

func expect(ok: bool, message: String):
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _initialize():
	run.call_deferred()

func run():
	outline()
	courier()
	street()
	bosses()
	if failures == 0:
		print("PASS R6 cast")
	quit(int(failures>0))

func outline():
	var actor := preload("res://courier.gd").new()
	root.add_child(actor)
	var drone := {"x":512,"y":0,"z":256,"hp":30}
	var state := {"player":{"x":0,"y":0,"z":0},"pulse":{"enemies":[drone]}}
	var lens := actor.find_child("EmitterLens",true,false) as MeshInstance3D
	for health in [30,0]:
		drone.hp = health
		actor.presentation(state,true)
		var before := lens.material_overlay
		actor.prepare_outline()
		expect((before!=null)==(health>0) and lens.material_overlay==before,"Preparation preserves both active and hidden reveals")
	actor.free()

func courier():
	var actor := preload("res://courier.gd").new()
	root.add_child(actor)
	var state := {"tick":50,"player":{"x":0,"y":0,"z":0,"surface":"road","dodgeTicks":0}}
	actor.presentation(state,true)
	actor.pose(Vector3.ZERO,Vector3.UP,50)
	var hem := 0.0
	var pack := 0.0
	var cuff := 0.0
	for part: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if part.get_parent()==actor: continue
		for v in part.mesh.get_faces():
			var p: Vector3 = part.global_transform*v
			if p.y>0.395 and p.y<0.565:
				hem = maxf(hem,absf(p.x))
			if p.y>1.0 and p.y<1.5:
				pack = maxf(pack,p.z)
			if p.y>0.60 and p.y<1.1 and p.x>0.36:
				cuff = maxf(cuff,p.x)
	print("Courier hem, pack and wrist ",[hem,pack,cuff])
	expect(hem>0.45,"Split raincoat flares well beyond the stride")
	expect(pack>0.47,"Folded parcel breaks the back silhouette")
	expect(cuff>0.605,"Brass cuff breaks the side silhouette")
	var grade := Vector3(0,8,-1).normalized()
	for reduced in [true,false]:
		for tick in [50,55,58,68,69,50]:
			state.tick = tick
			state.player.dodgeTicks = 68-tick if tick>=55 and tick<68 else 0
			var saved := var_to_bytes(state)
			actor.presentation(state,reduced)
			actor.pose(Vector3.ZERO,grade,tick)
			var heels := 0
			for part: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
				if not part.is_visible_in_tree() or part.mesh is TorusMesh:
					continue
				# Read the low, flat ground strokes, excluding a trailing boot in a slide.
				var bound: AABB = (actor.global_transform.affine_inverse()*part.global_transform)*part.get_aabb()
				if bound.end.y>=0.06 or bound.size.x<0.5: continue
				for v in part.mesh.get_faces():
					var p: Vector3 = actor.to_local(part.global_transform*v)
					if p.z>0.15 and p.z<0.57 and absf(p.x)>0.18:
						heels |= 1 if p.x<0.0 else 2
						var height: float = (part.global_transform*v).dot(grade)
						expect(height>0 and height<0.06,"Heel mark stays on the sloping street")
			expect(heels==3,"Both heels stay marked within the movement ring through a slide and seek")
			expect(saved==var_to_bytes(state),"Heel cues never mutate a snapshot")
	actor.free()


# Sample the public mesh and animation textures. Track 2 frame 8 is the held
# reduced pose. Frame 12 commits and 15 returns all six roles to rest.
func street():
	var vat := preload("res://vat.gd").new()
	for role in vat.ARCH_COUNT:
		var motion := vat.pos_textures[role].get_image()
		for tier in 3:
			var mesh := vat.tier_mesh(role,tier)
			var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var rest := mesh.get_aabb()
			var rise := AABB()
			var strike := AABB()
			var recoil := 0.0
			for i in points.size():
				var a := motion.get_pixel(i,40)
				var b := motion.get_pixel(i,44)
				var c := motion.get_pixel(i,47)
				var before := points[i]+Vector3(a.r,a.g,a.b)
				var after := points[i]+Vector3(b.r,b.g,b.b)
				rise = AABB(before,Vector3.ZERO) if i==0 else rise.expand(before)
				strike = AABB(after,Vector3.ZERO) if i==0 else strike.expand(after)
				recoil = maxf(recoil,Vector3(c.r,c.g,c.b).length())
			expect(recoil<0.001,"Every detail level returns to rest")
			expect(strike.position.y>=-0.001,"Shield and robe stay above the road at commitment")
			if tier==0:
				print("Street rest, windup, commit ",[role,rest,rise,strike])
			match role:
				vat.ARCH_VENDOR:
					expect(rest.position.x < -0.69 and rise.position.x < -1.21,"Receipt unfolds beyond the reel at every distance")
				vat.ARCH_DRONE:
					expect(rest.position.y>1.76 and rise.end.y>2.92,"Hover and raised rotors retain air below the scout")
				vat.ARCH_CLOUD:
					expect(rest.size.x>1.69 and strike.size.x>2.47,"Cloud opens around the eye and clears the center on release")
				vat.ARCH_WARDEN:
					expect(rest.end.x>0.94 and rise.end.x>1.17 and strike.end.z>1.08,"Broad shield braces then thrusts ahead of the feet")
				vat.ARCH_INFORMANT:
					expect(rest.size.x>0.76 and rise.position.z < -1.02,"Wide reading head and a single trailing aerial")
				vat.ARCH_WITCH:
					expect(rest.end.x>1.0 and rise.end.x>1.19 and strike.end.z>1.0,"Outboard dish winds clear of the cloak before the throw")
	print("VAT pin ",vat.vat_digest()," ",vat.vat_summary().lod_triangles)


func bosses():
	var bell := preload("res://daemon_view.gd").new()
	var court := preload("res://moderate_view.gd").new()
	root.add_child(bell)
	root.add_child(court)
	var state := {"tick":99,"daemon":{"phase":2,"forecast":{"dueTick":100},"transitionUntil":0,"vulnerableUntil":0},
		"moderate":{"phase":2,"forecast":{},"transitionUntil":0,"vulnerableUntil":0,"vulnerableFrom":0,
			"policy":"","nextPolicy":"safety","changeTick":100}}
	var up := Vector3(-1,sqrt(5.0),-2).normalized()
	var gap := INF
	var load := INF
	var brim := 0.0
	for reduced in [true,false]:
		for policy in ["safety","liberties"]:
			state.moderate.nextPolicy = policy
			var saved := var_to_bytes(state)
			bell.present(state,reduced)
			court.present(state,reduced)
			expect(saved==var_to_bytes(state),"Boss portraits never change a warning or policy")
			# Look across the lower Bell lip towards the red striker under it.
			var lip := INF
			var head := -INF
			for mesh: MeshInstance3D in bell.find_children("*","MeshInstance3D",true,false):
				if not mesh.is_visible_in_tree() or mesh.get_parent() in bell.bands: continue
				for v in mesh.mesh.get_faces():
					var p := mesh.global_transform*v
					var local := bell.bell.to_local(p)
					if mesh.get_active_material(0)==bell.light and local.y<0.64:
						head = maxf(head,up.dot(p))
					if local.y>0.73 and local.y<1.06 and Vector2(local.x,local.z).length()>0.86:
						lip = minf(lip,up.dot(p))
			gap = minf(gap,lip-head)
			for pan in court.pans:
				var top := -INF
				for mesh: MeshInstance3D in pan.get_children():
					if mesh.get_active_material(0) not in [court.ivory,court.signal_light]: continue
					for v in mesh.mesh.get_faces():
						top = maxf(top,(mesh.transform*v).y)
				load = minf(load,-top)
			for mesh in court.court.get_children():
				if mesh is MeshInstance3D and mesh.get_active_material(0)==court.enamel:
					for v in mesh.mesh.get_faces():
						if v.y>0.33 and v.y<0.5:
							brim = maxf(brim,v.z)
	print("Bell lip to striker, pan headroom and cap visor ",[gap,load,brim])
	expect(is_finite(gap) and gap>0.21,"Bell striker reads beneath the flare at 45 degrees")
	expect(is_finite(load) and load>0.14,"Both pans leave space between hook and cargo")
	expect(brim>0.774,"Peaked cap projects in front of the officer")
	court.free()
	bell.free()
