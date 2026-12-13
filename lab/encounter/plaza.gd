extends Node3D
## #24 U-15. Original procedural paving in local metres on the 001 district pads.
const BRASS := Color("b29465")
const BRONZE := Color("856b50")
const SLATE := Color("494153")
var _batch := SurfaceTool.new()
var _angle := 0.0

func install(recipe: Dictionary):
	var court: Dictionary = recipe.surfaces[5]
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mosaic()
	_finish(court,0.03,0.84)
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_seal()
	_finish(court,0.54,0.42)
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crossing()
	_finish(recipe.surfaces[4],0.30,0.60)

func _finish(pad: Dictionary,metal: float,roughness: float):
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = metal
	material.roughness = roughness
	_batch.set_material(material)
	var ground := MeshInstance3D.new()
	ground.mesh = _batch.commit()
	ground.position = Vector3(pad.x,pad.y,pad.z)/256.0
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	_batch.clear()

func _quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,tint: Color,h: float):
	_batch.set_normal(Vector3.UP)
	_batch.set_color(tint.srgb_to_linear())
	for point: Vector2 in [a,b,c,c,d,a]:
		var p := point.rotated(_angle)
		_batch.add_vertex(Vector3(p.x,h,p.y))

func _rect(x: float,z: float,w: float,d: float,tint: Color,h: float):
	var half := Vector2(w,d)*0.5
	var corner := Vector2(x,z)-half
	_quad(corner,corner+Vector2(w,0),corner+half*2,corner+Vector2(0,d),tint,h)

func _band(inner: float,outer: float,tint: Color,h: float):
	var a := Vector2.RIGHT
	for i in 96:
		var b := Vector2.from_angle((i+1)*TAU/96)
		_quad(a*inner,a*outer,b*outer,b*inner,tint,h)
		a = b

func _mosaic():
	# A bed of dark grout hides the existing cross beneath the stonework.
	_rect(0,0,11.44,11.44,Color("3d3743"),0.005)
	_band(0.01,2.13,SLATE,0.010)
	var stone := [Color("6d6262"),Color("625962"),Color("554f5a"),Color("746969")]
	for ring in 4:
		var radius := 2.24+ring*0.79
		var tiles := 24+ring*8
		for i in tiles:
			var start := (i+0.5*(ring%2))*TAU/tiles
			var a := Vector2.from_angle(start+0.017/radius)
			var b := Vector2.from_angle(start+TAU/tiles-0.017/radius)
			var tint: Color = stone[(i+ring*2)%4]
			_quad(a*radius,a*(radius+0.75),b*(radius+0.75),b*radius,tint,0.010)

func _seal():
	_band(2.09,2.19,BRASS,0.015)
	_band(5.42,5.49,BRONZE,0.015)
	# Portico stamp. A stepped foundation, fluted pillars and inset pediment.
	for step in 2:
		_rect(0,0.88+step*0.18,2.42+step*0.32,0.12,BRASS,0.015)
	for col in 4:
		var x := (col-1.5)*0.64
		_rect(x,0.14,0.26,1.18,BRONZE,0.015)
		_rect(x-0.06,0.14,0.08,1.18,BRASS,0.020)
	_rect(0,-0.6,2.76,0.16,BRASS,0.015)
	var crown := Vector2(0,-1.53)
	var left := Vector2(-1.37,-0.93)
	var right := Vector2(1.37,-0.93)
	var lip := Vector2.DOWN*0.17
	_quad(left,crown,crown+lip,left+lip,BRASS,0.015)
	_quad(crown,right,right+lip,crown+lip,BRASS,0.015)
	for i in 4:
		_angle = i*PI/2
		for j in 3:
			_rect(4.36-j*0.155,5.29-j*0.31,2.12-j*0.31,0.09,BRONZE,0.015)
			_rect(5.38-j*0.31,4.27-j*0.155,0.09,1.93-j*0.31,BRONZE,0.015)
	# Match the two ramp mouths and preserve the seam at 23.81 m.
	_angle = 0
	for side in [-1,1]:
		for edge in [-1,1]:
			_rect(side*15,1.59*edge,16.6,0.09,BRONZE,0.010)
			for key in 8:
				_rect(side*(8.3+2*key),1.40*edge,0.53,0.20,BRASS,0.010)

func _crossing():
	# Recessed distribution vault, paired ducts and riveted service panels.
	_rect(0,0,5.8,5.8,Color("232c39"),0.005)
	for row in [-1,0,1]:
		for col in [-1,0,1]:
			_panel(1.89*col,1.89*row)
	for i in 4:
		_angle = i*PI/2
		# A narrow grate between the ducts. Keep the diode tracks at 3.90 and 4.34 m.
		_rect(0,3.31,3.56,0.46,Color("2d3643"),0.005)
		for bar in 14:
			_rect((bar-6.5)*0.24,3.31,0.12,0.43,Color("536471"),0.010)
		for side in [-1,1]:
			var x: float = side*2.31
			_rect(x,13.25,0.86,20.5,Color("202b39"),0.005)
			for pipe in [-1,1]:
				var axis: float = x+pipe*0.19
				_rect(axis,13.25,0.28,20.5,Color("4a5d6d"),0.010)
				_rect(axis-0.05,13.25,0.07,20.5,Color("718190"),0.014)
			for clamp in 10:
				var z := 4.0+2*clamp
				_rect(x,z,0.95,0.30,Color("353d4b"),0.018)
				_rect(x,z,0.92,0.13,Color("847260"),0.022)
	_angle = 0
	for side in [-1,1]:
		for row in 3:
			for col in [-1,1]:
				_panel(side*(19+1.89*row),col*0.945)

func _panel(x: float,z: float):
	_rect(x,z,1.82,1.82,Color("455466"),0.009)
	_rect(x,z,1.43,1.43,Color("354253"),0.013)
	for i in 6:
		_rect(x,z+(i-2.5)*0.22,1.26,0.11,Color("4a5968"),0.018)
	for a in [-1,1]:
		for b in [-1,1]:
			_rect(x+a*0.79,z+b*0.79,0.093,0.093,Color("88929a"),0.013)
