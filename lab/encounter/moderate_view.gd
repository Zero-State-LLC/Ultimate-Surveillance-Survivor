extends Node3D
## U-13. Floating Court scales. The composition root owns ground position and heading.
var court := Node3D.new()
var beam := Node3D.new()
var pans: Array[Node3D] = []
var rays: Array[Node3D] = []
var shutters: Array[Node3D] = []
var gold := _metal(Color("d29a37"))
var enamel := _metal(Color("26323f"))
var ivory := _metal(Color("cfc5ae"))
var signal_light := StandardMaterial3D.new()

func _init():
	signal_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(court)
	court.add_child(beam)
	# Double lintel and a cut jewel at the fulcrum.
	_bar(beam,Vector3.ZERO,Vector3(2.64,0.21,0.2),enamel)
	_bar(beam,Vector3(0,0.1,0),Vector3(2.8,0.065,0.25),gold)
	_bar(court,Vector3.ZERO,Vector3(0.88,0.88,0.5),gold).rotation.z = PI/4
	_bar(court,Vector3(0,0,0.12),Vector3(0.76,0.76,0.4),enamel).rotation.z = PI/4
	_bar(court,Vector3(0,0,0.33),Vector3(0.44,0.44,0.19),signal_light).rotation.z = PI/4
	for side in [-1,1]:
		# Gilded pans hang level even when the policy tips the beam.
		var pan := Node3D.new()
		beam.add_child(pan)
		pans.append(pan)
		pan.position.x = side*1.23
		_bar(pan,Vector3.ZERO,Vector3.ONE*0.24,gold).rotation.z = PI/4
		for edge in [-1,1]:
			_bar(pan,Vector3(edge*0.18,-0.36,0),Vector3(0.045,0.8,0.045),ivory).rotation.z = edge*0.46
		_bowl(pan,-0.73,0.08,0.44,0.44,signal_light)
		_bowl(pan,-0.86,0.18,0.44,0.18,gold)
		_bowl(pan,-1.01,0.12,0.18,0,enamel)
		var plate := _bar(court,Vector3.ZERO,Vector3(0.18,0.76,0.16),ivory)
		shutters.append(plate)
		for i in 3:
			var ray := Node3D.new()
			court.add_child(ray)
			ray.rotation.z = side*(0.17+0.34*i)
			rays.append(ray)
			_bar(ray,Vector3(0,0.6,-0.17),Vector3(0.16,0.8,0.12),gold)
			_bar(ray,Vector3(0,1.02,-0.17),Vector3.ONE*0.17,signal_light).rotation.z = PI/4

func _metal(tint: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.metallic = 0.08
	paint.roughness = 0.64
	return paint

func _part(parent: Node3D, at: Vector3, shape: PrimitiveMesh, paint: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	shape.material = paint
	part.mesh = shape
	part.position = at
	parent.add_child(part)
	return part

func _bar(parent: Node3D, at: Vector3, dimensions: Vector3, paint: StandardMaterial3D) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	return _part(parent,at,box,paint)

func _bowl(parent: Node3D, y: float, height: float, top: float, bottom: float, paint: StandardMaterial3D):
	var dish := CylinderMesh.new()
	dish.radial_segments = 10
	dish.height = height
	dish.top_radius = top
	dish.bottom_radius = bottom
	_part(parent,Vector3(0,y,0),dish,paint)

func present(state: Dictionary, reduced: bool):
	var boss: Dictionary = state.moderate
	var changing: bool = state.tick < boss.transitionUntil
	var exposed: bool = state.tick >= boss.vulnerableFrom and state.tick < boss.vulnerableUntil
	var time: float = 0.0 if reduced else state.tick/60.0
	# Keep the crossbar broadside to the district camera when tracking the player.
	court.rotation = Vector3(-0.62,atan2(7,14)-rotation.y,0)
	court.position.y = 1.45 + 0.075*sin(time*2.2)
	var bias: float = {"safety":-0.23,"liberties":0.23,"":0.0}[boss.policy]
	beam.rotation.z = 0.0 if changing else bias + 0.055*sin(time*2.8)
	signal_light.albedo_color = Color("ffb648") if changing else (Color("39c8d8") if exposed else Color("ef4b47"))
	for i in rays.size():
		rays[i].visible = i%3 < boss.phase
	for i in pans.size():
		pans[i].rotation.z = -beam.rotation.z
		var side := i*2-1
		shutters[i].position = Vector3(side*(0.1 if changing else (0.6 if exposed else 0.35)),0,0.44)
		shutters[i].rotation.z = side*(0.7 if exposed else 0.0)
