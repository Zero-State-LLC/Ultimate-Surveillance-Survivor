extends SceneTree
## R4-City. Verify the actual dressings at street scale, from the admitted
## recipe, with both the ordinary camera and the cutaway in effect.
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, reason: String):
	if not ok:
		failed = true
		print("FAIL ",reason)

func _mount(city, site: Dictionary) -> MeshInstance3D:
	var at := Vector3(site.x0+site.x1,site.y0+site.y1,site.z0+site.z1)/512.0
	for wall: MeshInstance3D in city._solids:
		if not wall.position.is_equal_approx(at):continue
		var fittings := wall.find_children("*","MeshInstance3D",true,false)
		if fittings.size()==1:return fittings.front()
	return null

func _corners(city,recipe: Dictionary):
	for id in ["42","45"]:
		var site: Dictionary = recipe.solids.filter(func(r):return r.id==id).front()
		var panel := _mount(city,site)
		check(panel!=null,"one batch stays on "+id)
		if not panel:continue
		var extent := panel.global_transform*panel.get_aabb()
		var lo := Vector3(site.x0,site.y0,site.z0)/256.0
		var hi := Vector3(site.x1,site.y1,site.z1)/256.0
		check(extent.position.is_equal_approx(lo) and extent.end.is_equal_approx(hi),"retain physical bounds "+id)
		var data := panel.mesh.surface_get_arrays(0)
		var lit := 0
		var brick := 0
		for uv: Vector2 in data[Mesh.ARRAY_TEX_UV]:
			if roundi(uv.x)==3:lit += 1
			if roundi(uv.x)==4:brick += 1
		check(lit>0,"lit opening or fascia on mount "+id)
		if id=="42":check(brick>0,"brick return on CAM 71")
		var expected := "EVERY STEP\nACCOUNTED FOR" if id=="42" else "T1"
		var lines := panel.find_children("*","Label3D",true,false)
		check(lines.any(func(sign):return sign.text==expected),"mounted notice "+expected)

func _terminal(city,recipe:Dictionary):
	var terminal := city.find_child("WaitingRoom",true,false) as MeshInstance3D
	check(terminal!=null,"shelter visible on T1 approach")
	if not terminal:return
	var bounds := terminal.global_transform*terminal.get_aabb()
	var north: float = recipe.surfaces[1].z0/256.0
	check(bounds.end.z < north and bounds.end.x < -67.0,"uprights outside the street and the incoming ramp")
	check(terminal.find_children("*","Label3D",true,false).any(func(l):return l.text=="T1"),"the terminal repeats the linked tread")
	var awning := city.find_child("GlassRoof",true,false) as MeshInstance3D
	check(awning!=null and awning.get_aabb().position.y>3.75,"passable overhead shelter")
	if not awning:return
	var signs := terminal.find_children("*","Label3D",true,false)
	if signs.is_empty():return
	var sign: Label3D = signs.front()
	for z in [43.0,46.95,50.05]:
		var eye := Vector3(-64,2,z)+preload("res://main.gd").VIEW
		var top := sign.global_position+Vector3.UP*0.54
		var cap: AABB = awning.global_transform*awning.get_aabb()
		check(cap.intersects_segment(eye,top)==null,"T1 clear of the canopy on approach "+str(z))

func _service(city,recipe:Dictionary):
	var pad: Dictionary = recipe.surfaces[3]
	var overhead := city.find_child("DispatchGallery",true,false) as MeshInstance3D
	check(overhead!=null,"high loading bay at the Service turn")
	if not overhead:return
	var bounds := overhead.global_transform*overhead.get_aabb()
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	check(bounds.position.y>hub.y+3.75 and bounds.end.x<hub.x-5.0,"raised and clear of the turn")
	check(overhead.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"gallery adds no false cover")
	var mat := overhead.material_override as ShaderMaterial
	check(mat.get_shader_parameter("spans")==true,"gallery clears live actor columns")
	# At the fork, even a correctly stencilled overlay can turn a raised
	# shutter into an apparent part of the watcher field. Cast through the
	# full model from the real street camera at the turn and approach.
	for key: Vector3 in [Vector3(-9.6016,0,0),Vector3(-1.3516,0,-0.0273),Vector3(0,0,-5.4219)]:
		var eye := hub+key+preload("res://main.gd").VIEW
		var conflicts := 0
		for socket in recipe.sockets:
			if socket.kind!="camera" or socket.surface!=pad.id:continue
			var a: Array = socket.aperture
			var first := Vector2(a[0],a[1])/256.0
			var area := Rect2(first,Vector2(a[2],a[3])/256.0-first).grow(0.55)
			for point: Vector3 in overhead.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var p := overhead.global_transform*point
				var projected := eye+(p-eye)*(eye.y-hub.y)/(eye.y-p.y)
				if area.has_point(Vector2(projected.x,projected.z)):conflicts+=1
		check(conflicts==0,"gallery projects "+str(conflicts)+" points over fields from "+str(key))
	var paint := overhead.find_children("*","OmniLight3D",true,false)
	check(paint.any(func(n):return n.light_color.g>n.light_color.r and n.light_color.g>n.light_color.b),"one green service signal")
	var drain := city.find_child("Spillway",true,false) as MeshInstance3D
	check(drain!=null and drain.get_aabb().end.y<0.053,"drain across a dry turnout lies flat")

