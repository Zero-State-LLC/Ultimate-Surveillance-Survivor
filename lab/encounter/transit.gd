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
	# The four-pad circuit uses two perpendicular edges. If the west edge
	# carries a ramp, move the terminal, shuttle and arms together to the east.
	if Vector3.LEFT in preload("res://sdk_streets.gd").landings(recipe,pad):
		rotation.y = PI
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
	# The local west wall has no link. Fill the gap between platform ends.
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

# The roof crown meets the registered reader mount. Opaque backed glass,
# a concrete island and the full enclosure identify solid cover.
static func shelter(kit,civic := false):
	var arch := Color("384749")
	var pane := Color("81989c")
	kit.box(0,-1.38,0,2.0,0.24,2.0,Color("948d7e"))
	kit.box(0,-1.22,0,1.93,0.08,1.93,IRON,kit.METAL)
	for side in [-1,1]:
		for end in [-1,1]:
			kit.box(side*0.89,-0.105,end*0.87,0.113,2.24,0.11,arch,kit.METAL)
			kit.box(side*0.89,-1.12,end*0.87,0.185,0.18,0.17,IRON,kit.METAL)
		kit.box(side*0.88,-0.12,0,0.034,2.09,1.65,pane,kit.PANE)
		kit.box(side*0.91,0.28,0,0.044,0.073,1.65,BONE,kit.METAL)
		kit.box(side*0.91,-0.12,-0.06,0.044,2.09,0.054,arch,kit.METAL)
		kit.box(side*0.91,-0.88,-0.18,0.074,0.17,1.12,Color("78543d"))
		kit.box(0,0.96,side*0.91,1.96,0.13,0.14,IRON,kit.METAL)
	kit.box(0,-0.12,-0.86,1.78,2.10,0.06,pane,kit.PANE)
	kit.box(0,-0.12,0.87,1.79,2.10,0.069,IRON)
	kit.box(0,-0.12,0.912,1.62,1.89,0.04,Color("ffe0a6") if civic else Color("e2d0a1"),kit.LIT if civic else 0)
	if civic:
		for side in [-1,1]:
			kit.box(side*0.925,0.171,0,0.027,0.923,1.57,IRON,kit.METAL)
			kit.box(side*0.921,-0.782,0,0.046,0.661,1.57,Color("c0804e"),kit.METAL)
			for end in [-1,1]:
				kit.box(side*0.91,0.26,end*0.802,0.099,1.16,0.085,kit.BRASS,kit.METAL)
				kit.box(side*0.922,0.171+end*0.483,0,0.056,0.064,1.59,Color("ffc977"),kit.LIT)
	kit.drum(Vector3(0,0.53,0.94),0.156,0.035,IRON,0,12,Basis(Vector3.RIGHT,PI*0.5))
	kit.drum(Vector3(0.05,0.57,0.96),0.052,0.018,BONE,0,8,Basis(Vector3.RIGHT,PI*0.5))
	for side in [-1,1]:
		for i in 10:
			var a := i/10.0
			var b := (i+1)/10.0
			kit.beam(Vector3(a-0.5,0.53+side*0.206*sin(a*PI),0.95),
				Vector3(b-0.5,0.53+side*0.206*sin(b*PI),0.95),0.048,0.035,IRON)
	for i in 12:
		var a := i*PI/12
		var b := (i+1)*PI/12
		var start := Vector3(0,0.96+0.47*sin(a),0.93*cos(a))
		var stop := Vector3(0,0.96+0.47*sin(b),0.93*cos(b))
		# The cylinders run transverse to the arc.
		var edge := stop-start
		var pivot := (start+stop)*0.5
		var roll := Basis(Vector3.RIGHT,atan2(-edge.y,edge.z))
		kit.box(0,pivot.y,pivot.z,1.87,0.069,edge.length()+0.01,pane,kit.PANE,roll)
		for side in [-1,0,1]:
			kit.box(side*0.944,pivot.y,pivot.z,0.095,0.123,edge.length()+0.02,arch,kit.METAL,roll)
	kit.box(0,1.45,0,0.47,0.10,0.45,IRON,kit.METAL)

