extends SceneTree
## R2-STREET, #24 A03–05 A07 A14. Read the actual fittings at the playing
## angle, with all damage and suppression snapshots supplied by Nodes.
const World := preload("res://world_recipe.gd")
const Nodes := preload("res://nodes.gd")
const Works := preload("res://watchworks.gd")
var failed := false
var view := Works.new()
var eye := Camera3D.new()

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		failed = true
		print("FAIL ",label)

func run():
	var world := World.compile(World.civic_request("20261212","standard"))
	if not world.ok:
		quit(1)
		return
	var original: Dictionary = world.recipe.duplicate(true)
	root.add_child(view)
	root.add_child(eye)
	eye.fov = 43
	view.install(world.recipe)
	for socket in world.recipe.sockets:
		_damage(world.recipe,socket)
		_shutter(world.recipe,socket)
	_contact(world.recipe)
	_mounts(world.recipe)
	_sightline()
	check(world.recipe == original,"unchanged world")
	check(view.find_children("*","CollisionObject3D",true,false).is_empty(),"no new collision")
	if not failed:
		print("PASS watchworks")
	quit(int(failed))

func _sightline():
	var route := preload("res://route.gd").new()
	if not route.operation("standard","20261212","civicPulse","normal",false,true):
		check(false,"sightline operation")
		return
	var station := view.get_node("Station71") as Node3D
	var offset: Vector3 = preload("res://main.gd").VIEW
	for tick in range(1,351):
		var cmd := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
		if tick<=230:
			cmd.moveZ = -127
		else:
			cmd.moveX = 127 if tick<=290 else -127
		if not route.move(cmd):
			check(false,"sightline commands")
			return
		if tick not in [230,290,350]:
			continue
		if tick==290:
			check(route.kernel.digest()=="e77d288f22607d0b3599d3e48700747a5d57c17b9ac989417be58f264c73dcff","held-out path")
		for reduced in [false,true]:
			view.present(route.state,reduced,offset)
			check(station.is_visible_in_tree()==(tick!=290),"opaque camera across the Courier "+str(tick))
			check(view.lenses().has("71"),"HUD anchor survives cutaway")

func _damage(recipe: Dictionary, socket: Dictionary):
	var nodes := Nodes.new()
	var state := {"player":socket,"nodes":nodes.reset(recipe),"contact":{"cameras":[]}}
	var station := view.get_node("Station"+socket.id) as Node3D
	var pad := Vector3(socket.x,socket.y,socket.z)/256.0
	eye.position = pad+preload("res://main.gd").VIEW
	eye.look_at(pad)
	var count := 4 if socket.kind=="relay" else 3
	var housing := station.get_node("Housing") as MeshInstance3D
	var face := housing.mesh.get_faces()
	var from := housing.to_local(eye.global_position)
	for remaining in range(count,-1,-1):
		var before := state.duplicate(true)
		view.present(state,remaining%2==1)
		check(state==before,"read-only presentation")
		var ticks := []
		for tab: MeshInstance3D in station.find_children("Integrity*","MeshInstance3D",true,false):
			if tab.is_visible_in_tree():
				var center := eye.unproject_position(tab.global_position)
				if remaining==count:
					var top := housing.to_local(tab.to_global(Vector3.UP*0.5))
					for i in range(0,face.size(),3):
						if Geometry3D.segment_intersects_triangle(from,top,face[i],face[i+1],face[i+2])!=null:
							check(false,"housing covers "+socket.id+" "+tab.name)
							break
				for last in ticks:
					check(center.distance_to(last)*1080.0/root.get_visible_rect().size.y >= 8.0,"separate engraved divisions on "+socket.id)
				ticks.append(center)
		if ticks.size()!=remaining:
			check(false,"visible integrity on %s expected %d got %d" % [socket.id,remaining,ticks.size()])
			return
		var wire := station.get_node("Wire") as MeshInstance3D
		var fracture := station.get_node("Fracture") as MeshInstance3D
		check(wire.is_visible_in_tree()==(remaining<=1),"hanging wire only at critical or below")
		check(fracture.is_visible_in_tree()==(remaining<count),"casing damage persists")
		if remaining:
			state.nodes = nodes.step(state.nodes.ready,socket,{"interact":true,"targetCycle":true},false).snapshot
	_hardware(station,socket.id,false,true)

