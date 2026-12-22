extends Node3D
## #24 U-15. Original procedural paving in local metres on the 001 district pads.
const BRASS := Color("b29465")
const BRONZE := Color("856b50")
const SLATE := Color("494153")
var _batch := SurfaceTool.new()
var _angle := 0.0
const Streets := preload("res://sdk_streets.gd")

func install(recipe: Dictionary):
	var court: Dictionary = recipe.surfaces[5]
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mosaic(recipe.has("strips"))
	_finish(court,0.03,0.84)
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_seal(Streets.landings(recipe,court))
	_finish(court,0.54,0.42)
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crossing(Streets.landings(recipe,recipe.surfaces[4]),recipe.has("strips"))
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

func _mosaic(civic: bool):
	# A bed of dark grout hides the existing cross beneath the stonework.
	_rect(0,0,11.44,11.44,Color("3d3743"),0.005)
	_band(0.01,2.13,SLATE,0.010)
	if civic:
		# Low relief inlaid in the four corners of the arena, away
		# from the charge path. Each step has a lit and a shaded edge.
		for i in 4:
			_angle = i*PI/2
			for tier in 3:
				var lip := 6.03+tier*0.491
				var width := 3.18-0.656*tier
				for side in 2:
					var at := Vector2(4.011,lip) if side==0 else Vector2(lip,4.011)
					var size := Vector2(width,0.46) if side==0 else Vector2(0.46,width)
					_rect(at.x,at.y,size.x,size.y,Color("332e36"),0.006)
					_rect(at.x-0.059,at.y-0.054,size.x-0.09,size.y-0.078,Color("776968"),0.009)
					_rect(at.x-0.123,at.y-0.099,size.x*(0.946 if side==0 else 0.196),
						size.y*(0.196 if side==0 else 0.946),Color("ac9275"),0.012)
		_angle = 0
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

func _seal(ramps: Array[Vector3]):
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
	for axis in ramps:
		_angle = PI/2 if axis.z else 0.0
		var side := axis.x + axis.z
		for edge in [-1,1]:
			_rect(side*15,1.59*edge,16.6,0.09,BRONZE,0.010)
			for key in 8:
				_rect(side*(8.3+2*key),1.40*edge,0.53,0.20,BRASS,0.010)
	_angle = 0

func _crossing(ramps: Array[Vector3],civic: bool):
	# Recessed distribution vault, paired ducts and riveted service panels.
	_rect(0,0,5.8,5.8,Color("232c39"),0.005)
	for row in [-1,0,1]:
		for col in [-1,0,1]:
			_panel(1.89*col,1.89*row,civic)
	for i in 4:
		_angle = i*PI/2
		# A narrow grate between the ducts. Keep the diode tracks at 3.90 and 4.34 m.
		_rect(0,3.31,3.56,0.46,Color("2d3643"),0.005)
		if civic:
			for bar in 6:
				_rect((bar-2.5)*0.565,3.31,0.29,0.43,Color("404e5b"),0.010)
		else:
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
	for axis in ramps:
		_angle = PI/2 if axis.z else 0.0
		var side := axis.x + axis.z
		for row in 3:
			for col in [-1,1]:
				_panel(side*(19+1.89*row),col*0.945)
	_angle = 0

func _panel(x: float,z: float,quiet := false):
	if quiet:
		_rect(x,z,1.82,1.82,Color("374452"),0.009)
		_rect(x,z,1.54,1.53,Color("313c4c"),0.013)
		for i in [-1,0,1]:
			_rect(x,z+i*0.43,1.426,0.233,Color("3c4959"),0.018)
		return
	_rect(x,z,1.82,1.82,Color("455466"),0.009)
	_rect(x,z,1.43,1.43,Color("354253"),0.013)
	for i in 6:
		_rect(x,z+(i-2.5)*0.22,1.26,0.11,Color("4a5968"),0.018)
	for a in [-1,1]:
		for b in [-1,1]:
			_rect(x+a*0.79,z+b*0.79,0.093,0.093,Color("88929a"),0.013)

