extends Node3D
## Residential Wedge. Local metres match pavement.gdshader on surface 21.
var _batch := SurfaceTool.new()
var _turn := Basis.IDENTITY

func install(recipe: Dictionary):
	var pad: Dictionary = recipe.surfaces[0]
	position = Vector3(pad.x,pad.y,pad.z) / 256.0
	var ramps := preload("res://sdk_streets.gd").landings(recipe,pad)
	if ramps.is_empty():
		ramps.assign([Vector3.RIGHT,Vector3.BACK])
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
		if (_turn*Vector3.BACK).round() not in ramps:
			# Leave the full approach clear, including descending ramps.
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

# CS-1A · A03–05 A14. Folded sheet steel, anodized edges and a recessed
# fan well. One indexed surface per kit piece. All measurements are metres.
class Kit:
	const IRON := Color("252d35")
	const EDGE := Color("121c22")
	const STEEL := Color("879091")
	const BRASS := Color("be965f")
	const BONE := Color("d1c4ac")
	const BLACK := Color("10171d")
	const GLASS := Color("374956")
	const LIGHT := Color("ffd894")
	const METAL := 1
	const PANE := 2
	const LIT := 3
	const BRICK := 4
	const CABLE := 5
	var _cube := BoxMesh.new().get_mesh_arrays()
	var _vertices := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _colors := PackedColorArray()
	var _pigment := PackedVector2Array()
	var _indices := PackedInt32Array()
	var space := Transform3D.IDENTITY

	func build() -> ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _vertices
		data[Mesh.ARRAY_NORMAL] = _normals
		data[Mesh.ARRAY_COLOR] = _colors
		data[Mesh.ARRAY_TEX_UV] = _pigment
		data[Mesh.ARRAY_INDEX] = _indices
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return result

	func _emit(data: Array, at: Vector3, scale: Vector3, axes: Basis, tint: Color, finish: int):
		var base := _vertices.size()
		var normal := space.basis * axes
		var point := space * at
		var rgb := tint.srgb_to_linear()
		for i in data[Mesh.ARRAY_VERTEX].size():
			_vertices.append(point+normal*(scale*data[Mesh.ARRAY_VERTEX][i]))
			_normals.append(normal*data[Mesh.ARRAY_NORMAL][i])
			_colors.append(rgb)
			_pigment.append(Vector2(finish,0))
		for i in data[Mesh.ARRAY_INDEX]:
			_indices.append(base+i)

	func box(x: float,y: float,z: float,w: float,h: float,d: float,tint: Color,finish := 0,axes := Basis.IDENTITY):
		_emit(_cube,Vector3(x,y,z),Vector3(w,h,d),axes,tint,finish)

	func beam(a: Vector3,b: Vector3,w: float,d: float,tint: Color,finish := METAL):
		var u := (b-a).normalized()
		var v := Vector3.UP if absf(u.y)<0.99 else Vector3.BACK
		var side := u.cross(v).normalized()
		_emit(_cube,(a+b)*0.5,Vector3(a.distance_to(b),w,d),Basis(u,side.cross(u),side),tint,finish)

	func drum(at: Vector3,r: float,h: float,tint: Color,finish := METAL,segments := 12,axes := Basis.IDENTITY):
		var drum_mesh := CylinderMesh.new()
		drum_mesh.radial_segments = segments
		drum_mesh.rings = 0
		drum_mesh.top_radius = r
		drum_mesh.bottom_radius = r
		drum_mesh.height = h
		_emit(drum_mesh.get_mesh_arrays(),at,Vector3.ONE,axes,tint,finish)

	func globe(at: Vector3,r: float,h: float,tint: Color,half := false):
		var ball := SphereMesh.new()
		ball.radial_segments = 16
		ball.rings = 6
		ball.radius = r
		ball.height = h
		ball.is_hemisphere = half
		_emit(ball.get_mesh_arrays(),at,Vector3.ONE,Basis.IDENTITY,tint,METAL)

	func hoop(at: Vector3,r: float,w: float,tint: Color,finish := METAL,segments := 32,axes := Basis.IDENTITY):
		var base := _vertices.size()
		var rgb := tint.srgb_to_linear()
		for i in segments:
			var t := i*TAU/segments
			var ray := axes * Vector3(cos(t),0,sin(t))
			for radius in [r-w,r]:
				_vertices.append(space*(at+ray*radius))
				_normals.append(space.basis * axes * Vector3.UP)
				_colors.append(rgb)
				_pigment.append(Vector2(finish,0))
			var a := base+2*i
			var b := base+2*((i+1)%segments)
			_indices.append_array(PackedInt32Array([a,a+1,b+1,b+1,b,a]))

	# Flush apron. Visible drainage at all edges is continuous with the
	# solid's footprint and survives the camera's vertical cutaway.
	func apron(size: Vector3, stone: bool, intake := false, plaza := false):
		var limestone := Color("b7a58c") if stone else Color("88857d")
		var w := size.x
		var d := size.z
		if plaza:
			# Striped limestone step and circular column shoes retained
			# beneath the cutaway. All four corners are part of the inlay.
			box(0,0.002,0,w+2.11,0.004,d+2.11,EDGE)
			box(0,0.006,0,w+1.97,0.004,d+1.97,Color("c1b89c"))
			for side in 4:
				space.basis = Basis(Vector3.UP,side*PI/2)
				box(0,0.009,d*0.5+0.83,w+0.58,0.003,0.076,Color("71513a"),METAL)
				var corner := Vector3(w*0.5+0.657,0.027,d*0.5+0.657)
				drum(corner,0.351,0.009,EDGE,METAL,12)
				drum(corner+Vector3.UP*0.009,0.301,0.008,BRASS,METAL,12)
				drum(corner+Vector3.UP*0.017,0.229,0.006,BONE,0,12)
			space = Transform3D.IDENTITY
		box(0,0.005,0,w+1.44,0.007,d+1.44,EDGE)
		box(0,0.010,0,w+1.26,0.006,d+1.26,limestone)
		box(0,0.014,0,w+0.42,0.005,d+0.42,IRON,METAL)
		box(0,0.018,0,w+0.24,0.003,d+0.24,BRASS if stone else STEEL,METAL)
		for side in 4:
			space.basis = Basis(Vector3.UP,side*PI/2)
			var a := w*0.5 if side%2==0 else d*0.5
			var b := d*0.5 if side%2==0 else w*0.5
			box(0,0.014,b+0.41,a*1.75,0.004,0.321,EDGE,METAL)
			var slots := roundi(a*12)
			for i in slots:
				var x := ((i+0.5)/slots-0.5)*a*1.7
				box(x,0.018,b+0.41,0.078,0.004,0.29,BRASS if stone else STEEL,METAL)
			box(a+0.405,0.014,b+0.405,0.34,0.004,0.34,IRON,METAL)
			drum(Vector3(a+0.405,0.018,b+0.405),0.11,0.004,BRASS if stone else STEEL,METAL,6)
		space = Transform3D.IDENTITY
		if intake:
			# A dark drain and short brass returns on the blind-side edge.
			var front := d*0.5
			# A dropped kerb cut through the paving on the blind side.
			# Flush iron grooves leave the playable street contour unchanged.
			box(0,0.018,front+1.09,3.76,0.014,1.06,EDGE)
			box(0,0.026,front+1.12,3.51,0.011,0.942,Color("928778"))
			for side in [-1,1]:
				box(1.353*side,0.035,front+1.12,0.101,0.008,0.945,EDGE)
				box(1.612*side,0.033,front+1.113,0.352,0.01,0.919,BONE)
			for rib in 10:
				box((rib-4.5)*0.244,0.036,front+1.113,0.078,0.009,0.663,Color("654d39"))
			box(0,0.024,front+0.19,w-0.28,0.006,0.29,BLACK)
			for side in [-1,1]:
				var x: float = side*(w*0.5+0.117)
				box(x-0.33*side,0.033,front+0.117,0.86,0.016,0.177,Color("deaf6f"),METAL)
				box(x,0.033,front-0.224,0.177,0.016,0.591,Color("deaf6f"),METAL)
				drum(Vector3(x,0.043,front+0.117),0.055,0.008,IRON,METAL,6)

	func watch_cabinet():
		# Two-metre municipal call box. Keep the original solid's full
		# footprint at the stone footing and the top of its iron cornice.
		box(0,-1.37,0,2,0.26,2,Color("77726b"))
		box(0,-1.20,0,1.94,0.09,1.94,BRASS,METAL)
		box(0,0.08,0,1.68,2.50,1.68,Color("34494b"),METAL)
		box(0,1.27,0,1.88,0.13,1.88,BRASS,METAL)
		box(0,1.38,0,2,0.11,2,EDGE,METAL)
		box(0,1.46,0,1.84,0.08,1.84,IRON,METAL)
		for side in 4:
			space.basis = Basis(Vector3.UP,side*PI/2)
			box(0.83,0.034,0.83,0.22,2.38,0.22,IRON,METAL)
			box(0.83,0.034,0.954,0.061,2.38,0.028,BRASS,METAL)
			for y in [-1.02,1.08]:
				drum(Vector3(0.83,y,0.967),0.069,0.046,BONE,METAL,6,Basis(Vector3.RIGHT,PI/2))
			box(0,0.25,0.855,1.22,1.61,0.05,EDGE,METAL)
			if side==0:
				# The intact municipal eye answers the crossed one on the wall.
				poster(0,0.24,0.89,false)
			else:
				box(0,0.25,0.88,1.07,1.46,0.035,Color("48605e"),METAL)
				for x in [-0.32,0,0.32]:
					box(x,0.25,0.90,0.13,1.20,0.052,IRON,METAL)
			box(0,-0.83,0.857,1.18,0.38,0.052,EDGE,METAL)
			for i in 7:
				box((i-3)*0.15,-0.83,0.89,0.063,0.27,0.041,STEEL,METAL)
		space.basis = Basis.IDENTITY

	# The old ticket office fits wholly inside the compiled 2 x 3 x 2 m
	# camera foundation. The doorway is bricked up behind a lit glass panel.
	# The projecting bay faces the second camera, the door faces the vent.
	func corner_office():
		var rust := Color("965141")
		var stone := Color("b6a886")
		box(0,-1.39,0,2,0.22,2,Color("746c60"))
		box(-0.098,-0.034,-0.14,1.71,2.52,1.66,rust,BRICK)
		for level in [[1.26,1.88],[1.36,1.98],[1.46,1.94]]:
			box(0,level[0],0,level[1],0.08,level[1],stone if level[0]==1.36 else IRON,METAL)
		for side in [-1,1]:
			box(side*0.87,-0.03,0.76,0.183,2.51,0.366,stone)
			box(side*0.86,-0.97,0.789,0.224,0.62,0.365,Color("726d61"))
		# Enamel lintel and slim lamps over the newsbox.
		box(0,0.923,0.762,1.72,0.60,0.25,BRASS,METAL)
		box(0,0.92,0.892,1.66,0.54,0.041,Color("122633"))
		box(0.47,0.44,0.837,0.42,0.36,0.264,IRON,METAL)
		box(0.47,0.44,0.943,0.33,0.249,0.099,LIGHT,LIT)
		box(-0.266,-0.33,0.74,0.91,1.92,0.099,IRON)
		box(-0.266,-0.34,0.798,0.803,1.89,0.064,Color("704639"))
		box(-0.266,0.036,0.838,0.693,0.927,0.033,LIGHT,LIT)
		for y in [0.24,-0.149]:
			box(-0.266,y,0.865,0.711,0.048,0.023,IRON)
		box(-0.266,0.036,0.865,0.044,0.929,0.031,IRON)
		box(0.011,-0.613,0.875,0.052,0.263,0.101,BRASS,METAL)
		box(-0.249,-1.251,0.842,0.986,0.095,0.291,stone)
		var blue := Color("345c7a")
		box(0.484,-0.613,0.828,0.512,1.31,0.258,blue,METAL)
		box(0.484,0.046,0.838,0.538,0.063,0.271,STEEL,METAL)
		for y in [-0.386,-0.919]:
			box(0.479,y,0.958,0.458,0.489,0.022,IRON,METAL)
			box(0.479,y,0.979,0.385,0.381,0.017,BONE)
			box(0.477,y+0.099,0.991,0.322,0.072,0.013,IRON)
			box(0.425,y-0.058,0.991,0.182,0.134,0.013,STEEL)
		# A warm bay above a braced sash, under the pole. Its flank
		# remains inset even at the narrowest cam turn.
		for end in [-1,1]:
			beam(Vector3(0.759,-1.17,end*0.44),Vector3(0.948,-0.62,end*0.44),0.075,0.06,BRASS)
		box(-0.273,0.561,0.852,1.02,0.122,0.281,Color("eda752"),LIT)
		# Three deep window lights and angled returns, on the east wall.
		for panel in [-1,0,1]:
			var pane := Basis(Vector3.UP,PI/2+panel*0.61)
			var distance := 0.931 if panel==0 else 0.796
			var w := 0.70 if panel==0 else 0.51
			space = Transform3D(pane,Vector3(distance,0,-0.109-panel*0.56))
			box(0,-0.06,-0.101,w,2.26,0.174,stone)
			box(0,0.02,-0.003,w-0.056,1.87,0.056,IRON)
			box(0,0.021,0.031,w-0.122,1.68,0.025,LIGHT,LIT)
			for bar in [-0.29,0.54]:
				box(0,bar,0.051,w-0.07,0.068,0.024,IRON)
			for sill in [-1.1,1.015]:
				box(0,sill,-0.048,w,0.13,0.221,BONE)
		space = Transform3D.IDENTITY

	func condenser(size: Vector3, intake := false, rear := false):
		var w := size.x
		var d := size.z
		var h := size.y
		space.origin = Vector3.DOWN*h*0.5
		# Independent corner posts protect two banks of recessed louvers.
		box(0,0.10,0,w,0.20,d,EDGE,METAL)
		box(0,0.22,0,w-0.06,0.04,d-0.06,STEEL,METAL)
		box(0,h*0.5,0,w-0.18,h-0.30,d-0.45 if intake else d-0.18,BLACK)
		for direction in 4:
			space.basis = Basis(Vector3.UP,direction*PI/2)
			var width := w if direction%2==0 else d
			var depth := d if direction%2==0 else w
			var front := depth*0.5
			var recess := intake and direction==0
			if recess:
				# Deep return at the blind side. Fewer, thicker vanes read
				# from the street. The upper lip stays inside the cover box.
				box(0,h-0.505,front-0.151,w-0.28,0.57,0.112,EDGE,METAL)
				for i in 10:
					box((i-4.5)*0.339,h-0.57,front-0.098,0.118,0.412,0.19,BONE,METAL)
			for post in [-1,0,1]:
				var x: float = post*(width*0.5-0.064)
				box(x,h*0.5,front-0.061,0.125,h-0.29,0.12,IRON,METAL)
				box(x+0.038,h*0.5,front-0.007,0.018,h-0.35,0.014,STEEL,METAL)
			var bank := h-1.185 if recess else h-0.58
			var slats := maxi(4,roundi(bank/(0.243 if recess else 0.134)))
			var step := bank/slats
			for i in slats:
				box(0,0.34+i*step,front-(0.134 if recess else 0.062),width-0.24,step*0.39,0.096,
					Color("535e64") if i%5 else Color("4c575c"),METAL,Basis(Vector3.RIGHT,-0.32))
			# Bolted maintenance tag, below the lip.
			box(width*0.30,h-0.53,front-0.006,0.40,0.22,0.012,BONE)
			var tag := front-0.001 if intake else front
			box(width*0.30,h-0.47,tag,0.37,0.057,0.001,Color("894a31"))
			box(width*0.27,h-0.58,tag,0.19,0.024,0.001,IRON)
		space.basis = Basis.IDENTITY
		if intake:
			# Painted channel at the blind corner. Stay inside the enclosure.
			for s in [-1,1]:
				var x: float = (w*0.5-0.14)*s
				box(x,h*0.5,d*0.5-0.038,0.17,h-0.49,0.065,Color("8c633c"),METAL)
				for y in [0.39,h-0.41]:
					box(x,y,d*0.5-0.025,0.22,0.181,0.05,BONE,METAL)
			box(0,h-0.35,d*0.5-0.032,w-0.38,0.12,0.064,BRASS,METAL)
		box(0,h-0.19,0,w,0.165,d,IRON,METAL)
		box(0,h-0.108,0,w-0.08,0.058,d-0.08,Color("b2aa99"),METAL)
		for edge in [-1,1]:
			for n in 8:
				var x: float = (n-3.5)*0.43
				if absf(x)>w*0.5-0.25: continue
				box(x,h-0.061,edge*(d*0.5-0.135),0.18,0.017,0.07,IRON,METAL)
			box(edge*(w*0.5-0.12),h-0.073,0,0.08,0.023,d-0.44,IRON,METAL)
		for x in [-1,1]:
			for z in [-1,1]:
				var p := Vector3(x*(w*0.5-0.15),h-0.068,z*(d*0.5-0.15))
				drum(p,0.081,0.028,EDGE)
				drum(p+Vector3.UP*0.029,0.049,0.038,BONE,METAL,6)
		if rear:
			# The other machine on the block has a flat weather hood, in
			# place of the open wheel at the blind corner.
			box(0,h-0.063,0,w-0.32,0.053,d-0.41,Color("474e53"),METAL)
			for side in [-1,1]:
				box(0,h-0.03,side*1.09,w-0.76,0.054,0.62,IRON,METAL)
				for i in 13:
					box((i-6)*0.241,h-0.014,side*1.09,0.118,0.028,0.49,Color("716c64"),METAL)
			return
		var r := minf(w,d)*0.397
		drum(Vector3.UP*(h-0.071),r+0.05,0.027,BLACK,METAL,32)
		hoop(Vector3.UP*(h-0.053),r+0.05,0.051,BRASS)
		for i in 6:
			var axes := Basis(Vector3.UP,i*TAU/6)
			var blade := axes*Vector3(r*0.49,h-0.05,r*0.119)
			box(blade.x,blade.y,blade.z,r*0.65,0.011,r*0.278,Color("775739") if intake else Color("41494c"),METAL,axes)
			var spine := axes*Vector3(r*0.53,h-0.026,0)
			box(spine.x,spine.y,spine.z,r*0.92,0.025,0.039,STEEL,METAL,axes)
		for i in range(2,9):
			hoop(Vector3.UP*(h-0.019),r*i/8,0.025,Color("7b807e"))
		drum(Vector3.UP*(h-0.026),r*0.18,0.052,BRASS)
		drum(Vector3.UP*(h-0.013),r*0.073,0.026,IRON,METAL,6)


	func facade(parent: Node3D, at: Vector3, turn: float, material: ShaderMaterial) -> MeshInstance3D:
		var model := MeshInstance3D.new()
		model.position = at
		model.rotation.y = turn
		model.mesh = build()
		model.material_override = material
		model.visibility_range_end = 80
		parent.add_child(model)
		return model

	func notice(parent: Node3D,at: Vector3,heading: String,width: float,height: float,tint: Color):
		# Lettering is fixed to the sign. No billboards or screen-space decoration.
		var line := Label3D.new()
		line.position = at
		line.text = heading
		line.font_size = 48
		line.outline_size = 0
		line.modulate = tint
		var length := 1
		for row in heading.split("\n"):
			length = maxi(length,row.length())
		line.pixel_size = minf(width/(length*31.5),height/(64.0*heading.get_slice_count("\n")))
		line.double_sided = false
		line.visibility_range_end = 53
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(line)

	func spill(parent: Node3D,at: Vector3,energy := 1.35):
		var light := OmniLight3D.new()
		light.position = at
		light.light_color = Color("ffca8e")
		light.omni_range = 4.8
		light.omni_attenuation = 1.15
		light.light_energy = energy
		light.distance_fade_enabled = true
		light.distance_fade_begin = 40
		light.distance_fade_length = 10
		parent.add_child(light)

	func poster(x: float,y: float,z: float,crossed := true):
		box(x,y,z,1.05,1.30,0.03,Color("998b77"))
		box(x+0.04,y+0.08,z+0.022,1.01,1.18,0.028,Color("d4c8a8"))
		var p := Vector3(x+0.04,y+0.09,z+0.052)
		for side in [-1,1]:
			for i in 8:
				var a := i/8.0
				var b := (i+1)/8.0
				beam(p+Vector3(0.81*(a-0.5),side*0.22*sin(a*PI),0),
					p+Vector3(0.81*(b-0.5),side*0.22*sin(b*PI),0),0.066,0.023,IRON,0)
		drum(p,0.156,0.022,IRON,0,16,Basis(Vector3.RIGHT,PI*0.5))
		drum(p+Vector3(0.04,0.07,0.02),0.046,0.023,BONE,0,8,Basis(Vector3.RIGHT,PI*0.5))
		if crossed:
			beam(p+Vector3(-0.34,0.53,0.06),p+Vector3(0.31,-0.52,0.06),0.082,0.034,Color("883020"),0)
		box(x+0.27,y-0.53,z+0.041,0.35,0.13,0.02,Color("b4ab96"))

	func _newsstand(x: float, z: float):
		var blue := Color("365877")
		box(x,0.11,z,0.89,0.22,0.61,IRON,METAL)
		box(x,0.80,z,0.84,1.28,0.59,blue,METAL)
		box(x,1.48,z,0.90,0.10,0.63,STEEL,METAL)
		box(x-0.19,1.73,z,0.39,0.42,0.54,blue,METAL)
		box(x-0.19,1.78,z+0.28,0.28,0.19,0.035,BONE)
		box(x-0.19,1.79,z+0.31,0.12,0.046,0.033,IRON)
		for i in 2:
			var y := 0.51+i*0.6
			box(x,y,z+0.297,0.74,0.54,0.067,IRON,METAL)
			box(x,y,z+0.34,0.62,0.45,0.023,BONE,PANE)
			box(x,y+0.14,z+0.36,0.53,0.072,0.017,IRON)
			box(x-0.12,y-0.051,z+0.36,0.26,0.20,0.017,STEEL)
			for line in 4:
				box(x+0.13,y+0.026-line*0.05,z+0.36,0.18,0.023,0.017,IRON)

	func _bay(x: float, y: float, lit: bool):
		var old := space
		for panel in [-1,0,1]:
			var skew: float = 0.78*panel
			var w := 1.13 if panel==0 else 0.84
			var depth := -0.074 if panel==0 else -0.369
			space = old * Transform3D(Basis(Vector3.UP,skew),Vector3(x+0.858*panel,y,depth))
			box(0,0, -0.15,w,2.62,0.22,Color("a2957e"))
			box(0,0.13,-0.026,w-0.12,1.96,0.09,IRON)
			box(0,0.13,0.022,w-0.24,1.76,0.033,LIGHT if lit else GLASS,LIT if lit else PANE)
			for ybar in [-1.21,-0.94,1.16,1.28]:
				box(0,ybar,0.01,w+0.04,0.084,0.094,BONE)
			for side in [-1,1]:
				box(side*(w*0.5-0.058),0.05,0.001,0.106,2.21,0.115,BONE)
			box(0,0.39,0.04,w-0.17,0.073,0.038,IRON)
			for slat in 4:
				box(0,0.93-slat*0.071,0.045,w-0.18,0.047,0.03,Color("8b7a65"))
		space = old
		box(x,y,-0.54,1.75,2.52,0.58,Color("8e887a"))
		box(x,y+1.37,-0.44,2.69,0.11,0.79,IRON,METAL)

	func apartment():
		# Seven-metre infill lot closes an unlinked edge. The nearest trim
		# stays outside the pavement, even at the angled window cheeks.
		box(0,-0.65,-3.48,6.98,1.30,6.94,Color("514f4e"))
		box(0,4.33,-4.02,6.98,8.66,5.92,Color("857e73"))
		box(0,1.54,-1.04,6.94,3.06,0.24,Color("855247"),BRICK)
		box(0,0.23,-0.91,6.96,0.46,0.23,Color("716c63"))
		box(0,0.53,-0.87,6.96,0.096,0.19,BONE)
		box(0,3.04,-0.78,6.98,0.24,0.58,BONE)
		box(0,5.92,-0.77,6.98,0.19,0.55,BONE)
		for level in 2:
			for side in [-1,1]:
				_bay(side*1.92,4.48+level*2.83,side==-1 or level==1)
		for i in 3:
			box(0,8.75+i*0.114,-3.51,6.96,0.145,6.76+0.067*i,BONE if i==1 else IRON)
		box(1.79,9.37,-3.1,1.35,0.76,1.59,Color("765247"),BRICK)
		box(1.79,9.83,-3.1,1.57,0.16,1.81,IRON,METAL)
		# X-bracing runs to four anchor plates per floor, clear of windows.
		for level in [4.48,7.31]:
			for side in [-1,1]:
				var x: float = 0.44*side
				beam(Vector3(-x,level-1.06,-0.80),Vector3(x,level+1.06,-0.80),0.13,0.15,IRON)
				for row in [-1,1]:
					var y: float = level+1.06*row
					box(x,y,-0.84,0.30,0.33,0.34,IRON,METAL)
					drum(Vector3(x,y,-0.65),0.072,0.069,STEEL,METAL,6,Basis(Vector3.RIGHT,PI*0.5))
		box(-1.46,1.45,-0.785,1.85,2.88,0.32,IRON)
		for side in [-1,1]:
			var x: float = -1.46+side*0.34
			box(x,1.48,-0.60,0.65,2.41,0.071,Color("68483b"))
			box(x,1.98,-0.55,0.49,0.97,0.04,LIGHT,LIT)
			box(-1.46+side*0.12,1.24,-0.51,0.055,0.29,0.04,BRASS,METAL)
			box(-1.46+side*0.84,1.52,-0.53,0.24,3.03,0.65,BONE)
		for step in 2:
			box(-1.46,step*0.15+0.075,-0.39,1.44,0.15,0.72-step*0.31,Color("938775"))
		box(-0.56,2.39,-0.25,0.25,0.46,0.34,IRON,METAL)
		box(-0.56,2.37,-0.21,0.28,0.29,0.36,LIGHT,LIT)
		poster(0.51,1.87,-0.905)
		box(2.28,2.32,-0.847,1.81,0.55,0.13,BONE)
		_newsstand(2.18,-0.46)
		# A cast hydrant, pressure cap and weathered screw handles on the return.
		var red := Color("943829")
		drum(Vector3(-3.013,0.131,-0.362),0.271,0.262,IRON)
		drum(Vector3(-3.013,0.578,-0.362),0.194,0.771,red)
		for y in [0.32,0.84]:
			drum(Vector3(-3.013,y,-0.362),0.228,0.074,IRON)
		globe(Vector3(-3.013,0.921,-0.362),0.206,0.159,red,true)
		drum(Vector3(-3.013,1.095,-0.362),0.078,0.12,BRASS,METAL,6)
		for s in [-1,1]:
			drum(Vector3(-3.013+s*0.213,0.652,-0.362),0.111,0.197,red,METAL,12,Basis(Vector3.BACK,PI/2))
			drum(Vector3(-3.013+s*0.32,0.652,-0.362),0.094,0.053,BRASS,METAL,6,Basis(Vector3.BACK,PI/2))

	# Rail sheds, court banners and the pier crane share the city's bolted
	# suspension fittings. Feet, enemies and their near space cut them away.
	func girder(from: float,to: float,z: float):
		var n := ceili(absf(to-from)/1.42)
		var pitch := (to-from)/n
		for y in [5.89,6.67]:
			beam(Vector3(from,y,z),Vector3(to,y,z),0.127,0.225,IRON)
			beam(Vector3(from,y+0.058,z),Vector3(to,y+0.058,z),0.044,0.264,STEEL)
		for i in n:
			var x := from+i*pitch
			beam(Vector3(x,5.92,z),Vector3(x+pitch*0.5,6.64,z),0.091,0.093,IRON)
			beam(Vector3(x+pitch*0.5,6.64,z),Vector3(x+pitch,5.92,z),0.091,0.093,IRON)
			box(x,5.892,z,0.18,0.253,0.292,BRASS,METAL)
			box(x,6.668,z,0.18,0.253,0.292,BRASS,METAL)
			drum(Vector3(x,5.89,z+0.16),0.055,0.054,BONE,METAL,6,Basis(Vector3.RIGHT,PI/2))

	func lantern(x: float,y: float,z: float,glow: Color):
		drum(Vector3(x,y+0.39,z),0.095,0.31,BRASS,METAL,10)
		drum(Vector3(x,y+0.21,z),0.24,0.18,IRON,METAL,12)
		drum(Vector3(x,y+0.087,z),0.433,0.09,IRON,METAL,12)
		drum(Vector3(x,y,z),0.314,0.104,BRASS,METAL,12)
		globe(Vector3(x,y-0.13,z),0.236,0.31,glow)
		drum(Vector3(x,y-0.125,z),0.241,0.17,glow,6,12)

	func loading_bay():
		# Two separate trussed outriggers. The open gap admits the north ramp.
		for s: int in [-1,1]:
			var end := 10.8*s
			var start := 24.3*s
			var z := 1.2 if s<0 else 3.9
			girder(start,end,z)
			beam(Vector3(start,9.61,z),Vector3(end,6.68,z),0.096,0.09,IRON)
			beam(Vector3(start,9.35,z),Vector3(17*s,6.68,z),0.072,0.076,IRON)
			box(end,6.3,z,0.54,0.96,0.54,Color("967151"),METAL)
			for y in [5.88,6.69]:
				box(end,y,z,0.63,0.082,0.63,IRON,METAL)
			lantern(end,5.33,z,Color("ffb75b"))
			# A winch drum, paired wire ropes and sheave, clear of every route.
			var x := end+2.53*s
			for i in [-1,1]:
				drum(Vector3(x,6.34,z+i*0.29),0.567,0.12,Color("88634a"),METAL,16,Basis(Vector3.RIGHT,PI/2))
				box(x+i*0.27,5.33,z,0.062,1.4,0.075,IRON,METAL)
			drum(Vector3(x,6.34,z),0.48,0.55,IRON,METAL,16,Basis(Vector3.RIGHT,PI/2))
			drum(Vector3(x,6.34,z+0.364),0.27,0.086,IRON,METAL,10,Basis(Vector3.RIGHT,PI/2))
			drum(Vector3(x,6.34,z+0.426),0.124,0.069,BONE,METAL,6,Basis(Vector3.RIGHT,PI/2))
			box(x,4.41,z,1.13,0.58,0.57,IRON,METAL)
			for j in [-1,0,1]:
				box(x+j*0.31,4.41,z+0.31,0.144,0.499,0.067,BRASS,METAL,Basis(Vector3.BACK,0.29))
			for i in 3:
				preload("res://rain.gd")._parrot(self,Vector3(end+s*(3.8+i*0.55),6.753,z),i==1)
			beam(Vector3(start,5.5,z),Vector3(x,5.47,z),0.061,0.061,IRON)

	func pennant(x: float,z: float,court: bool):
		var ink := Color("54314c") if court else Color("335454")
		var brass := Color("be9457")
		for s in [-1,1]:
			box(x+0.81*s,6.83,z,0.088,1.16,0.085,IRON,METAL)
			box(x+1.13*s,6.32,z,0.089,0.254,0.154,BRASS,METAL)
		box(x,6.31,z,2.26,0.113,0.156,BRASS,METAL)
		box(x,5.23,z,1.82,2.05,0.085,ink)
		for s in [-1,1]:
			box(x+0.84*s,5.23,z+0.06,0.059,2.02,0.043,brass,METAL)
			box(x,5.23+s*0.945,z+0.06,1.72,0.045,0.043,brass,METAL)
		if court:
			beam(Vector3(x-0.696,5.38,z+0.09),Vector3(x+0.667,5.72,z+0.09),0.113,0.074,BONE)
			box(x,5.184,z+0.072,0.12,1.1,0.09,BRASS,METAL)
			box(x,4.619,z+0.072,0.72,0.091,0.084,BRASS,METAL)
			for s in [-1,1]:
				var y: float = 5.09+s*0.15
				for h in [-1,1]:
					beam(Vector3(x+0.514*s,y+0.422,z+0.09),Vector3(x+0.514*s+0.172*h,y,z+0.09),0.037,0.05,BONE)
				box(x+0.514*s,y,z+0.08,0.437,0.121,0.067,brass)
		else:
			poster(x,5.1,z+0.078,false)

	func tram_tie():
		# Follow the track approach. The live strip crossing stays clear.
		for s in [-1,1]:
			var x: float = -2.45+0.84*s
			var start := Vector3(x,5.81,-24.2)
			for i in 16:
				var z := -24.2+(i+1)*1.47
				var end := Vector3(x+smoothstep(-11,-2,z)*7.6,5.81-0.46*sin(i*PI/8),z)
				beam(start,end,0.041,0.041,IRON,CABLE)
				start = end
		# The split contact line on the shelter approach ends at
		# the far pylon, off the luminous face of the notice.
		beam(Vector3(-21.23,6.39,-16.5),Vector3(-2.45,5.93,-20.78),0.087,0.087,IRON,CABLE)
		beam(Vector3(-21.23,6.39,-16.5),Vector3(-2.45,5.84,-20.78),0.032,0.032,BRASS,CABLE)
		for z in [-20.78,-8.5]:
			beam(Vector3(-24.05,7.33,z),Vector3(-1.8,5.91,z),0.044,0.046,IRON,CABLE)
			beam(Vector3(-1.8,5.91,z),Vector3(24.05,7.33,z),0.044,0.046,IRON,CABLE)
			for s in [-1,1]:
				var x: float = -2.45+0.84*s+smoothstep(-11,-2,z)*7.6
				for j in 4:
					drum(Vector3(x,5.64+j*0.129,z),0.129,0.073,BONE if j%2==0 else IRON,METAL,8)
			lantern(-10.42,5.9,z,BONE)

	func dressing_line(court: bool):
		for s: int in [-1,1]:
			if court:
				# A stepped return hangs between the entry pylons. The raised
				# fins point back to the skyline even when the roof cuts away.
				# The short central span is offset toward the camera so the
				# fins project between the two fields on the west approach.
				var end := 2.56+2.06*s
				var rail_z := -4.85
				var gold := Color("dcac68")
				var dark := Color("382934")
				beam(Vector3(24.15*s,9.5,rail_z),Vector3(end,7.3,rail_z),0.079,0.093,IRON)
				beam(Vector3(end,7.3,rail_z),Vector3(2.56,6.75,rail_z),0.064,0.084,BRASS)
				for i in range(-2,3):
					var x := end+i*0.54
					var h := 3.95-absf(i)*0.74
					box(x,5.88,rail_z,0.501,h,0.49,dark,METAL)
					box(x,5.89,rail_z+0.27,0.27,h-0.18,0.097,gold,METAL)
					box(x,5.89,rail_z+0.336,0.079,h-0.38,0.044,BONE,METAL)
					box(x,5.89-h*0.5,rail_z+0.02,0.489,0.098,0.53,BRASS,METAL)
				box(end,6.59,rail_z+0.398,2.98,0.13,0.19,IRON,METAL)
				box(end,6.37,rail_z+0.398,2.98,0.087,0.18,BRASS,METAL)
				drum(Vector3(end,6.45,rail_z+0.55),0.36,0.18,dark,METAL,8,Basis(Vector3.RIGHT,PI/2))
				box(end,6.45,rail_z+0.66,0.31,0.31,0.111,gold,METAL,Basis(Vector3.BACK,PI/4))
			var z := 1.03 if court else 3.19
			var anchor := Vector3(24.15*s,8.49,z)
			var knot := Vector3(12.86*s,7.32,z)
			beam(anchor,knot,0.086,0.094,IRON)
			beam(knot,Vector3(0,6.67,z),0.062,0.068,IRON)
			pennant(knot.x,z,court)
			lantern(s*15.51,7.02,z,LIGHT)

	func ferry_sign(x: float,z: float):
		# Port-side ferry emblem. Suspension eyes clip to the lamp line. All
		# paint, glazing and fittings share the same protected overhead batch.
		var sign := Transform3D(Basis(Vector3.UP,0.394)*Basis(Vector3.RIGHT,-0.30),Vector3(x,4.993,z))
		for side in [-1,1]:
			var at := sign*Vector3(1.14*side,1.014,0)
			var y := 6.90+(x-at.x)*(1.71/12.79 if side<0 else 0.23/11.21)
			beam(Vector3(at.x,y,z),at,0.073,0.096,IRON)
			box(at.x,at.y,at.z,0.204,0.175,0.153,BRASS,METAL)
		var saved := space
		space = saved*sign
		var ink := Color("1c414b")
		var white := Color("e0dac3")
		box(0,0,0,3.33,2.03,0.175,IRON,METAL)
		box(0,0,0.095,3.245,1.958,0.048,BRASS,METAL)
		box(0,0,0.128,3.12,1.828,0.041,ink,METAL)
		for side in [-1,1]:
			for j in 3:
				box(1.345*side,0.303-j*0.187,0.167,0.245-j*0.062,0.094,0.033,BRASS,METAL)
			for y in [-0.827,0.827]:
				drum(Vector3(1.46*side,y,0.164),0.057,0.044,white,METAL,8,Basis(Vector3.RIGHT,PI/2))
		box(-0.145,0.521,0.182,0.474,0.393,0.04,Color("d17a49"),LIT)
		box(-0.145,0.708,0.214,0.567,0.081,0.047,white)
		box(-0.079,0.203,0.196,1.39,0.395,0.044,white)
		for i in 4:
			box(-0.538+i*0.302,0.214,0.227,0.175,0.167,0.037,ink)
		for i in 4:
			box(0,-0.078-i*0.085,0.187,1.983-i*0.19,0.089,0.046,white,LIT)
		for i in 12:
			var a := Vector3(i*0.176-1.056,-0.581+sin(i*PI*0.5)*0.061,0.196)
			var b := Vector3(a.x+0.176,-0.581+sin((i+1)*PI*0.5)*0.061,0.196)
			beam(a,b,0.081,0.041,BONE)
		space = saved

	func pier_line():
		ferry_sign(-11.21,5.7)
		# Small semaphore flags and an amber dock lantern. The far side remains
		# open toward the weather and never marks the legal extraction circle.
		for s: int in [-1,1]:
			var z := 5.7
			var line := Vector3(11.21*s,6.9,z)
			beam(Vector3(24*s,8.61,z),line,0.072,0.074,IRON)
			beam(line,Vector3(0,6.67,z),0.051,0.047,IRON)
			lantern(line.x,6.39,z,Color("f4bd74"))
			for j in 3:
				var x: float = s*(13.18+1.42*j)
				var y := 6.54+j*0.18
				box(x,y,z,1.072,1.16,0.06,[Color("863e35"),Color("44656b"),Color("2f4656")][j])
				box(x,y,z+0.049,1.068,0.205,0.047,BONE)
				if j==1:
					box(x,y,z+0.051,0.195,1.153,0.049,BONE)

