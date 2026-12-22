extends SceneTree
## R6-City A02-05 A07-10 A14. Actual baked hardware under changing
## condition, and the public street model with presentation enabled.
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, reason: String):
	if not ok:
		print("FAIL ",reason)
		failed = true

func _facets(station: Node3D) -> Dictionary:
	var points := {}
	for item: MeshInstance3D in station.find_children("*","MeshInstance3D",true,false):
		if item.is_visible_in_tree():
			for vertex: Vector3 in item.mesh.get_faces():
				points[(item.transform*vertex).snappedf(0.001)] = true
	return points

func _hardware(recipe: Dictionary):
	var view := preload("res://watchworks.gd").new()
	root.add_child(view)
	view.install(recipe)
	for socket in recipe.sockets:
		if socket.kind!="camera":continue
		var nodes := preload("res://nodes.gd").new()
		var s := {"player":socket,"contact":{"cameras":[]},"nodes":nodes.reset(recipe)}
		var station: Node3D = view.get_node("Station"+socket.id)
		var lens: Vector3 = view.lenses()[socket.id]
		var poses := [s.nodes]
		for tick in [1,25,49]:
			poses.append(nodes.step(tick,socket,{"interact":true,"targetCycle":true},false).snapshot)
		var forms := {}
		for hits in [0,1,2,3,1,0,3,2,1]:
			s.nodes = poses[hits]
			var before := s.duplicate(true)
			view.present(s,true)
			var parts := _facets(station)
			if forms.has(hits):check(forms[hits]==parts,"repeatable hardware "+socket.id)
			forms[hits] = parts
			check(s==before and lens==view.lenses()[socket.id],"fixed lens and authority "+socket.id)
		# Losing the edge tab should take a piece of shell with it. A thin
		# paint change or extra crack would leave the old vertices in place.
		var lost := AABB()
		var started := false
		for p: Vector3 in forms[0]:
			if forms[1].has(p):continue
			lost = lost.expand(p) if started else AABB(p,Vector3.ZERO)
			started = true
		check(lost.size.y>0.34 and lost.size.z>0.62,"shed deep panel on first hit "+socket.id)
		# The critical cable hangs forward of the torn visor. After
		# destruction the fallen glass is visible outside the socket.
		var lead := false
		for p: Vector3 in forms[2]:
			if not forms[1].has(p) and p.z>1.61 and p.x>1.09 and p.y<station.get_node("Lens").position.y-0.66:
				lead = true
		check(lead,"free lead "+socket.id)
		var lens_tip := false
		for p: Vector3 in forms[3]:
			if p.x< -0.65 and p.z>1.55 and p.y<station.get_node("Lens").position.y-0.71:
				lens_tip = true
		check(lens_tip,"fallen lens "+socket.id)
	view.free()

func _wall(city, at: Vector3) -> MeshInstance3D:
	for item: MeshInstance3D in city.find_children("*","MeshInstance3D",true,false):
		if item.has_meta("ground") and item.position.is_equal_approx(at):
			return item.find_children("*","MeshInstance3D",true,false).front()
	return null

func _corner(city):
	var panel := _wall(city,Vector3(-69,1.5,-4))
	check(panel!=null,"opening corner")
	if panel:
		var rim := 0
		for p: Vector3 in panel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if p.z>1.85 and p.y>0.7 and p.y<1.21 and absf(p.x)<1.02:rim+=1
		check(rim>36,"ribbed deep return at the near face")
		check(panel.get_aabb().size.is_equal_approx(Vector3(4,3,4)),"registered intake size")
	var intake := city.find_child("Apron64",true,false) as MeshInstance3D
	check(intake.get_aabb().end.z>3.41 and intake.get_aabb().end.y<0.052,"flush curb cut")
	var waiting := city.find_child("WaitingRoom",true,false) as MeshInstance3D
	var count := 0
	for p: Vector3 in waiting.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(p.x)<4.1 and p.z< -0.57 and p.y>0.5:count+=1
	check(count>60,"recessed passenger seats behind the ticket windows")

func _plaza(city):
	# The square is the reader on P1. Its neighbour has a round eye
	# with a centre pin. The same non-colour insets face all four streets.
	for side in [-1,1]:
		var body := _wall(city,Vector3(12*side,3.5,5))
		check(body!=null,"Plaza camera base")
		if not body:continue
		var vertices: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for turn in 4:
			var square := true
			for x in [-1,1]:
				for y in [-1,1]:
					var p := Basis(Vector3.UP,turn*PI/2)*Vector3(0.39*x,0.169+0.39*y,0.98)
					if not Array(vertices).any(func(v):return p.distance_to(v)<0.064):square = false
			var centre := Basis(Vector3.UP,turn*PI/2)*Vector3(0,0.169,0.98)
			var pin: bool = Array(vertices).any(func(v):return centre.distance_to(v)<0.052)
			check(square==(side<0) and pin==(side>0),"reader and neighbour retain different crests")
		check(body.get_aabb().size.is_equal_approx(Vector3(2,3,2)),"registered plinth")

func _paving(recipe: Dictionary):
	var plaza := preload("res://plaza.gd").new()
	root.add_child(plaza)
	plaza.install(recipe)
	var grid := 0
	var steps := 0
	for model: MeshInstance3D in plaza.find_children("*","MeshInstance3D",true,false):
		var vertices: PackedVector3Array = model.mesh.get_faces()
		if model.position.x==64.0:
			# Keep the ducts, but reduce the number of thin strips and
			# small competing highlights across the two attack lanes.
			for i in range(0,vertices.size(),3):
				if vertices[i].y>=0.01 and absf(vertices[i].x)<3.65 and absf(vertices[i].z)<3.65:grid+=1
		elif model.position.x==128.0:
			for v: Vector3 in vertices:
				if absf(v.x)>5.73 and absf(v.z)>3.9 and v.y<=0.012:steps+=1
	check(grid>30 and grid<214,"quiet service grate across the eye")
	check(steps>=36,"stepped stone relief around Court")
	plaza.free()