# The city owns the clickable sensor. The plinth and surrounding column
# bases end at the exact cap of its two-metre mast foundation.
static func plinth(kit,civic := false,tied := false):
	var stone := Color("4d5052") if civic else Color("aba18c")
	kit.box(0,-1.33,0,2,0.34,2,Color("202630") if civic else stone)
	kit.box(0,-1.08,0,1.9,0.16,1.9,kit.BONE)
	kit.box(0,-0.06,0,1.69,1.89,1.69,stone)
	kit.box(0,0.91,0,1.89,0.17,1.89,kit.BONE)
	kit.box(0,1.05,0,2,0.115,2,BRONZE,kit.METAL)
	kit.box(0,1.19,0,1.96,0.19,1.96,kit.BONE)
	kit.drum(Vector3(0,1.36,0),0.74,0.16,stone,0,20)
	kit.drum(Vector3(0,1.46,0),0.51,0.08,BRASS,kit.METAL,20)
	for face in 4:
		kit.space.basis = Basis(Vector3.UP,face*PI/2)
		kit.box(0,-0.02,0.854,1.24,1.44,0.036,Color("706557"))
		kit.box(0,-0.02,0.883,1.12,1.31,0.047,stone)
		for side in [-1,1]:
			kit.box(side*0.74,-0.04,0.87,0.138,1.81,0.095,kit.BONE)
		if civic:
			# Corner flutes and stepped plinth. Preserve the 2 x 3 x 2 m
			# camera foundation at full height and during the city cutaway.
			kit.box(0,-1.145,0.966,1.96,0.096,0.058,kit.IRON)
			kit.box(0,-1.25,0.962,1.95,0.11,0.061,BRONZE,kit.METAL)
			kit.box(0,-0.982,0.901,1.77,0.077,0.043,BRASS,kit.METAL)
			kit.drum(Vector3(0.786,-0.08,0.786),0.182,1.77,kit.BONE,0,12)
			for y in [-0.876,0.722]:
				kit.drum(Vector3(0.786,y,0.786),0.211,0.091,BRONZE,kit.METAL,12)
			for i in 3:
				var angle := i*PI/4.0
				kit.drum(Vector3(0.786+0.177*sin(angle),-0.071,0.786+0.177*cos(angle)),0.028,1.487,stone,0,6)
		var normal := Basis(Vector3.RIGHT,PI/2)
		if civic:
			# Raised crest above the number, visible from any approach.
			# Follow the registered trip reader, independent of station ID.
			kit.box(0,-0.611,0.913,1.12,0.422,0.045,kit.BONE)
			if tied:
				kit.box(0,0.169,0.928,0.949,0.949,0.05,BRASS,kit.METAL)
				kit.box(0,0.169,0.959,0.798,0.798,0.047,kit.BONE)
				kit.box(0,0.169,0.982,0.543,0.543,0.023,kit.BLACK)
			else:
				kit.drum(Vector3(0,0.169,0.924),0.479,0.05,BRASS,kit.METAL,16,normal)
				kit.drum(Vector3(0,0.169,0.949),0.448,0.036,kit.BLACK,0,16,normal)
				kit.hoop(Vector3(0,0.169,0.971),0.422,0.109,kit.BONE,0,16,normal)
				kit.drum(Vector3(0,0.169,0.972),0.153,0.041,kit.BONE,0,12,normal)
			continue
		kit.drum(Vector3(0,0,0.922),0.42,0.071,BRONZE,kit.METAL,16,normal)
		kit.hoop(Vector3(0,0,0.967),0.409,0.06,BRASS,kit.METAL,16,normal)
		for flute in 8:
			var a := flute*TAU/8
			kit.box(0.193*cos(a),0.193*sin(a),0.964,0.216,0.069,0.035,BRASS,kit.METAL,Basis(Vector3.BACK,a))
	kit.space = Transform3D.IDENTITY