static func crossarms(root: Node3D, recipe: Dictionary, material: ShaderMaterial):
	var designs := {1:"Streetcar",2:"Petition",3:"Hoist",5:"Scales",6:"Quayside"}
	for i in designs:
		var pad: Dictionary = recipe.surfaces[i]
		var kit := Kit.new()
		match i:
			1: kit.tram_tie()
			2,5: kit.dressing_line(i==5)
			3: kit.loading_bay()
			6: kit.pier_line()
		var model := kit.facade(root,Vector3(pad.x,pad.y,pad.z)/256.0,0,material)
		model.name = designs[i]
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i==3:
			kit.spill(model,Vector3(-10.8,5.19,1.2),3.9)
			kit.spill(model,Vector3(10.8,5.19,3.9),3.9)
			for lamp: OmniLight3D in model.find_children("*","OmniLight3D",true,false):
				lamp.omni_range = 9.1
				lamp.light_color = Color("ffb15e")
				lamp.light_volumetric_fog_energy = 1.63

# Recessed, non-emissive civic notices, legible from the approach,
# inset in different ground materials. All lettering is world-locked.
static func city_marks(root: Node3D, recipe: Dictionary, material: ShaderMaterial):
	var marks := [
		[0,-12.1,-9.7,"PRIVACY BY APPOINTMENT",7.76],
		[1,7.18,-11.9,"THE CITY SEES FOR YOU",6.43],
		[2,2.25,-5.38,"PUBLIC SPACE   /   PRIVATE SIGNAL",9.8],
		[3,-7.41,-1.87,"NO LOITERING",4.21],
		[4,-5.93,5.95,"ALWAYS OFFLINE",4.97],
		[5,0.0,-6.99,"REBUILD AUTHORITY",5.96],
		[6,0.0,-6.23,"GOLD IN PEACE   /   DATA IN WAR",8.63]]
	for row in marks:
		var pad: Dictionary = recipe.surfaces[row[0]]
		var at := Vector3(pad.x,pad.y,pad.z)/256.0+Vector3(row[1],0,row[2])
		var tag := Kit.new()
		var width: float = row[4]
		var brass := Color("cbad77") if row[0] in [2,5,6] else Color("a29679")
		tag.box(0,0.015,0,width+0.15,0.019,1.09,Kit.IRON,Kit.METAL)
		tag.box(0,0.028,0,width,0.009,0.944,brass,Kit.METAL)
		tag.box(0,0.035,0,width-0.094,0.004,0.867,Color("30403e"),Kit.METAL)
		for side in [-1,1]:
			for end in [-1,1]:
				tag.drum(Vector3(side*(width*0.5-0.16),0.038,end*0.311),0.056,0.005,brass,Kit.METAL,6)
		var inlay := tag.facade(root,at,0,material)
		inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tag.notice(inlay,Vector3.UP*0.042,row[3],width-0.53,0.75,brass)
		var letters := inlay.get_child(0) as Label3D
		letters.rotation.x = -PI/2

