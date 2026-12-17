extends Node3D
## U-12. Original civic bell. The shell places this root at the actor's ground point.
var bell := Node3D.new()
var bands: Array[Node3D] = []
var light := StandardMaterial3D.new()

func _init():
	add_child(bell)
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var enamel := _metal(Color("6e2a2c"))
	var brass := _metal(Color("a68449"))
	var ink := _metal(Color("26323f"))
	# Flared skirt, luminous clapper, broad lens and stepped crown.
	_section(0.69,0.42,0.20,0.20,light)
	_section(0.86,0.13,0.79,0.87,brass)
	_section(1.07,0.30,0.56,0.79,enamel)
	_section(1.42,0.40,0.51,0.56,ink)
	_section(1.42,0.11,0.55,0.56,light)
	_section(1.72,0.20,0.38,0.53,enamel)
	_section(1.88,0.12,0.22,0.38,brass)
	_section(1.99,0.11,0.14,0.14,light)
	for i in 3:
		var orbit := Node3D.new()
		bands.append(orbit)
		bell.add_child(orbit)
		orbit.position.y = 1.32
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.98 + i*0.09
		hoop.outer_radius = hoop.inner_radius + 0.075
		hoop.rings = 40
		hoop.ring_segments = 6
		_part(orbit,hoop,brass)
		var seal := BoxMesh.new()
		seal.size = Vector3(0.19,0.19,0.19)
		_part(orbit,seal,light).position.x = hoop.inner_radius + 0.04

func _metal(tint: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = tint
	finish.metallic = 0.08
	finish.roughness = 0.64
	return finish

func _part(parent: Node3D, shape: PrimitiveMesh, finish: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	shape.material = finish
	part.mesh = shape
	parent.add_child(part)
	return part

func _section(y: float, height: float, top: float, bottom: float, finish: StandardMaterial3D):
	var shell := CylinderMesh.new()
	shell.radial_segments = 12
	shell.height = height
	shell.top_radius = top
	shell.bottom_radius = bottom
	_part(bell,shell,finish).position.y = y

func present(state: Dictionary, reduced: bool):
	var boss: Dictionary = state.daemon
	var time: float = 0.0 if reduced else state.tick/60.0
	bell.position.y = sin(time*2.5)*0.09
	var changing: bool = state.tick < boss.transitionUntil
	var exposed: bool = state.tick < boss.vulnerableUntil
	light.albedo_color = Color("ffb648") if changing else (Color("39c8d8") if exposed else Color("ef4b47"))
	for i in bands.size():
		var band := bands[i]
		band.visible = i < boss.phase
		var tilt := 0.0 if changing else 0.46 + i*0.17
		band.rotation = Vector3(tilt,i*TAU/3 + time*(1.1 if i%2 == 0 else -1.4),0)
		band.position.y = 0.64 + i*0.12 if exposed else (1.05 + i*0.23 if changing else 1.32)