static func portico(kit,root: Node3D,pad: Dictionary,material: ShaderMaterial,court: bool):
	var stone := Color("797375") if court else Color("a59b85")
	var light := Color("b9ab97") if court else Color("d9ceb9")
	var panel := Color("3e3738") if court else Color("403c36")
	var height := 10.8 if court else 7.96
	kit.box(0,-1.05,-3.5,6.98,2.08,6.96,Color("595754"))
	kit.box(0,height*0.5,-4.65,6.97,height,4.48,stone)
	for step in 6:
		var w := 2.46-step*0.25
		kit.box(0,step*0.168+0.084,-2.48+w/2,6.95,0.168,w,light if step%2==0 else stone)
	for side in [-1,1]:
		kit.box(side*3.135,0.72,-1.27,0.64,1.44,2.44,stone)
		kit.box(side*3.135,1.5,-1.27,0.68,0.12,2.48,light)
		kit.box(side*0.55,2.91,-2.34,1.09,3.79,0.19,panel)
		kit.box(side*0.55,2.91,-2.22,0.87,3.54,0.098,BRONZE,kit.METAL)
		kit.box(side*0.55,2.93,-2.15,0.76,3.39,0.07,panel)
		kit.box(side*0.19,2.23,-2.06,0.087,0.9,0.12,BRASS,kit.METAL)
		kit.box(side*2.26,3.26,-2.38,1.53,4.22,0.17,kit.GLASS,kit.PANE)
		for trim in [-1,1]:
			kit.box(side*2.26+trim*0.21,3.26,-2.24,0.061,4.16,0.082,BRONZE,kit.METAL)
		for col in 2:
			var x: float = side*(1.45+1.14*col)
			kit.box(x,1.41,-1.63,0.92,0.81,0.91,light)
			kit.box(x,1.84,-1.63,0.85,0.12,0.85,BRONZE,kit.METAL)
			if court:
				kit.box(x,4,-1.63,0.75,4.27,0.77,light)
				for rib in [-1,0,1]:
					kit.box(x+0.22*rib,4,-1.2,0.075,4.21,0.11,BRASS,kit.METAL)
			else:
				kit.drum(Vector3(x,4,-1.63),0.316,4.24,stone,0,20)
				for flute in 12:
					var a := flute*TAU/12
					kit.box(x+cos(a)*0.325,4,-1.63+sin(a)*0.325,0.067,4.17,0.085,light,0,Basis(Vector3.UP,-a))
				for y in [2.01,5.94]:
					kit.drum(Vector3(x,y,-1.63),0.401,0.179,light,0,20)
			kit.box(x,6.11,-1.63,0.88,0.25,0.90,light)
	kit.box(0,6.37,-1.89,6.98,0.31,1.92,BRONZE,kit.METAL)
	kit.box(0,6.87,-1.78,6.93,0.71,1.96,light)
	kit.box(0,7.36,-1.83,6.98,0.27,2.19,stone)
	kit.box(0,5.12,-2.11,1.92,0.25,0.52,kit.LIGHT,kit.LIT)
	if court:
		for stage in 4:
			kit.box(0,9.45+stage*1.34,-3.7,6.93-1.33*stage,3.85,5.26-stage*0.88,stone)
		for i in range(-5,6):
			var length := 7.85-absf(i)*0.82
			kit.box(i*0.615,7.45+length*0.5,-1.19,0.27,length,0.82,light)
			kit.box(i*0.615,7.45+length*0.47,-0.74,0.098,length*0.94,0.12,BRASS,kit.METAL)
	else:
		for i in 12:
			kit.box(0,7.59+i*0.143,-2.38,6.77-i*0.526,0.156,2.44,light)
		for side in [-1,1]:
			kit.beam(Vector3(side*3.39,7.51,-1.06),Vector3(0,9.31,-1.06),0.27,0.29,stone,0)
		kit.drum(Vector3(0,8.07,-1.07),0.421,0.25,BRASS,kit.METAL,20,Basis(Vector3.RIGHT,PI/2))
	var model = kit.facade(root,Vector3(pad.x,pad.y,pad.z)/256.0+Vector3.FORWARD*24,0,material)
	var heading := "REBUILD AUTHORITY" if court else "PUBLIC SPACE / PRIVATE SIGNAL"
	kit.notice(model,Vector3(0,6.88,-0.768),heading,6.55,0.62,panel)
	kit.spill(model,Vector3(0,4.8,-1.82),1.65)