func _hardware(station: Node3D, id: String, closed: bool, destroyed: bool):
	var lens := station.get_node_or_null("Lens") as MeshInstance3D
	if not lens:
		check(false,"missing identifiable optical source at "+id)
		return
	check(lens.global_position.is_equal_approx(view.lenses()[id]),"projection bound to lens on "+id)
	check(lens.is_visible_in_tree()==(not closed and not destroyed),"active light on "+id)
	for part in station.find_children("*","OmniLight3D",true,false):
		check(part.is_visible_in_tree()==lens.is_visible_in_tree(),"no glow from inactive lens "+id)
	for fitting in ["Shutter","Burnout"]:
		var part := station.get_node_or_null(fitting) as MeshInstance3D
		var expected := closed if fitting=="Shutter" else destroyed
		check(part!=null and part.is_visible_in_tree()==expected,fitting+" on "+id)

func _shutter(recipe: Dictionary, socket: Dictionary):
	var station := view.get_node("Station"+socket.id) as Node3D
	var nodes := Nodes.new()
	nodes.reset(recipe)
	var state := {"player":socket,"contact":{"cameras":[]}}
	var command := {"interact":true,"targetCycle":false}
	for tick in range(1,61):
		state.nodes = nodes.step(tick,socket,command,false).snapshot
	command.interact = false
	for tick in [60,179,180]:
		if tick!=60:
			state.nodes = nodes.step(tick,socket,command,false).snapshot
		view.present(state,tick!=60)
		_hardware(station,socket.id,tick<180,false)

func _contact(recipe: Dictionary):
	# Stand at the Residential pad on tick one. The local camera sees us,
	# but there has been no time for a report to reach another station.
	var contact := preload("res://contact.gd").new()
	var pad: Dictionary = recipe.sockets[0]
	var state := {"player":pad,"contact":contact.reset(recipe,true)}
	view.present(state,false)
	var lens := view.get_node("Station71/Lens") as MeshInstance3D
	var home := lens.global_position
	var idle: Color = lens.material_override.emission
	contact.step(1,pad,{})
	state.contact = contact.snapshot()
	var original := state.duplicate(true)
	var anchors := view.lenses()
	for reduced in [false,true]:
		view.present(state,reduced)
		check(state==original,"glance leaves contact untouched")
		check(lens.global_position.is_equal_approx(home)==reduced,"stationary reduced lens")
		check(anchors["71"].is_equal_approx(lens.global_position),"live HUD anchor")
		check(lens.material_override.emission!=idle,"contact lens changes")
		check(view.get_node("Station72/Lens").material_override.emission==idle,"other lens idle")
		check(not view.get_node("Station74").is_visible_in_tree(),"other districts hidden")

func _mounts(recipe: Dictionary):
	var city := preload("res://city.gd").new()
	root.add_child(city)
	if not city.reset(recipe,1):
		check(false,"mount fixture rejected")
		return
	preload("res://street_detail.gd").dress(city,ShaderMaterial.new())
	var stations := 0
	for id in ["71","72"]:
		var station := view.get_node("Station"+id) as Node3D
		for solid: MeshInstance3D in city.find_children("*","MeshInstance3D",true,false):
			if not solid.has_meta("ground") or not solid.global_position.is_equal_approx(station.position-Vector3.UP*1.5):
				continue
			var panels := solid.find_children("*","MeshInstance3D",true,false)
			check(panels.size()==1 and solid.layers==0,"one visible mount, attached to the cutaway")
			if panels.size()!=1:
				continue
			var body := panels[0] as MeshInstance3D
			var bounds := body.get_aabb()
			check(bounds.size.is_equal_approx(Vector3(2,3,2)) and bounds.get_center().length()<0.001,"registered mount dimensions")
			check(body.mesh.get_surface_count()==1,"one housing batch")
			# The HVAC has seven concentric circular grilles just below the rim.
			# A solid equipment deck should not duplicate the fan under the pole.
			var rings := 0
			for p in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if p.y>1.47 and Vector2(p.x,p.z).length()<0.84:
					rings+=1
			check(rings<100,"distinct, solid camera deck at "+id)
			stations+=1
	check(stations==2,"both Residential camera mounts")
	city.free()
