extends Node3D
## Isolated presentation study. Feed committed poses only.
const World := preload("res://world_recipe.gd")
const Stream := preload("res://stream.gd")
const Q := 256.0

var _stream = preload("res://residency.gd").new()
var _world: Dictionary
var _ground: Node3D
const Weather := preload("res://atmosphere.gd")
const Courier := preload("res://courier.gd")
var _actor: Courier
var _weather: Weather
var _camera: Camera3D
var _solids := {}
var _locks := {}
var _ramps := {}
var _pads := {}

func reset(recipe: Dictionary, generation: int) -> bool:
	var admitted := World.validate(recipe)
	if not admitted.ok:
		return false
	_world = admitted
	_stream.begin(admitted, generation)
	if _ground:
		_ground.free()
	_solids.clear()
	_locks.clear()
	_ramps.clear()
	_pads.clear()
	_ground = Node3D.new()
	add_child(_ground)
	_actor = Courier.new()
	_weather = Weather.new()
	_ground.add_child(_weather)
	_ground.add_child(_actor)
	_camera = Camera3D.new()
	_ground.add_child(_camera)
	_camera.fov = 43
	_camera.current = true
	for s in admitted.recipe.surfaces:
		var pos := Vector3(s.x, s.y, s.z) / Q
		var size := Vector3(s.x1-s.x0, 0, s.z1-s.z0) / Q
		size.y = 1.5
		_pads[s.id] = _box(_ground, pos - Vector3.UP*0.75, size, Color("546071"))
	_weather.pave(_pads)
	for link in admitted.recipe.links:
		_add_ramp(link)
	for solid in admitted.recipe.solids:
		var lo := Vector3(solid.x0,solid.y0,solid.z0) / Q
		var hi := Vector3(solid.x1,solid.y1,solid.z1) / Q
		var box := _box(_ground, (hi+lo)*0.5, hi-lo, Color("364556"))
		var plating := ShaderMaterial.new()
		plating.shader = preload("res://cover.gdshader")
		plating.set_shader_parameter("dimensions",hi-lo)
		plating.set_shader_parameter("tint",Color(Weather.ACCENTS[int(solid.surface)-21]))
		plating.set_shader_parameter("kind",["mount","column","gate"].find(solid.kind))
		box.material_override = plating
		box.set_meta("ground",lo.y)
		_solids[box] = solid.until
	return true

func _box(parent: Node, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.position = at
	var mesh := BoxMesh.new()
	mesh.size = size
	n.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	n.material_override = material
	parent.add_child(n)
	return n

func _add_ramp(link: Dictionary):
	var a := Vector3(link.a[0], link.a[1], link.a[2]) / Q
	var b := Vector3(link.b[0], link.b[1], link.b[2]) / Q
	var along := (b-a).normalized()
	var right := Vector3.UP.cross(along).normalized()
	var normal := along.cross(right)
	var top := (a+b)*0.5
	var deck := _box(_ground, top-normal*0.25, Vector3(link.width/Q,0.5,a.distance_to(b)), Color("646a70"))
	deck.basis = Basis(right,normal,along)
	_ramps[link.id] = deck
	for sign_x: int in [-1,1]:
		var length := a.distance_to(b)
		var lip: float = sign_x * (link.width/Q*0.5 + 0.07)
		_box(deck,Vector3(lip,0.27,0),Vector3(0.14,0.16,length),Color("1d303e"))
		_box(deck,Vector3(lip,1.13,0),Vector3(0.10,0.098,length),Color("fec156"))
		_box(deck,Vector3(lip*0.82,0.255,0),Vector3(0.10,0.01,length),Color("fff4dc"))
		for n in range(-3,4):
			_box(deck,Vector3(lip,0.67,n*length/7),Vector3(0.07,0.9,0.08),Color("374353"))
	for end in [a,b]:
		var lock := _box(_ground, end+Vector3.UP*0.52, Vector3(link.width/Q,1.04,0.14), Color("f75421"))
		lock.basis = Basis(right, Vector3.UP, right.cross(Vector3.UP))
		_locks[lock] = link.gate

func present(snapshot: Dictionary, _events: Array, quality: String) -> Dictionary:
	var p: Dictionary = snapshot.player
	var pos := Vector3(p.x,p.y,p.z) / Q
	var floor_normal := Vector3.UP
	if _ramps.has(p.get("surface","")):
		floor_normal = _ramps[p.surface].basis.y
	_actor.pose(pos, floor_normal, snapshot.tick)
	_camera.position = pos + Vector3(7,25,14)
	_camera.look_at(pos)
	var nearest := INF
	var index := -1
	var count := 0
	var locks := 0
	for i in _world.recipe.surfaces.size():
		var surface: Dictionary = _world.recipe.surfaces[i]
		var distance := pos.distance_squared_to(Vector3(surface.x,surface.y,surface.z)/Q)
		if distance < nearest:
			nearest = distance
			index = i
	var cutaways := 0
	for node in _solids:
		node.visible = _solids[node] == "" or _solids[node] not in snapshot.gates
		count += int(node.visible)
		if node.visible:
			var shape: Vector3 = node.mesh.size
			var root_y: float = node.get_meta("ground")
			var bounds := AABB(Vector3(node.position.x-shape.x/2,root_y,node.position.z-shape.z/2),shape)
			var cut := bounds.grow(0.21).intersects_segment(pos+Vector3.UP*0.12, _camera.position) != null
			cutaways += int(cut)
			node.scale.y = 0.038 if cut else 1.0
			node.position.y = root_y + shape.y * node.scale.y * 0.5
	for node in _locks:
		node.visible = _locks[node] not in snapshot.gates
		locks += int(node.visible)
	var midpoints := {}
	for id in _ramps:
		var deck: MeshInstance3D = _ramps[id]
		midpoints[id] = deck.position + deck.basis.y * deck.mesh.size.y * 0.5
	var report: Dictionary = _stream.update(_ground, pos, quality == "high", 1.0 if index == 4 else 0.21)
	var hub: Dictionary = _world.recipe.surfaces[index]
	report["atmosphere"] = _weather.set_district(index, Vector3(hub.x,hub.y,hub.z)/Q, quality == "high")
	report["cutaways"] = cutaways
	report.merge({"district":_world.recipe.districts[index].name, "solids":count, "locks":locks,
		"surface_count":_pads.size(), "link_count":_ramps.size(), "feet":_actor.position,
		"cell":Stream.cell(p.x,p.z), "digest":_world.recipeDigest, "ramp_centers":midpoints, "quality":quality})
	return report

func _exit_tree():
	_stream.finish()