# Dress the narrow recesses between the true pillars of the streamed lots.
# No freestanding pillars in the arena. Every detail and step stays outside
# the playable square, with full clearance for the ramp on the west side.
static func wing(kit,root: Node3D,pad: Dictionary,material: ShaderMaterial,court: bool,west: bool):
	var trim := Color("c9b79e") if court else Color("decfae")
	var marble := Color("796766") if court else Color("969483")
	var lacquer := Color("633d41") if court else Color("325354")
	var bronze := Color("c69757")
	for x in ([-7.0,7.0] if west else [7.0,14.0]):
		# Threshold, lamp-lit lintel and inset doors.
		for n in 3:
			var depth := 0.686-n*0.176
			kit.box(x,0.089+0.178*n,-0.696+depth*0.5,3.19,0.178,depth,trim if n!=1 else marble)
			kit.box(x,0.152+0.178*n,-0.693+depth,3.16,0.054,0.012,BRONZE,kit.METAL)
		kit.box(x,2.23,-0.417,2.76,3.55,0.209,kit.IRON,kit.METAL)
		for s in [-1,1]:
			kit.box(x+s*0.606,2.18,-0.312,1.19,3.28,0.098,lacquer)
			kit.box(x+s*0.594,2.66,-0.243,0.874,1.82,0.063,kit.LIGHT,kit.LIT)
			for rib in [-1,0,1]:
				kit.box(x+s*0.594+rib*0.217,2.66,-0.199,0.056,1.83,0.051,kit.IRON,kit.METAL)
			kit.box(x+s*0.13,1.34,-0.189,0.052,0.667,0.154,bronze,kit.METAL)
			kit.box(x+s*1.52,2.06,-0.253,0.427,4.14,0.421,marble)
			if court:
				for rib in [-1,0,1]:
					var h := 7.22-0.54*absi(rib)
					kit.box(x+s*1.52+rib*0.144,h*0.5,-0.047,0.079,h,0.083,bronze,kit.METAL)
				for n in 3:
					kit.box(x+s*1.208,4.38+0.144*n,-0.085,0.54-n*0.092,0.136,0.139,trim)
			else:
				for y in [0.763,3.72]:
					kit.drum(Vector3(x+s*1.52,y,-0.313),0.294,0.217,trim,0,14)
				kit.drum(Vector3(x+s*1.52,2.24,-0.267),0.231,2.89,trim,0,16)
				for flute in 5:
					var a := flute*PI/5.0
					kit.drum(Vector3(x+s*1.52+0.23*cos(a),2.24,-0.267+0.23*sin(a)),0.038,2.732,marble,0,6)
		kit.box(x,4.07,-0.22,3.52,0.26,0.42,trim)
		kit.box(x,4.24,-0.126,3.54,0.083,0.23,bronze,kit.METAL)
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var at := hub+(Vector3.LEFT if west else Vector3.FORWARD)*24.0
	var model = kit.facade(root,at,PI/2 if west else 0.0,material)
	model.name = ("Tribunal" if court else "Petition")+("West" if west else "North")
	kit.spill(model,Vector3(7,1.22,0.623),3.64)
	if not west:kit.spill(model,Vector3(14,1.22,0.623),3.6)