# A streetcar shelter on the north lot, just left of the live ramp. Above
# the pavement only its ribbed glass canopy intrudes, with the same cutaway
# as the overhead wires. Repeat the linked tally without inventing a stop.
static func waiting_room(kit,roof,ad,root: Node3D,recipe: Dictionary,wall: ShaderMaterial,overhead: ShaderMaterial):
	var pad: Dictionary = recipe.surfaces[1]
	var plate := ""
	for strip in recipe.strips:
		if strip.surface==pad.id:plate = strip.id
	if not plate:return
	var origin := Vector3(pad.x,pad.y,pad.z0)/256.0 + Vector3(-10.55,0,-0.01)
	var bronze := Color("ad764c")
	var enamel := Color("23393e")
	# Recessed end walls carry the canopy back into the station.
	for side in [-1,1]:
		var x: float = 5.96*side
		kit.box(x,1.93,-1.02,0.13,3.84,1.82,enamel,kit.METAL)
		kit.box(x,2.18,-1.02,0.151,2.79,1.62,Color("6c969d"),kit.PANE)
		for z in [-1.88,-1.04]:
			kit.box(x,2.02,z,0.19,4.05,0.125,bronze,kit.METAL)
		for y in [0.74,2.69,3.65]:
			kit.box(x,y,-1.03,0.21,0.108,1.87,enamel,kit.METAL)
		kit.beam(Vector3(x,3.86,-1.94),Vector3(x,4.03,-0.12),0.21,0.22,bronze)
		kit.beam(Vector3(x,2.66,-1.91),Vector3(x,3.94,-0.14),0.086,0.15,bronze)
	for bay in 4:
		var x := (bay-1.5)*2.98
		# Push the waiting gallery behind the front columns. Cast
		# iron bench arms front the quieter glass in the inside bays.
		kit.space.origin.z = -1.31
		kit.box(x,1.92,-0.29,2.94,3.84,0.22,enamel,kit.METAL)
		kit.box(x,1.89,-0.16,2.67,3.15,0.053,Color("4a5e64"),kit.PANE)
		for pane in 3:
			var col := x + (pane-1)*0.844
			kit.box(col,2.19,-0.107,0.756,2.01,0.043,Color("b59468") if bay==2 else Color("587079"),kit.PANE)
		for rail in [0.72,1.22,2.66,3.42]:
			kit.box(x,rail,-0.054,2.88,0.097,0.086,bronze if rail>3.0 else IRON,kit.METAL)
		for i in 8:
			kit.box(x+(i-3.5)*0.303,0.437,-0.097,0.19,0.58,0.073,IRON,kit.METAL)
		kit.box(x,0.673,0.29,2.77,0.173,0.623,Color("80614b"))
		for side in [-1,1]:
			var end: float = x+side*1.134
			kit.box(end,0.433,0.34,0.119,0.861,0.189,IRON,kit.METAL)
			kit.box(end,0.941,0.34,0.136,0.111,0.724,bronze,kit.METAL)
	kit.space.origin = Vector3.ZERO
	kit.box(0,0.032,-1.01,12.01,0.062,1.93,Color("5b554c"))
	for arch in 5:
		var x := (arch-2)*2.98
		kit.box(x,2.01,-0.095,0.163,4.02,0.154,bronze,kit.METAL)
		kit.box(x,0.38,-0.117,0.334,0.76,0.211,enamel,kit.METAL)
		kit.box(x,3.85,-0.101,0.396,0.39,0.186,BONE)
	kit.box(-2.98,1.04,-0.064,3.03,1.67,0.093,bronze,kit.METAL)
	kit.box(-2.98,1.04,-0.013,2.84,1.51,0.019,IRON,kit.METAL)
	var room = kit.facade(root,origin,0.0,wall)
	room.name = "WaitingRoom"
	kit.notice(room,Vector3(-2.98,1.04,0.001),plate,2.54,1.45,LAMP)
	kit.spill(room,Vector3(-2.85,2.94,0.97),3.3)
	kit.spill(room,Vector3(1.39,2.68,0.04),1.45)
	for i in 8:
		var a := i*0.125
		var b := a+0.125
		var p := Vector3(0,4.03+0.64*sin(a*PI),-0.11+a*2.41)
		var q := Vector3(0,4.03+0.64*sin(b*PI),-0.11+b*2.41)
		var tilt := Basis(Vector3.RIGHT,-atan2(q.y-p.y,q.z-p.z))
		var mid := (p+q)*0.5
		roof.box(0,mid.y,mid.z,12.01,0.05,p.distance_to(q)+0.01,Color("618388"),kit.PANE,tilt)
		for rib in range(-4,5):
			roof.box(rib*1.49,mid.y,mid.z,0.116,0.148,p.distance_to(q)+0.036,enamel,kit.METAL,tilt)
	roof.box(0,3.96,2.292,12.16,0.253,0.172,IRON,kit.METAL)
	roof.box(0,4.07,2.354,12.22,0.08,0.147,bronze,kit.METAL)
	for i in 4:roof.box((i-1.5)*2.98,3.946,2.422,2.39,0.078,0.076,LAMP,kit.LIT)
	var canopy = roof.facade(root,origin,0.0,overhead)
	canopy.name = "GlassRoof"
	canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A second lightbox faces the inbound lane, clear of the ramp. No trip ID
	# on this side. Only the shelter in line with the reader gets the stamp.
	ad.box(0,1.97,-0.119,6.59,3.94,0.164,enamel,kit.METAL)
	ad.box(0,1.99,-0.026,6.35,3.45,0.023,bronze,kit.METAL)
	ad.box(0,1.99,-0.009,6.23,3.29,0.012,Color("d7be91"),kit.PANE)
	for x in [-3.11,3.11]:
		ad.box(x,2.64,-0.193,0.216,5.28,0.272,IRON,kit.METAL)
		ad.drum(Vector3(x,5.27,-0.181),0.154,0.383,bronze)
		ad.drum(Vector3(x,5.63,-0.182),0.157,0.32,LAMP,kit.LIT)
	for y in [0.14,3.95]:
		ad.box(0,y,-0.073,6.67,0.092,0.136,bronze,kit.METAL)
	var wall_ad = ad.facade(root,origin+Vector3.RIGHT*17.85,0,wall)
	ad.notice(wall_ad,Vector3(0,2.0,0.0),"THE CITY SEES\nFOR YOU",5.94,2.85,IRON)
	ad.spill(wall_ad,Vector3(0,2.27,1.0),1.8)

static func wires(kit,root: Node3D,pad: Dictionary,material: ShaderMaterial):
	# Suspended from the terminal structures outside the walking envelope.
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	for side in [-1,1]:
		var x: float = side*24.42
		for edge in [-1,1]:
			kit.box(x,3.11,edge*4.56,0.16,6.22,0.16,IRON,kit.METAL)
			kit.box(x,5.86,edge*2.18,0.21,0.36,0.21,BONE)
		kit.box(x,6,0,0.15,0.15,9.68,IRON,kit.METAL)
		for offset: float in [1.97,2.39]:
			for span in 24:
				var a := span/24.0
				var b := (span+1)/24.0
				kit.beam(Vector3(48.84*a-24.42,5.8-0.85*sin(a*PI),side*offset),
					Vector3(48.84*b-24.42,5.8-0.85*sin(b*PI),side*offset),0.026,0.026,IRON,kit.CABLE)
	kit.facade(root,hub,0,material)
