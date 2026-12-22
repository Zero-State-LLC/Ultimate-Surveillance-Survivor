extends SceneTree
## R3-City · A03–05 A07 A14. The two strip IDs belong to two different
## readers. Check the visible metalwork emitted from the compiled recipe.
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, reason: String):
	if not ok:
		failed = true
		print("FAIL ",reason)

func run():
	var route := preload("res://route.gd").new()
	for civic in [true,false]:
		if not route.operation("standard","20261212","civicPulse","normal",false,civic):
			quit(1)
			return
		var before := route.world.duplicate(true)
		var works := preload("res://watchworks.gd").new()
		root.add_child(works)
		works.install(route.world.recipe)
		for pair in [["T1","74",-68.0,-65.0,48.5],["P1","77",-6.5,-2.5,1.25]]:
			var strip := works.get_node_or_null("Tread"+pair[0]) as MeshInstance3D
			check(is_instance_valid(strip)==civic,"physical strip "+pair[0]+" only in the Civic recipe")
			if not civic or not strip:
				continue
			var bounds: AABB = strip.global_transform*strip.get_aabb()
			check(absf(bounds.position.x-pair[2])<0.002 and absf(bounds.end.x-pair[3])<0.002,"match trip endpoints")
			check(absf(bounds.get_center().z-pair[4])<0.002 and bounds.position.y>=2.0 and bounds.end.y<2.06,"flush and centered over the actual trip")
			var station: Node3D = works.get_node("Station"+pair[1])
			var linked := station.find_children("*","Label3D",true,false).any(func(sign):return sign.text==pair[0])
			check(linked and strip.find_children("*","Label3D",true,false).any(func(sign):return sign.text==pair[0]),"same stamp on strip and reader")
		check(works.find_children("*","CollisionObject3D",true,false).is_empty() and route.world==before,"presentation only")
		if civic:
			var nodes := preload("res://nodes.gd").new()
			nodes.reset(route.world.recipe)
			var pad: Dictionary = route.world.recipe.sockets[0]
			var station := works.get_node("Station71") as Node3D
			for tick in range(1,181):
				var update := nodes.step(tick,pad,{"interact":tick<=60,"targetCycle":false},false)
				if tick not in [59,60,120,179,180]:
					continue
				var frame := {"player":pad,"contact":{"cameras":[]},"nodes":update.snapshot,"tick":tick}
				var original := frame.duplicate(true)
				for reduced in [false,true]:
					works.present(frame,reduced)
					var flags := station.find_children("Release*","MeshInstance3D",true,false).filter(func(n):return n.is_visible_in_tree())
					check(flags.size()=={59:0,60:4,120:2,179:1,180:0}[tick],"shutter countdown at "+str(tick))
					check(original==frame,"countdown never changes timing")
		works.free()
		var city := preload("res://city.gd").new()
		root.add_child(city)
		check(city.reset(route.world.recipe,1),"city admitted")
		preload("res://street_detail.gd").dress(city,ShaderMaterial.new())
		for site in route.world.recipe.solids:
			if site.kind!="column" and site.kind!="mount":continue
			var drain := city.find_child("Apron"+site.id,true,false) as MeshInstance3D
			check(is_instance_valid(drain)==civic,"Civic apron at "+site.id)
			if not civic or not drain:continue
			var box: AABB = drain.global_transform*drain.get_aabb()
			var p := Vector3(site.x0,site.y0,site.z0)/256.0
			var q := Vector3(site.x1,site.y0,site.z1)/256.0
			check(box.position.y>=p.y and box.end.y<p.y+0.052,"flush with ground")
			check(box.position.x<p.x and box.position.z<p.z and box.end.x>q.x and box.end.z>q.z,"apron surrounds cover")
		check(before==route.world and city.find_children("*","CollisionObject3D",true,false).is_empty(),"no added solid")
		if civic:
			var letters := city.find_children("*","Label3D",true,false)
			for number in ["77","78"]:
				check(letters.any(func(l):return l.text==number),"ornamental camera number "+number+" on its stone support")
		city.free()
		var stage := preload("res://city.gd").new()
		root.add_child(stage)
		check(stage.reset(route.world.recipe,1),"new city admitted")
		stage.present(route.state,[],"high")
		preload("res://evening.gd").present(stage,0,true)
		var socket := stage.find_child("BellKey",true,false) as MeshInstance3D
		check(is_instance_valid(socket)==civic,"interrupt inlay only at the Civic Bell")
		if civic and socket:
			var plate: AABB = socket.global_transform*socket.get_aabb()
			check(Vector2(plate.get_center().x,plate.get_center().z).distance_to(Vector2(72,0))<0.01,"grid key centered at the actual relay")
			check(plate.end.y<4.06 and plate.position.y>4.0,"key lies within the deck finish")
			var net := Vector3(64,4,6)
			check(not plate.grow(2.0).has_point(net),"independent network plinth")
		for mark in ["Hoist","Scales","Streetcar","Petition","Quayside"]:
			var hanging := stage.find_child(mark,true,false) as MeshInstance3D
			check(is_instance_valid(hanging)==civic,mark+" landmark in the correct edition")
			if not hanging:continue
			check(hanging.get_aabb().position.y>3.75,"unobstructed walk under "+mark)
			check(hanging.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no false cover under "+mark)
		stage.free()
	if not failed:print("PASS R3 city")
	quit(int(failed))
