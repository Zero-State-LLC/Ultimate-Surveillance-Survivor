extends Node3D
## #24 U-15. Original Transit Cut west terminal, local metres on surface 22.
const IRON := Color("293446")
const STEEL := Color("859399")
const BONE := Color("e8debf")
const SEA := Color("237a79")
const LAMP := Color("ffcf81")
const LINE_X := -32.6
var _car: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _batch := SurfaceTool.new()
var _cube := BoxMesh.new().get_mesh_arrays()

func install(recipe: Dictionary):
	var pad: Dictionary = recipe.surfaces[1]
	position = Vector3(pad.x,pad.y,pad.z)/256.0
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		for track in [-2.18,2.18]:
			_crossing(side*8.85,track)
	_finish(0.82,0.08,false)

	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_terminal()
	_finish(0.72,0.21,true)
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shuttle()
	_car = _finish(0.36,0.32,true)
	for side in [-1,1]:
		_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(0,0,-side*1.14,0.14,0.18,2.28,BONE)
		for band in 4:
			_box(0,0,-side*(0.34+band*0.53),0.15,0.19,0.23,SEA)
		var arm := _finish(0.49,0.2,true)
		arm.position = Vector3(-26.18,1.45,side*2.42)
		_arms.append(arm)
	_pose(0)

func present(state: Dictionary,reduced: bool):
	var p: Dictionary = state.player
	visible = Vector2(p.x,p.z).distance_to(Vector2(position.x,position.z)*256.0) < 80*256
	if visible:
		_pose(0 if reduced else state.tick)

func _pose(tick: int):
	# A slow reversible shuttle with both arms lowered before entering the apron.
	var z := -17.0*cos(TAU*(tick%960)/960.0)
	_car.position = Vector3(LINE_X,0,z)
	var lift := smoothstep(6.5,12.0,absf(z))*1.29
	_arms[0].rotation.x = -lift
	_arms[1].rotation.x = lift

func _finish(roughness: float,metallic: float,shadow: bool) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = roughness
	paint.metallic = metallic
	_batch.set_material(paint)
	var model := MeshInstance3D.new()
	model.mesh = _batch.commit()
	model.visibility_range_end = 78
	if not shadow:
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	_batch.clear()
	return model

func _inlay(x: float,z: float,w: float,d: float,h: float,color: Color):
	_batch.set_normal(Vector3.UP)
	_batch.set_color(color.srgb_to_linear())
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
		_batch.add_vertex(Vector3(x+w*(corner.x-0.5),h,z+d*(corner.y-0.5)))

func _crossing(x: float,z: float):
	# Replaceable rubber deck panels inside the shader's 1.64 m gauge.
	_inlay(x,z,2.3,1.34,0.005,IRON)
	for i in [-1,0,1]:
		var dx: float = x+i*0.75
		_inlay(dx,z,0.71,1.29,0.009,Color("59575a"))
		for edge in [-1,1]:
			_inlay(dx,z+edge*0.55,0.49,0.071,0.014,STEEL)
	for stripe in [-1,0,1]:
		_inlay(x,z+stripe*0.34,2.26,0.16,0.018,Color("b8b29f"))

func _box(x: float,y: float,z: float,w: float,h: float,d: float,tint: Color):
	var center := Vector3(x,y,z)
	var size := Vector3(w,h,d)
	_batch.set_color(tint.srgb_to_linear())
	for i in _cube[Mesh.ARRAY_INDEX]:
		_batch.set_normal(_cube[Mesh.ARRAY_NORMAL][i])
		_batch.add_vertex(center+size*_cube[Mesh.ARRAY_VERTEX][i])

func _terminal():
	# The west wall has no link. Fill the gap between the two platform ends.
	_box(-27.38,-0.34,0,6.74,0.68,6.98,Color("706861"))
	_box(LINE_X,-0.49,0,3.72,0.82,48,Color("514a49"))
	for tie in 60:
		_box(LINE_X,-0.04,tie*0.8-23.6,2.54,0.08,0.28,Color("806450"))
	for side in [-1,1]:
		_box(LINE_X+side*0.82,0.06,0,0.12,0.12,48,STEEL)
		_box(LINE_X,0.39,side*23.3,2.54,0.78,0.45,IRON)
		_box(LINE_X,0.81,side*23.3,2.56,0.08,0.46,BONE)
		var z: float = side*2.42
		_box(-26.4,0.98,z,0.19,1.96,0.19,IRON)
		_box(-26.4,1.44,z,0.36,0.42,0.38,SEA)
		_box(-26.4,2.07,z,0.44,0.38,0.44,IRON)
		_box(-26.4,2.06,z,0.46,0.16,0.46,LAMP)
		_box(-26.4,2.31,z,0.57,0.10,0.57,STEEL)
		for slab in 8:
			_box(-24.4-slab*0.8,0.008,z*0.56,0.73,0.016,0.19,Color("d1a65a"))

func _shuttle():
	# Electric yard car. Two bogies, low floor doors and a louvered roof pod.
	_box(0,0.63,0,2.12,0.35,9.72,IRON)
	_box(0,1.79,0,2.54,2.24,9.98,BONE)
	_box(0,1.98,0,2.57,1.16,10.03,SEA)
	_box(0,0.99,0,2.56,0.21,10.02,Color("b44c3a"))
	_box(0,2.97,0,2.64,0.18,10.06,IRON)
	_box(0,3.12,0,2.39,0.15,9.65,Color("9fa9a5"))
	_box(0,3.32,0,1.73,0.26,3.86,STEEL)
	for slat in 12:
		_box(0,3.46,slat*0.29-1.6,1.48,0.04,0.13,IRON)
	for end in [-1,1]:
		_box(0,0.34,end*3.08,1.92,0.44,1.76,IRON)
		_box(0,1.99,end*5.03,2.08,0.92,0.067,IRON)
		_box(0,2.7,end*5.02,1.18,0.16,0.078,LAMP)
		for side in [-1,1]:
			_box(side*0.89,1.17,end*5.02,0.27,0.17,0.08,LAMP)
			_box(side*1.29,1.72,end*3.33,0.08,2.10,1.31,SEA)
			_box(side*1.34,1.72,end*3.33,0.04,2.10,0.072,IRON)
			for leaf in [-1,1]:
				_box(side*1.34,1.96,end*3.33+leaf*0.32,0.04,1.11,0.48,IRON)
	for side in [-1,1]:
		for bay in [-2,-1,0,1,2]:
			_box(side*1.29,1.99,bay,0.045,0.96,0.93,IRON)
			_box(side*1.32,2.01,bay,0.025,0.77,0.78,LAMP if bay==side else Color("34536b"))
			_box(side*1.34,2.26,bay,0.022,0.058,0.8,STEEL)
