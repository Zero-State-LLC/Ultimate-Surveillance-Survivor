extends Node3D
## Residential Wedge. Local metres match pavement.gdshader on surface 21.
var _batch := SurfaceTool.new()
var _turn := Basis.IDENTITY

func install(recipe: Dictionary):
	var pad: Dictionary = recipe.surfaces[0]
	position = Vector3(pad.x,pad.y,pad.z) / 256.0
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 4:
		_turn = Basis(Vector3.UP,side * PI/2)
		for edge in [-1.0,1.0]:
			_crossing(edge)
			_drain(edge * 10.2)
			# Recess the apron under the shop windows and lamp posts.
			_rect(edge*13.5,28,21,8,Color("434853"),-0.06)
			for tile in 10:
				_rect(edge*(4+tile*2),24.37,1.95,0.74,Color("797776"),-0.04)
		if side >= 2:
			# West and north terminate at the seawall. Leave both ramp mouths clear.
			_rect(0,26,6,4,Color("303c48"),-0.12)
			for bar in 17:
				_rect((bar-8)*0.35,26,0.13,4,Color("596471"),-0.08)
		if side % 2 == 1:
			_bus_lane()
	_turn = Basis.IDENTITY
	_repair()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.94
	_batch.set_material(material)
	var ground := MeshInstance3D.new()
	ground.mesh = _batch.commit()
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	_batch.clear()

func _rect(x: float,z: float,w: float,d: float,color: Color,h := 0.006):
	_batch.set_normal(Vector3.UP)
	_batch.set_color(color.srgb_to_linear())
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
		_batch.add_vertex(_turn * Vector3(x+w*(corner.x-0.5),h,z+d*(corner.y-0.5)))

func _crossing(edge: float):
	# The zebra stripes end at 5.70 and 8.00 m. Keep the existing curb exposed.
	var x := 6.85 * edge
	_rect(x,5.67,2.32,0.72,Color("716758"))
	for slab in [-1,0,1]:
		var center: float = x+slab*0.76
		_rect(center,5.67,0.72,0.64,Color("c9924b"),0.010)
		for row in 3:
			for col in 4:
				_rect(center+(col-1.5)*0.17,5.67+(row-1)*0.19,0.095,0.10,Color("f3c376"),0.015)

func _drain(x: float):
	_rect(x,4.49,1.24,0.81,Color("41434a"))
	_rect(x,4.49,1.08,0.69,Color("242a31"),0.010)
	for bar in 8:
		_rect(x+(bar-3.5)*0.13,4.49,0.064,0.68,Color("68717a"),0.014)

func _bus_lane():
	# Incoming curbside transit stencil. Each approach reads in its travel direction.
	var ink := Color("c9c6b4")
	_rect(1.61,12.35,2.65,5.8,Color("7b5750"))
	for line in [-1,1]:
		_rect(1.61,12.35+line*2.68,2.41,0.06,ink,0.010)
	var rows := ["110 101 111","101 101 100","110 101 111","101 101 001","110 111 111"]
	for row in rows.size():
		for col in rows[row].length():
			if rows[row][col] == "1":
				_rect(1.61+(col-5)*0.19,12.35+(row-2)*0.69,0.19,0.69,ink,0.012)
	for mark in 5:
		_rect(1.61,16.4+mark*1.45,2.65,1.28,Color("705553"))

func _repair():
	# Patched utility trench and an offset cast iron access hatch.
	_rect(-2.8,1.37,1.45,6.1,Color("464f5b"))
	_rect(-2.76,1.4,1.28,5.93,Color("505966"),0.009)
	_rect(-2.82,2.3,1.14,1.16,Color("343b43"),0.012)
	_rect(-2.82,2.3,1.00,1.02,Color("616871"),0.015)
	for slot in 5:
		_rect(-2.82,1.94+slot*0.18,0.78,0.075,Color("40474f"),0.019)
	for edge in [-1,1]:
		_rect(-2.80+edge*0.81,3.83,0.10,0.42,Color("be8d62"))
