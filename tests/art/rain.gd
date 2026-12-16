extends SceneTree
## #24 U-15. Check placement and presentation inputs. Pixel quality needs native capture.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")

func _initialize():
	_check.call_deferred()

func _check():
	var world := World.compile({"seed":"20261212","mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,"generatorVersion":Source.TUNING.generatorVersion})
	if not world.ok or not ResourceLoader.exists("res://rain.gd"):
		print("FAIL Service Seam fixture or rain unavailable")
		quit(1)
		return
	var before: Dictionary = world.recipe.duplicate(true)
	var view = load("res://rain.gd").new()
	root.add_child(view)
	view.install(world.recipe)
	var pad: Dictionary = before.surfaces[3]
	var state := {"tick":23,"player":pad.duplicate()}
	var original := state.duplicate(true)
	view.present(state,false)
	if world.recipe != before or state != original or not view.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL rain must be presentation only")
		quit(1)
		return
	if not view.is_visible_in_tree():
		print("FAIL missing rain on Service Seam")
		quit(1)
		return
	for other in before.surfaces:
		if other.id == pad.id:
			continue
		view.present({"tick":23,"player":other},false)
		if view.is_visible_in_tree():
			print("FAIL drizzle outside Service Seam")
			quit(1)
			return
	view.present(state,true)
	if view.is_visible_in_tree():
		print("FAIL drizzle in reduced motion")
		quit(1)
		return
	view.present(state,false)
	if not _grounded(view,pad,before.solids):
		print("FAIL rain footprint, cover clearance or batch count")
		quit(1)
		return
	if not _motion(view,state):
		print("FAIL rain tick, replay or ramp fade")
		quit(1)
		return
	print("PASS rain")
	quit()

func _grounded(view: Node3D,pad: Dictionary,solids: Array) -> bool:
	var surfaces := 0
	var quarters := {}
	for mesh in view.find_children("*","MeshInstance3D",true,false):
		surfaces += mesh.mesh.get_surface_count()
		for vertex in mesh.mesh.get_faces():
			var at: Vector3 = mesh.to_global(vertex)*256.0
			if at.y <= pad.y or at.y > pad.y+6 or at.x <= pad.x0 or at.x >= pad.x1 or at.z <= pad.z0 or at.z >= pad.z1:
				return false
			for solid in solids:
				if solid.surface == pad.id and at.x >= solid.x0 and at.x <= solid.x1 and at.z >= solid.z0 and at.z <= solid.z1:
					return false
			quarters[Vector2(signf(at.x-pad.x),signf(at.z-pad.z))] = true
	return quarters.size()==4 and surfaces <= 2

func _motion(view: Node3D,state: Dictionary) -> bool:
	var model: MeshInstance3D = view.find_children("*","MeshInstance3D",true,false)[0]
	var material := model.get_active_material(0) as ShaderMaterial
	if not material or material.get_shader_parameter("strength") != 1.0:
		return false
	for tick in [23,24,24,23]:
		state.tick = tick
		view.present(state,false)
		if material.get_shader_parameter("committed_tick") != tick:
			return false
	state.player.x = state.player.x0+256
	view.present(state,false)
	var strength: float = material.get_shader_parameter("strength")
	var player: Vector2 = material.get_shader_parameter("player")
	return strength > 0 and strength < 1 and player == Vector2(-23,0)