func _stone(city,recipe:Dictionary):
	for i in [2,5]:
		var pad: Dictionary = recipe.surfaces[i]
		var hub := Vector3(pad.x,pad.y,pad.z)/256.0
		for direction in ["West","North"]:
			var name: String = ("Tribunal" if i==5 else "Petition")+direction
			var wings := city.find_child(name,true,false) as MeshInstance3D
			check(wings!=null,"stair edge and pilasters at "+name)
			if not wings:continue
			var ext := wings.global_transform*wings.get_aabb()
			var west: bool = direction=="West"
			check(ext.end.x<hub.x-24.0 if west else ext.end.z<hub.z-24.0,"columns clear of deck "+name)
			for corner: Vector3 in wings.mesh.get_faces():
				var point := wings.global_transform*corner-hub
				if absf(point.z if west else point.x)<3.5:
					check(false,"keep the ramp mouth open "+name)
					break
	var lip := city.find_child("RelayFoot",true,false) as MeshInstance3D
	check(lip!=null and lip.get_aabb().end.y<0.053,"metal rim survives plinth cutaway")
	var bell := city.find_child("BellStrike",true,false) as MeshInstance3D
	if not bell:
		check(false,"distinct bell grip")
	else:
		var shape := bell.get_aabb()
		check(bell.global_position==Vector3(72,4,0) and shape.end.y<0.06 and shape.position.y>0.0,"flat grip at legal interrupt")

func _steps(city,recipe: Dictionary):
	var pier := city.find_child("FerryRope",true,false) as MeshInstance3D
	var dawn := city.find_child("DawnWake",true,false) as MeshInstance3D
	check(pier!=null and dawn!=null,"see water and mooring from the ferry landing")
	if not pier or not dawn:return
	var pad: Dictionary = recipe.surfaces[6]
	var north: float = pad.z0/256.0
	var wall := pier.global_transform*pier.get_aabb()
	check(wall.end.z<north,"mooring outside playable deck")
	var water := dawn.global_transform*dawn.get_aabb()
	var level: float = preload("res://atmosphere.gd").WATER_LEVEL
	check(water.end.z<north-2 and water.position.y>=level and water.end.y<level+0.10,"reflection only on open harbor water")
	var hold := Vector3(pad.x,pad.y,pad.z)/256.0
	city._camera.position = hold+preload("res://main.gd").VIEW
	city._camera.look_at(hold)
	var sample := hold+Vector3(12,level-hold.y,-44)
	var foot := Vector3(hold.x+12,hold.y+1, north-1.36)
	for point: Vector3 in [sample,foot]:
		check(root.get_visible_rect().has_point(city._camera.unproject_position(point)),"45 degree framing of the edge")
	check(water.grow(0.1).has_point(sample) and wall.has_point(foot),"framing points lie inside rendered bounds")
	# The rightmost waterline can sit under the Exposure panel. Keep the
	# suspended ferry pictogram in the left midground, clear of the hold.
	var gantry := city.find_child("Quayside",true,false) as MeshInstance3D
	var visible := 0
	for p: Vector3 in gantry.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if p.y>5.34 or p.x> -9.0:continue
		var point := gantry.global_transform*p
		var px: Vector2 = city._camera.unproject_position(point)/root.get_visible_rect().size
		if Rect2(0.025,0.154,0.321,0.57).has_point(px):visible += 1
	check(visible>100,"ferry pictogram beyond the left edge of the legal hold")

func _families(recipe: Dictionary):
	var hardware := preload("res://watchworks.gd").new()
	root.add_child(hardware)
	hardware.install(recipe)
	var heights := {}
	for post in recipe.sockets:
		if post.kind!="camera":continue
		var station := hardware.get_node("Station"+post.id) as Node3D
		var lens := station.get_node("Lens") as MeshInstance3D
		var pitch := lens.position.y
		if heights.has(post.sensor):
			check(is_equal_approx(heights[post.sensor],pitch),"matching hardware of a family")
		else:
			for other in heights:
				check(absf(heights[other]-pitch)>0.21,post.sensor+" and "+other+" have different heights")
			heights[post.sensor]=pitch
		check(hardware.lenses()[post.id].is_equal_approx(lens.global_position),"moves with the arm")
		var nodes := preload("res://nodes.gd").new()
		nodes.reset(recipe)
		var snapshot := {"player":post,"contact":{"cameras":[]}}
		for tick in [1,25,49]:
			snapshot.nodes=nodes.step(tick,post,{"interact":true,"targetCycle":true},false).snapshot
			hardware.present(snapshot,true)
			var rim := station.get_node("Housing") as MeshInstance3D
			if tick==49:
				check(not lens.visible and station.get_node("Burnout").visible,"dead lamp "+post.id)
				check(rim.get_aabb().end.y<pitch,"dead arm has physically dropped "+post.id)
			else:check(rim.get_aabb().end.y>pitch,"damaged housing remains intact "+post.id)
		var fresh := nodes.reset(recipe)
		snapshot.nodes=fresh
		hardware.present(snapshot,true)
		check(lens.visible and station.get_node("Housing").get_aabb().end.y>pitch,"intact after new snapshot")
	check(heights.size()==5,"five camera types")
	hardware.free()

func run():
	var route := preload("res://route.gd").new()
	if not route.operation("standard","20261212","civicPulse","normal",false,true):
		quit(1)
		return
	var recipe: Dictionary = route.world.recipe
	var before := recipe.duplicate(true)
	var city := preload("res://city.gd").new()
	root.add_child(city)
	check(city.reset(recipe,1),"admitted city")
	city.present(route.state,[],"high")
	preload("res://evening.gd").present(city,0,true)
	_corners(city,recipe)
	_terminal(city,recipe)
	_service(city,recipe)
	_stone(city,recipe)
	_steps(city,recipe)
	_families(recipe)
	check(recipe==before,"decoration leaves world intact")
	check(city.find_children("*","CollisionObject3D",true,false).is_empty(),"no extra blockers")
	city.free()
	if not failed:print("PASS R4 city")
	quit(int(failed))