# The live Scene still owns the size, scale, gate and visibility of each solid.
# Match in XZ, using the floor metadata because the very first frame can be cut.
static func dress(city, material: Material):
	var cache := {}
	var by_center := {}
	var trims := {}
	var civic: bool = city._world.recipe.has("strips")
	for solid in city._world.recipe.solids:
		var center := Vector3(solid.x0+solid.x1,2*solid.y0,solid.z0+solid.z1)/512.0
		by_center[center] = solid
	for box: MeshInstance3D in city._solids:
		var center := Vector3(box.position.x,box.get_meta("ground"),box.position.z)
		var solid: Dictionary = by_center.get(center,{})
		if solid.get("kind","") not in ["mount","column"]:
			continue
		var size: Vector3 = box.mesh.size
		var style: String = solid.surface if solid.kind=="mount" else ""
		var intake: bool = civic and solid.id=="64"
		var stamp := ""
		if civic and style in ["21","22","23"]:
			for socket in city._world.recipe.sockets:
				if socket.get("mount","") != solid.id:continue
				if style=="21" and socket.sensor=="dome":style = "office"
				for strip in city._world.recipe.strips:
					if strip.reader==socket.id:stamp=strip.id
				break
		if civic:
			var stone: bool = solid.surface in ["23","26","27"]
			var plaza: bool = style=="23"
			var trim := [size,stone,intake,plaza]
			if not trims.has(trim):
				var kit := Kit.new()
				kit.apron(size,stone,intake,plaza)
				trims[trim] = kit.build()
			var apron := MeshInstance3D.new()
			apron.name = "Apron"+solid.id
			apron.position = center
			apron.mesh = trims[trim]
			apron.material_override = material
			apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			apron.visibility_range_end = 58
			city._weather.add_child(apron)
		var rear: bool = civic and solid.id=="41"
		var tied: bool = style=="23" and not stamp.is_empty()
		var key := [size,style,intake,rear,tied]
		if not cache.has(key):
			var kit := Kit.new()
			match style:
				"office": kit.corner_office()
				"21" when size==Vector3(2,3,2): kit.watch_cabinet()
				"22": preload("res://transit.gd").shelter(kit,civic)
				"23": preload("res://plaza.gd").plinth(kit,civic,tied)
				_: kit.condenser(size,intake,rear)
			cache[key] = kit.build()
		var panel := MeshInstance3D.new()
		panel.mesh = cache[key]
		panel.material_override = material
		box.layers = 0
		box.add_child(panel)
		if style=="office":
			Kit.new().notice(panel,Vector3(0,0.923,0.922),"EVERY STEP\nACCOUNTED FOR",1.61,0.514,Kit.LIGHT)
			Kit.new().spill(panel,Vector3(0.40,0.41,1.24),1.77)
		if stamp and style=="22":
			Kit.new().notice(panel,Vector3(0.95,0.171,0),stamp,1.5,0.782,Kit.LIGHT)
			panel.get_child(-1).rotation.y = PI/2
		if civic and style=="23":
			for socket in city._world.recipe.sockets:
				if socket.get("mount","")==solid.id:
					Kit.new().notice(panel,Vector3(0,-0.598,0.939),socket.id,1.09,0.327,Kit.IRON)
					break
		if style=="22":
			Kit.new().notice(panel,Vector3(0,-0.32,0.945),"THE CITY\nSEES\nFOR YOU",1.56,1.33,Kit.IRON)
	preload("res://transit.gd").wires(Kit.new(),city._weather,city._world.recipe.surfaces[1],material)
	var recipe: Dictionary = city._world.recipe
	if civic:
		preload("res://plaza.gd").keyway(Kit.new(),Kit.new(),city._weather,recipe,material)
		city_marks(city._weather,recipe,material)
	for index in [2,5]:
		if civic:
			for west_wall in [true,false]:
				preload("res://plaza.gd").wing(Kit.new(),city._weather,recipe.surfaces[index],material,index==5,west_wall)
		preload("res://plaza.gd").portico(Kit.new(),city._weather,recipe.surfaces[index],material,index==5)
	preload("res://plaza.gd").medallion(Kit.new(),city._weather,recipe,material)
	for offset in [-7,7]:
		preload("res://rain.gd").works(Kit.new(),city._weather,recipe.surfaces[3],material,false,offset)
	preload("res://rain.gd").works(Kit.new(),city._weather,recipe.surfaces[4],material,true,0)
	preload("res://quay.gd").memorial(Kit.new(),city._weather,recipe.surfaces[6],material)
	preload("res://quay.gd").spire(Kit.new(),city._weather,recipe.surfaces[6],material)
	var house := Kit.new()
	house.apartment()
	var pad: Dictionary = city._world.recipe.surfaces[0]
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var building := house.facade(city._weather,hub+Vector3.FORWARD*24,0,material)
	house.spill(building,Vector3(-0.61,2.31,-0.09))
	house.notice(building,Vector3(2.28,2.32,-0.77),"CIVIC WATCH",1.71,0.46,Kit.IRON)
	var west := MeshInstance3D.new()
	west.mesh = building.mesh
	west.material_override = material
	west.position = hub+Vector3.LEFT*24
	west.rotation.y = PI/2
	west.visibility_range_end = 80
	city._weather.add_child(west)
	house.spill(west,Vector3(-0.61,2.31,-0.09))
	house.notice(west,Vector3(2.28,2.32,-0.77),"PRIVATE VIEW",1.71,0.46,Kit.IRON)
	for side in [-1,1]:
		var corner := MeshInstance3D.new()
		corner.mesh = building.mesh
		corner.material_override = material
		corner.position = hub+Vector3(14*side,0,-24)
		corner.visibility_range_end = 80
		city._weather.add_child(corner)
		house.spill(corner,Vector3(-0.61,2.31,-0.09))
		house.notice(corner,Vector3(2.28,2.32,-0.77),"CIVIC WATCH",1.71,0.46,Kit.IRON)