# A physical power key on the original bell slot. Deliberately understated,
# square and unlit. The projected guidance alone owns the timed interrupt.
static func keyway(kit,handle,root: Node3D,recipe: Dictionary,material: ShaderMaterial):
	for slot in recipe.slots:
		if slot.kind!="daemon":continue
		kit.box(0,0.012,0,2.71,0.021,2.71,kit.EDGE,kit.METAL)
		kit.box(0,0.026,0,2.55,0.007,2.55,BRONZE,kit.METAL)
		kit.box(0,0.032,0,2.43,0.004,2.43,kit.IRON,kit.METAL)
		for edge in 4:
			kit.space.basis = Basis(Vector3.UP,edge*PI/2)
			# Ventilated bronze cheek with a recessed bolt at each corner.
			kit.box(0,0.019,1.46,3.17,0.019,0.36,kit.EDGE,kit.METAL)
			for i in 9:
				kit.box((i-4)*0.274,0.032,1.461,0.152,0.004,0.276,Color("77674f"),kit.METAL)
			kit.box(0,0.033,1.64,3.25,0.006,0.056,kit.STEEL,kit.METAL)
			kit.drum(Vector3(1.46,0.037,1.46),0.135,0.007,BRONZE,kit.METAL,8)
			kit.drum(Vector3(1.46,0.043,1.46),0.086,0.004,kit.BONE,kit.METAL,6)
			kit.drum(Vector3(1.04,0.036,1.04),0.097,0.004,kit.STEEL,kit.METAL,6)
			for i in 6:
				kit.box((i-2.5)*0.244,0.036,1.0,0.162,0.004,0.212,Color("5a6264"),kit.METAL)
		kit.space = Transform3D.IDENTITY
		# Broad flared bell, pull ring, double lip and clapper. The profile is
		# metal, flat, and inert. It is distinct from the nearby green Relay.
		var at := Vector3(slot.x,slot.y,slot.z)/256.0
		handle.hoop(Vector3(0,0.047,-0.665),0.207,0.084,kit.BONE)
		handle.drum(Vector3(0,0.046,-0.151),0.474,0.006,BRASS,kit.METAL,24)
		for row in 8:
			var slope := row/7.0
			handle.box(0,0.049,-0.137+row*0.084,0.944+0.347*pow(slope,3.0),0.005,0.085,BRASS,kit.METAL)
		handle.box(0,0.05,0.534,1.508,0.006,0.146,kit.BONE,kit.METAL)
		handle.drum(Vector3(0,0.046,0.681),0.165,0.006,BRONZE,kit.METAL,12)
		handle.box(0,0.053,-0.004,0.202,0.004,0.446,kit.IRON,kit.METAL)
		var grip = handle.facade(root,at,0,material)
		grip.name = "BellStrike"
		grip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lock = kit.facade(root,at,0,material)
		lock.name = "BellKey"
		lock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return

# Set a metal inlay directly beneath the actual local Relay, away from the
# grid disruption pad. No decorative geometry above the grounding ring.
static func medallion(kit,root: Node3D,recipe: Dictionary,material: ShaderMaterial):
	var pad: Dictionary = recipe.surfaces[2]
	for socket in recipe.sockets:
		if socket.kind != "relay" or socket.surface != pad.id:
			continue
		kit.hoop(Vector3.UP*0.006,2.18,0.62,Color("5b635b"),0,64)
		for radius in [1.57,1.73,2.03,2.19,3.14]:
			kit.hoop(Vector3.UP*0.011,radius,0.065,BRASS,kit.METAL,64)
		for mark in 16:
			var a := mark*TAU/16
			kit.drum(Vector3(1.858*cos(a),0.013,1.858*sin(a)),0.085,0.009,BRASS,kit.METAL,8)
		if recipe.has("strips"):
			# Machined shoe stays on deck when the 3D Relay cuts away.
			kit.hoop(Vector3.UP*0.017,1.142,0.548,kit.IRON,kit.METAL,32)
			kit.hoop(Vector3.UP*0.021,1.133,0.085,BRASS,kit.METAL,32)
			for side in 4:
				kit.space.basis = Basis(Vector3.UP,side*PI/2)
				kit.box(0,0.026,0.912,0.742,0.027,0.304,BRONZE,kit.METAL)
				kit.box(0,0.043,0.914,0.52,0.004,0.146,kit.BONE,kit.METAL)
		var disk = kit.facade(root,Vector3(socket.x,socket.y,socket.z)/256.0,0,material)
		disk.name = "RelayFoot"
		disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