func _alley(city):
	var gallery := city.find_child("DispatchGallery",true,false) as MeshInstance3D
	var return_detail := 0
	var silhouette := 0
	for p: Vector3 in gallery.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if p.x> -8.34 and p.z< -4.68 and p.y>4.53 and p.y<7.12:return_detail+=1
		if p.z> -3.2 and p.x> -9.34 and p.y>6.39:silhouette+=1
	check(return_detail>120 and silhouette>86,"posters and perched birds on the turn")
	var a := gallery.get_aabb()
	check(a.position.y>3.75 and a.end.x< -5.0,"no false wall or ramp encroachment")

func _quay(city, recipe: Dictionary):
	var stage := preload("res://quay.gd").new()
	root.add_child(stage)
	stage.install(recipe)
	var ends := 0
	for model: MeshInstance3D in stage.find_children("*","MeshInstance3D",true,false):
		for p: Vector3 in model.mesh.get_faces():
			if absf(p.x)>5.4 and absf(p.z)>1.735 and p.y>0.011:ends+=1
	check(ends>=120,"flush endgrain cheeks either side of the quay")
	stage.free()
	var pier := city.find_child("FerryRope",true,false) as MeshInstance3D
	var skyline := false
	for p: Vector3 in pier.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var v := pier.to_global(p)
		if v.z< -35 and v.y> -0.2:skyline = true
	check(skyline,"raised ferry rig clear of walking surface")
	var pad: Dictionary = recipe.surfaces[6]
	city.present({"player":pad,"tick":9700,"gates":{}},[],"performance")
	preload("res://evening.gd").present(city,9700,true)
	var mist: Color = city._weather._weather.fog_light_color
	check(mist.b-mist.r>0.19,"cool dawn haze behind the tide")

func _wires(city):
	# Front-most cable shadows cut through the painted ferry and the
	# bird perch. Follow actual cable triangles, including long spans.
	for district in [3,6]:
		var corner := Vector3(0,4,64) if district==3 else Vector3(192,2,0)
		var eye: Camera3D = city._camera
		eye.position = corner+preload("res://main.gd").VIEW
		eye.look_at(corner)
		var bounds := root.get_visible_rect().size
		var area := Rect2(0.126,0.295,0.051,0.068) if district==6 else Rect2(0.144,0.304,0.048,0.039)
		var cross := 0
		var cables := 0
		for item: MeshInstance3D in city.find_children("*","MeshInstance3D",true,false):
			if item.global_position!=corner or not item.mesh is ArrayMesh:continue
			var data := item.mesh.surface_get_arrays(0)
			if not data[Mesh.ARRAY_TEX_UV] or not data[Mesh.ARRAY_INDEX]:continue
			for i in range(0,data[Mesh.ARRAY_INDEX].size(),3):
				var a: int = data[Mesh.ARRAY_INDEX][i]
				var b: int = data[Mesh.ARRAY_INDEX][i+1]
				if data[Mesh.ARRAY_TEX_UV][a].x!=5.0:continue
				cables+=1
				var p: Vector3 = data[Mesh.ARRAY_VERTEX][a]
				var q: Vector3 = data[Mesh.ARRAY_VERTEX][b]
				for j in 126:
					var v := p.lerp(q,float(j)/125)
					if v.z>6.69 and area.has_point(eye.unproject_position(v+corner)/bounds):cross+=1
		check(cables>0 and cross==0,"suspension clear of emblem "+str(district)+" intersections "+str(cross)+" of "+str(cables))

func _title(city):
	var home := preload("res://home.gd").new()
	root.add_child(home)
	var eye: Camera3D = city._camera
	home.frame_corner(eye,city._actor,city._weather._weather,Vector3(-72,3,-14))
	var setpiece: Node3D = city.find_child("TitleBackdrop",true,false)
	check(setpiece!=null,"framed title")
	if setpiece:
		var overhead := false
		for model: MeshInstance3D in setpiece.find_children("*","MeshInstance3D",true,false):
			var limits := model.global_transform*model.get_aabb()
			if limits.size.x>8 and limits.position.y>3.5 and limits.end.z< -5:overhead = true
		check(overhead,"a suspended lamp span overhead")
		for batch: MultiMeshInstance3D in setpiece.find_children("*","MultiMeshInstance3D",true,false):
			check(batch.multimesh.instance_count<1700,"trim hidden skyline floors")
		home.leave_corner(eye)
		check(not setpiece.visible and eye.environment==null,"no title geometry in play")
	home.free()

func run():
	var route := preload("res://route.gd").new()
	if not route.operation("standard","20261212","civicPulse","normal",false,true):
		quit(1)
		return
	var recipe: Dictionary = route.world.recipe
	var original := recipe.duplicate(true)
	_hardware(recipe)
	var city := preload("res://city.gd").new()
	root.add_child(city)
	check(city.reset(recipe,1),"accepted city")
	city.present(route.state,[],"high")
	preload("res://evening.gd").present(city,0,true)
	_corner(city)
	_plaza(city)
	_paving(recipe)
	_alley(city)
	_wires(city)
	_title(city)
	_quay(city,recipe)
	check(city.find_children("*","CollisionObject3D",true,false).is_empty(),"no new collision")
	city.free()
	check(original==recipe,"untouched recipe")
	if not failed:print("PASS R6 city")
	quit(int(failed))
