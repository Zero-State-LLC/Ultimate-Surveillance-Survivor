extends Node3D
## #24 U-15 A04/A14/A16. Original Phoenix Steps ferry apron, drawn in local metres.
const ENAMEL := Color("213743")
const IRON := Color("30353c")
const BRASS := Color("bc915b")
const PATINA := Color("438482")
const BONE := Color("dbc59a")
var _batch := SurfaceTool.new()

func install(recipe: Dictionary):
	for slot in recipe.slots:
		if slot.kind == "phoenixSteps":
			position = Vector3(slot.x,slot.y,slot.z)/256.0
			_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			_apron()
			_finish(0.08,0.68)
			_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			_marquetry()
			_finish(0.45,0.42)
			return

func present(state: Dictionary,_reduced: bool):
	var player: Dictionary = state.player
	visible = Vector2(player.x,player.z).distance_to(Vector2(position.x,position.z)*256.0) < 80*256

func _finish(metal: float,rough: float):
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = metal
	material.roughness = rough
	_batch.set_material(material)
	var panel := MeshInstance3D.new()
	panel.mesh = _batch.commit()
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
	_batch.clear()

func _quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,color: Color,h: float):
	_batch.set_normal(Vector3.UP)
	_batch.set_color(color.srgb_to_linear())
	for p: Vector2 in [a,b,c,c,d,a]:
		_batch.add_vertex(Vector3(p.x,h,p.y))

func _rect(x: float,z: float,w: float,d: float,color: Color,h: float):
	var corner := Vector2(x-w*0.5,z-d*0.5)
	_quad(corner,corner+Vector2(w,0),corner+Vector2(w,d),corner+Vector2(0,d),color,h)

func _apron():
	# Clipped corners leave the original plank deck visible on both sides.
	_rect(0,0,10.4,5.4,ENAMEL,0.005)
	for s: int in [-1,1]:
		_quad(Vector2(-5.2*s,2.7*s),Vector2(5.2*s,2.7*s),
			Vector2(2.7*s,5.2*s),Vector2(-2.7*s,5.2*s),ENAMEL,0.005)
		# Recessed tread plates, clear of the gate at -22 m and the relay at +6 m.
		for i in 5:
			var x := s*(6.85+i*3.0)
			_rect(x,0,2.95,3.74,IRON,0.005)
			for board in 7:
				_rect(x+(board-3)*0.41,0,0.38,3.22,
					Color("735749") if (board+i)%3 else Color("876952"),0.010)
			for side: int in [-1,1]:
				_rect(x,side*1.67,2.84,0.085,BRASS,0.010)
				for end: int in [-1,1]:
					_rect(x+end*1.21,side*1.37,0.11,0.11,BONE,0.015)

func _marquetry():
	# Spun brass trim with oxidized inserts and paired corner fasteners.
	var corners := [Vector2(-2.7,-5.2),Vector2(2.7,-5.2),Vector2(5.2,-2.7),Vector2(5.2,2.7),
		Vector2(2.7,5.2),Vector2(-2.7,5.2),Vector2(-5.2,2.7),Vector2(-5.2,-2.7)]
	for i in 8:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i+1)%8]
		_quad(a,b,b*0.972,a*0.972,BRASS,0.010)
		_quad(a*0.954,b*0.954,b*0.895,a*0.895,PATINA,0.010)
		for t in [0.07,0.93]:
			var stud := a.lerp(b,t)*0.924
			_rect(stud.x,stud.y,0.13,0.13,BONE,0.015)
	# A sunrise and three ribbons of tide, inside the extraction outline.
	for i in 20:
		var a := Vector2.from_angle(PI+i*PI/20)
		var b := Vector2.from_angle(PI+(i+1)*PI/20)
		_quad(a*0.065,a*1.02,b*1.02,b*0.065,Color("ce744b"),0.010)
		if i%2 == 0:
			_quad(a*1.15,a*1.46,b*1.46,b*1.15,BRASS,0.010)
	for row in 3:
		var width := 1.52-row*0.26
		for i in 32:
			var x := width*(i/16.0-1)
			var y := x+width/16
			var base := 0.23+row*0.34
			var a := Vector2(x,base+0.085*sin(x*5))
			var b := Vector2(y,base+0.085*sin(y*5))
			var lip := Vector2.DOWN*0.14
			_quad(a,b,b+lip,a+lip,BONE if row==0 else PATINA,0.010)
	# Paired banks of swept feathers outside the clear two-metre hold zone.
	for side: int in [-1,1]:
		for i in 5:
			var z := i*0.71-1.65
			var inner := Vector2(side*(2.31+0.065*i),z)
			var tip := Vector2(side*(4.36-0.065*i),z-0.94)
			var root := inner+Vector2.DOWN*0.53
			var edge := tip+Vector2(-side*0.19,0.54)
			var color := BRASS if i%2==0 else Color("976b49")
			if side > 0:
				_quad(inner,tip,edge,root,color,0.010)
			else:
				_quad(tip,inner,root,edge,color,0.010)
		for tick in 17:
			var long_mark := tick%4 == 0
			_rect((tick-8)*0.29,side*4.18,0.105,0.57 if long_mark else 0.25,
				BONE if long_mark else BRASS,0.010)
