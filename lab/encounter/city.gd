extends Node3D
## Encounter copy of the frozen district presenter (lab/districts/city.gd).
## CivicRelay keeps the frozen file; scripts/verify_encounter.py stages this one
## in its place. Same members, report and pixels, cheaper to draw:
## - ramp decks, kerbs, rails, light strips and posts are one MultiMesh per
##   128 m cell with per-instance colour, instead of about 21 nodes per ramp;
##   each deck keeps an anchor node with the frozen transform and size;
## - each cover solid whose own box is drawn carries an occluder that follows
##   its cutaway, gate and dressing;
## - frontage residency (residency.gd) keeps far stand-ins, fades street detail
##   and owns frontage occluders, which leave the sightline before each draw.
## Pads, locks and solids stay single nodes: the atmosphere paves each pad,
## gates hide each lock and the sightline cutaway scales each solid.
const World := preload("res://sdk_city.gd")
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
var _links := {}
var _shelters := {}
var _paint := StandardMaterial3D.new()
var _unit := BoxMesh.new()

func _init():
	_paint.vertex_color_use_as_albedo = true

func _enter_tree():
	if not RenderingServer.frame_pre_draw.is_connected(_pre_draw):
		RenderingServer.frame_pre_draw.connect(_pre_draw)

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
	_links.clear()
	_shelters.clear()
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
	_weather.pave(_pads,admitted.recipe)
	for link in admitted.recipe.links:
		_add_ramp(link)
	for key in _links:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = _unit
		batch.instance_count = _links[key].size() >> 4
		batch.buffer = _links[key]
		var node := MultiMeshInstance3D.new()
		node.name = "Links_%d_%d" % [key.x,key.y]
		node.multimesh = batch
		node.material_override = _paint
		_ground.add_child(node)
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
		var shape := BoxOccluder3D.new()
		shape.size = ((hi-lo) - Vector3.ONE*0.1).max(Vector3.ONE*0.01)
		var shelter := OccluderInstance3D.new()
		shelter.occluder = shape
		box.add_child(shelter)
		_shelters[box] = shelter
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

# One box of a ramp, in the deck's frame, appended to its cell's batch.
func _piece(key: Vector2i, deck: Transform3D, at: Vector3, size: Vector3, tint: Color):
	var t := deck * Transform3D(Basis.from_scale(size), at)
	var c := tint.srgb_to_linear()
	if not _links.has(key):
		_links[key] = PackedFloat32Array()
	_links[key].append_array(PackedFloat32Array([t.basis.x.x,t.basis.y.x,t.basis.z.x,t.origin.x,
		t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y, t.basis.x.z,t.basis.y.z,t.basis.z.z,t.origin.z,
		c.r,c.g,c.b,c.a]))

func _add_ramp(link: Dictionary):
	var a := Vector3(link.a[0], link.a[1], link.a[2]) / Q
	var b := Vector3(link.b[0], link.b[1], link.b[2]) / Q
	var along := (b-a).normalized()
	var right := Vector3.UP.cross(along).normalized()
	var normal := along.cross(right)
	var top := (a+b)*0.5
	var deck := Node3D.new()
	deck.position = top-normal*0.25
	deck.basis = Basis(right,normal,along)
	deck.set_meta("size",Vector3(link.width/Q,0.5,a.distance_to(b)))
	_ground.add_child(deck)
	_ramps[link.id] = deck
	var key := Stream.cell(int((link.a[0]+link.b[0])/2),int((link.a[2]+link.b[2])/2))
	var frame := deck.transform
	_piece(key,frame,Vector3.ZERO,deck.get_meta("size"),Color("646a70"))
	for sign_x: int in [-1,1]:
		var length := a.distance_to(b)
		var lip: float = sign_x * (link.width/Q*0.5 + 0.07)
		_piece(key,frame,Vector3(lip,0.27,0),Vector3(0.14,0.16,length),Color("1d303e"))
		_piece(key,frame,Vector3(lip,1.13,0),Vector3(0.10,0.098,length),Color("fec156"))
		_piece(key,frame,Vector3(lip*0.82,0.255,0),Vector3(0.10,0.01,length),Color("fff4dc"))
		for n in range(-3,4):
			_piece(key,frame,Vector3(lip,0.67,n*length/7),Vector3(0.07,0.9,0.08),Color("374353"))
	for end in [a,b]:
		var lock := _box(_ground, end+Vector3.UP*0.52, Vector3(link.width/Q,1.04,0.14), Color("f75421"))
		lock.basis = Basis(right, Vector3.UP, right.cross(Vector3.UP))
		_locks[lock] = link.gate

func present(snapshot: Dictionary, _events: Array, quality: String, view:=Vector3(7,25,14)) -> Dictionary:
	var p: Dictionary = snapshot.player
	var pos := Vector3(p.x,p.y,p.z) / Q
	var floor_normal := Vector3.UP
	if _ramps.has(p.get("surface","")):
		floor_normal = _ramps[p.surface].basis.y
	_actor.pose(pos, floor_normal, snapshot.tick)
	if snapshot.has("pulse"):
		_weather.clear_span(snapshot.pulse.get("enemies",[]),p.get("surface",""))
	_camera.position = pos + view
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
			var height:=0.038 if cut else 1.0
			var center:=root_y+shape.y*height*0.5
			if not is_equal_approx(node.scale.y,height):node.scale.y=height
			if node.position.y!=center:node.position.y=center
	for node in _locks:
		node.visible = _locks[node] not in snapshot.gates
		locks += int(node.visible)
	var midpoints := {}
	for id in _ramps:
		var deck: Node3D = _ramps[id]
		midpoints[id] = deck.position + deck.basis.y * deck.get_meta("size").y * 0.5
	var report: Dictionary = _stream.update(_ground, pos, quality == "high", 1.0 if index == 4 else 0.21)
	var hub: Dictionary = _world.recipe.surfaces[index]
	report["atmosphere"] = _weather.set_district(index, Vector3(hub.x,hub.y,hub.z)/Q, quality == "high")
	report["cutaways"] = cutaways
	report.merge({"district":_world.recipe.districts[index].name, "solids":count, "locks":locks,
		"surface_count":_pads.size(), "link_count":_ramps.size(), "feet":_actor.position,
		"cell":Stream.cell(p.x,p.z), "digest":_world.recipeDigest, "ramp_centers":midpoints, "quality":quality})
	return report

# Occluders follow what is drawn at draw time, after any caller re-aimed the
# camera: a solid's own box can be hidden by dressing (layers 0) or a gate, and
# frontage occluders leave the courier's sightline.
func occlude() -> int:
	if not _ground or not _actor or not is_inside_tree():
		return 0
	var live := 0
	for box: MeshInstance3D in _shelters:
		var shelter: OccluderInstance3D = _shelters[box]
		shelter.visible = box.layers != 0
		live += int(shelter.is_visible_in_tree())
	# The eye that draws this frame: the viewport's camera, else the presenter's.
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null:
		eye = _camera
	return live + _stream.sightline(_actor.global_position, eye.global_position)

func _pre_draw():
	occlude()

func _exit_tree():
	if RenderingServer.frame_pre_draw.is_connected(_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_pre_draw)
	_stream.finish()
