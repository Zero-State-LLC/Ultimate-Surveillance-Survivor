extends Node3D
## R2-STREET · A03–05 A07 A14. Hardware is on a solid, controls are on the
## ground. One opaque batch per housing, shared across stations of its kind.
const Kit := preload("res://street_detail.gd").Kit
const IRON := Color("26323a")
const ENAMEL := Color("e7d9b8")
const BRASS := Color("bc884b")
const INK := Color("101820")
const LIGHT := Color("4ce2ed")
const ACTIVE := Color("ffb238")
const MINT := Color("60f1c3")
const FRONT := Basis(Vector3.RIGHT,PI/2)
var _paints := {}
var _stations := {}
var _lenses := {}
var _housings := {}
var _box := BoxMesh.new()
var _iris := SphereMesh.new()

func _part(parent: Node3D, label: String, mesh: Mesh, at := Vector3.ZERO, size := Vector3.ONE, tint := Color.WHITE) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	if not _paints.has(tint):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = tint
		paint.vertex_color_use_as_albedo = tint == Color.WHITE
		paint.metallic = 0.21
		paint.roughness = 0.4
		if tint in [LIGHT,ACTIVE,MINT]:
			paint.emission_enabled = true
			paint.emission = tint
			paint.emission_energy_multiplier = 1.35
		_paints[tint] = paint
	item.material_override = _paints[tint]
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.position = at
	item.scale = size
	parent.add_child(item)
	return item

func _plinth(k: Kit):
	if _civic:
		# A heavy octagonal casting is still visible from the rear, or
		# through the edges of a projected field. Keep the core at its pad.
		k.drum(Vector3.UP*0.075,0.94,0.15,IRON,Kit.METAL,8)
		k.drum(Vector3.UP*0.19,0.84,0.10,BRASS,Kit.METAL,8)
		for side in 4:
			k.space.basis = Basis(Vector3.UP,side*PI/2)
			k.beam(Vector3(0,0.21,0.79),Vector3(0,0.49,0.44),0.17,0.26,BRASS)
			k.box(0,0.31,0.62,0.096,0.05,0.096,ENAMEL)
		k.space.basis = Basis.IDENTITY
	for i in 3:
		var w := 1.26-i*0.15
		k.box(0,0.08+i*0.15,0,w,0.15,w,BRASS if i==1 else IRON)
	k.box(0,0.93,0,0.67,1,0.67,INK)
	for side in 4:
		k.space.basis = Basis(Vector3.UP,side*PI/2)
		for x in [-0.37,0.37]:
			k.box(x,0.96,0.36,0.15,1.02,0.17,ENAMEL)
			k.box(x,0.96,0.455,0.064,0.98,0.035,BRASS)
		for x in [-0.24,0.24]:
			k.box(x,0.96,0.402,0.14,1.02,0.078,IRON)
		for y in [0.54,1.37]:
			k.box(0,y,0.42,0.61,0.17,0.061,IRON)
	k.space.basis = Basis.IDENTITY
	k.box(0,1.49,0,1.02,0.15,1.02,ENAMEL)
	k.box(0,1.61,0,0.91,0.10,0.91,BRASS)
	for i in 4:
		k.space.basis = Basis(Vector3.UP,i*PI/2)
		k.box(0.48,0.87,0.48,0.115,1.16,0.115,IRON,Kit.METAL)
		k.beam(Vector3(0.48,0.43,0.48),Vector3(0.585,0.19,0.585),0.13,0.14,BRASS)
		k.box(0.48,1.42,0.48,0.15,0.16,0.15,BRASS,Kit.METAL)
		for j in 3:
			k.box(0.48,0.68+j*0.16,0.48,0.143,0.04,0.143,ENAMEL,Kit.METAL)
	k.space.basis = Basis.IDENTITY

# An office window sees from below a dome. A reader clears the tram,
# while the stationary mast keeps its wheels down on the registered base.
const RISERS := {"storefront":0.0,"dome":0.26,"ornamentalCivic":0.57,"trafficReader":0.92,"mast":1.28}
var _civic := false

func _head(k: Kit, kind: String, rise: float):
	if rise>0.0:
		k.drum(Vector3(0,0.13,-0.42),0.388,0.26,IRON)
		k.drum(Vector3(0,rise*0.5,-0.42),0.17,rise,IRON)
		k.drum(Vector3(0,0.26,-0.42),0.21,0.076,BRASS)
		k.space.origin = Vector3.UP*rise
	# Cast-iron foot, neck and triangular gusset. Local +Z faces the pad.
	for row in [[0.09,0.37,0.18],[0.22,0.27,0.10],[0.88,0.14,1.24],[1.46,0.19,0.14]]:
		k.drum(Vector3(0,row[0],-0.42),row[1],row[2],IRON)
	for y in [0.30,1.08,1.54]:
		k.drum(Vector3(0,y,-0.42),0.18,0.063,BRASS)
	k.globe(Vector3(0,1.61,-0.42),0.13,0.25,IRON)
	k.beam(Vector3(0,0.75,-0.38),Vector3(0,1.30,0.36),0.14,0.14,IRON)
	k.box(0,1.32,0.087,0.22,0.19,1.11,ENAMEL)
	k.drum(Vector3(0,1.24,0.52),0.18,0.36,BRASS)
	var face := Vector3(0,0.85,0.74)
	match kind:
		"dome":
			k.globe(face,0.66,1.24,INK)
			k.drum(face+Vector3.DOWN*0.17,0.643,0.059,IRON,Kit.METAL,20)
			for i in 12:
				var a := i*TAU/12
				k.drum(face+Vector3(sin(a)*0.682,0.18,cos(a)*0.682),0.044,0.101,ENAMEL,Kit.METAL,6)
			k.globe(face+Vector3.UP*0.17,0.69,0.46,ENAMEL,true)
			k.drum(face+Vector3.UP*0.15,0.70,0.093,BRASS,Kit.METAL,16)
			k.drum(face+Vector3.UP*0.074,0.65,0.072,IRON,Kit.METAL,16)
		"ornamentalCivic":
			if _civic:
				# Scallops outside the plate read as a rosette at street scale.
				for petal in range(2,9):
					var a := petal*TAU/10
					k.drum(face+Vector3(sin(a)*0.77,cos(a)*0.77,-0.067),0.162,0.19,BRASS,Kit.METAL,8,FRONT)
			k.drum(face,0.788,0.24,BRASS,Kit.METAL,24,FRONT)
			for i in 8:
				var u := TAU*i/8
				k.drum(face+Vector3(sin(u)*0.723,cos(u)*0.723,0.09),0.05,0.12,ENAMEL,Kit.METAL,8,FRONT)
			k.drum(face+Vector3.BACK*0.13,0.715,0.025,Color("714728"),Kit.METAL,24,FRONT)
			k.drum(face+Vector3.BACK*0.13,0.66,0.044,IRON,Kit.METAL,16,FRONT)
			for i in 10:
				var a := TAU*i/10
				k.box(sin(a)*0.47,0.85+cos(a)*0.47,0.96,0.19,0.36,0.17,ENAMEL,Kit.METAL,Basis(Vector3.BACK,-a))
		"trafficReader":
			if _civic:
				# Tongue and split visor of the railway reader.
				for s in [-1,1]:
					k.box(s*0.53,0.57,1.41,0.62,0.126,0.44,INK)
					k.box(s*0.53,1.19,1.47,0.79,0.117,0.54,IRON)
					k.box(s*0.53,1.22,1.73,0.75,0.064,0.07,BRASS)
				k.box(0,0.85,1.41,0.136,0.65,0.16,INK)
			k.box(0,0.84,0.76,1.72,0.72,0.86,IRON)
			k.box(0,1.22,0.78,1.96,0.11,1.31,ENAMEL)
			for side in [-1,1]:
				k.box(side*0.929,0.854,0.825,0.14,0.67,1.12,BRASS)
				for col in 4:
					k.box(side*0.94,0.85,0.42+col*0.234,0.15,0.49,0.105,INK,Kit.METAL,Basis(Vector3.RIGHT,0.32))
				k.box(side*0.665,0.833,1.352,0.131,0.585,0.184,IRON)
			k.box(0,0.86,1.19,1.64,0.55,0.072,BRASS)
			k.box(0,0.86,1.24,1.45,0.44,0.082,INK)
			for x in [-0.78,0.78]:
				k.box(x,0.84,1.25,0.075,0.38,0.092,ENAMEL)
			return
		_:
			k.box(0,0.85,0.74,0.92,0.77,1.01,IRON)
			k.box(0,1.26,0.80,1.12,0.105,1.18,ENAMEL)
			for x in [-0.47,0.47]:
				for i in 4:
					k.box(x,0.91,0.44+i*0.16,0.055,0.34,0.072,BRASS)
			if kind=="storefront":
				if _civic:
					for s in [-1,1]:
						k.box(s*0.47,1.25,1.41,0.44,0.09,0.89,Color("315964"),Kit.METAL,Basis(Vector3.RIGHT,0.19))
						k.box(s*0.47,1.161,1.843,0.44,0.086,0.047,ENAMEL)
				# Raked hood, sunshades and rubber flex cable return to the shop wall.
				k.box(0,1.217,1.33,1.27,0.11,0.63,Color("355862"),Kit.METAL,Basis(Vector3.RIGHT,0.16))
				for s in [-1,1]:
					k.box(s*0.54,0.92,1.21,0.11,0.57,0.62,Color("4b6b6b"))
					k.beam(Vector3(s*0.31,0.59,0.39),Vector3(s*0.24,0.19,0.09),0.078,0.078,INK)
					k.beam(Vector3(s*0.24,0.19,0.09),Vector3(0,0.33,-0.41),0.081,0.081,INK)
			if kind=="mast":
				k.space.origin = Vector3.ZERO
				k.box(0,0.20,0,1.45,0.34,0.88,BRASS)
				k.box(0,0.32,-0.33,1.41,0.24,0.78,INK)
				for i in 5:
					k.box((i-2)*0.243,0.305,0.457,0.134,0.29,0.058,INK,Kit.METAL,Basis(Vector3.BACK,-0.46))
				for x in [-0.70,0.70]:
					k.drum(Vector3(x,0.26,0),0.26,0.24,IRON,Kit.METAL,12,Basis(Vector3.BACK,PI/2))
				if rise>0.0:
					for side in [-1,1]:
						k.beam(Vector3(0.63*side,0.25,-0.11),Vector3(0,rise,-0.42),0.126,0.15,BRASS)
					k.space.origin = Vector3.UP*rise
				var tilt := Basis(Vector3.BACK,0.42)
				var panel := Vector3(-0.745,0.79,-0.43)
				k.box(panel.x,panel.y,panel.z,1.03,0.12,0.93,Color("3d6277"),Kit.METAL,tilt)
				for x in [-0.47,-0.15,0.15,0.47]:
					var rib: Vector3 = panel+tilt*Vector3(x,0.062,0)
					k.box(rib.x,rib.y,rib.z,0.034,0.018,0.93,ENAMEL,Kit.METAL,tilt)
	# Oversize hood and recessed aperture remain visible beyond the HUD dot.
	k.drum(Vector3(0,0.85,1.18),0.393,0.35,BRASS,Kit.METAL,16,FRONT)
	k.drum(Vector3(0,0.85,1.335),0.33,0.13,INK,Kit.METAL,16,FRONT)

# The actual break is a shorter casting. A torn socket and scorched wire
# hang from it. No motion, sparks, independent state or changed field source.
func _stump(height: float, reach: float) -> ArrayMesh:
	var k := Kit.new()
	var top := height-0.088
	k.drum(Vector3(0,0.112,-0.42),0.411,0.224,IRON)
	k.drum(Vector3(0,top*0.5,-0.42),0.154,top,INK)
	k.drum(Vector3(0,top-0.12,-0.42),0.229,0.095,BRASS)
	k.beam(Vector3(0,top-0.109,-0.42), Vector3(0,top-0.452,reach),0.222,0.223,IRON)
	k.beam(Vector3(0,top-0.477,0.22),Vector3(-0.22,top-0.22,reach-0.27),0.12,0.11,BRASS)
	k.box(0,top-0.483,reach-0.529,1.01,0.47,0.55,Color("513732"),Kit.METAL,Basis(Vector3.RIGHT,0.21))
	return k.build()

func _housing(kind: String) -> Dictionary:
	if _housings.has(kind):
		return _housings[kind]
	var k := Kit.new()
	var relay := kind=="relay"
	var reader := kind=="trafficReader"
	var rise: float = RISERS.get(kind,0.0) if _civic else 0.0
	if relay:
		_plinth(k)
	else:
		_head(k,kind,rise)
		k.space.origin = Vector3.UP*rise
	# Roof divisions face the playing camera even on the far side of a pair.
	var height: float = {"dome":1.51,"ornamentalCivic":1.57,"trafficReader":1.30,"relay":1.69}.get(kind,1.34)
	var roof := Vector3(0,height,0 if relay else 0.74)
	k.box(0,height,roof.z,1.15,0.118,0.43,INK)
	for x in [-0.57,0.57]:
		k.box(x,height,roof.z,0.049,0.14,0.43,BRASS)
	var lens := Vector3(0,0.96,0) if relay else Vector3(0,0.85,1.30 if reader else 1.41)
	var glass := Vector3(0.806,0.85,0.806) if relay else (Vector3(1.23,0.25,0.16) if reader else Vector3(0.49,0.49,0.23))
	lens.y += rise
	roof.y += rise
	var stub := _stump(lens.y,lens.z) if _civic and not relay else null
	_housings[kind] = {"body":k.build(),"stub":stub,"lens":lens,"glass":glass,"roof":roof}
	return _housings[kind]

func _shutter() -> ArrayMesh:
	# Closed steel louvres and two pale catches on top. No cracked glass.
	var k := Kit.new()
	k.box(0,0,0,1.05,0.76,0.14,INK)
	for row in 3:
		for s in [-1,1]:
			k.box(s*0.25,0.23-row*0.23,0.07,0.46,0.185,0.089,Kit.STEEL)
			k.box(s*0.25,0.26-row*0.23,0.117,0.46,0.049,0.013,ENAMEL)
	k.box(0,0.14,0.17,0.132,0.91,0.09,BRASS)
	k.box(0,0.41,0,1.34,0.13,0.52,INK)
	for x in [-0.25,0.25]:
		k.box(x,0.32,0,0.13,0.16,0.33,ENAMEL)
	if _civic:
		# Cam-driven weather flap, above the housing as viewed from either
		# curb. The timing vanes sit on this flap, clear of the glass.
		var tilt := Basis(Vector3.RIGHT,0.50)
		for s in [-1,1]:
			k.beam(Vector3(s*0.51,0.29,0.06),Vector3(s*0.51,0.89,0.24),0.115,0.11,BRASS)
		k.box(0,0.88,0.27,1.39,0.152,0.632,INK,Kit.METAL,tilt)
		k.box(0,0.73,0.561,1.39,0.131,0.069,ENAMEL,Kit.METAL,tilt)
	return k.build()

# The removable side plate carries the last integrity bar. Sharing its
# draw keeps the graphic and the opened shell in the same snapshot. Author
# in metres, then express the flat faces in the bar's local box space.
func _cover(bar: Vector3) -> ArrayMesh:
	var k := Kit.new()
	k.space.basis = Basis.from_scale(bar.inverse())
	k.box(0,0,0,bar.x,bar.y,bar.z,Color("fff1c8"))
	k.box(0.31,-0.14,0.049,0.205,0.131,0.874,ENAMEL)
	k.box(0.424,-0.345,0.049,0.14,0.524,0.872,ENAMEL)
	k.box(0.509,-0.454,0.049,0.053,0.172,0.871,BRASS)
	k.box(0.511,-0.22,0.049,0.047,0.137,0.56,INK)
	return k.build()

func _fracture() -> ArrayMesh:
	var k := Kit.new()
	if _civic:
		# The right-hand end cap peels outward with the first lost tab.
		k.beam(Vector3(0.33,0.02,-0.05),Vector3(1.17,0.318,0.06),0.218,0.47,INK)
		k.beam(Vector3(0.54,0.22,-0.01),Vector3(1.19,0.46,0.06),0.085,0.43,ENAMEL)
		k.box(0.86,0.34,0.03,0.118,0.122,0.46,BRASS,Kit.METAL,Basis(Vector3.BACK,0.34))
	# Torn edge of the rightmost slot reveals the black split in the enamel.
	k.beam(Vector3(0.52,0.088,-0.19),Vector3(0.28,0.088,0.035),0.062,0.089,INK)
	k.beam(Vector3(0.28,0.088,0.035),Vector3(0.49,0.075,0.23),0.062,0.089,INK)
	k.beam(Vector3(0.49,0.075,0.23),Vector3(0.32,-0.28,0.41),0.081,0.093,INK)
	k.beam(Vector3(0.32,-0.28,0.41),Vector3(0.47,-0.51,0.43),0.081,0.093,INK)
	k.box(0.38,0.13,0.04,0.21,0.047,0.13,BRASS,Kit.METAL,Basis(Vector3.BACK,-0.64))
	return k.build()

func _wire() -> ArrayMesh:
	var k := Kit.new()
	if _civic:
		# At critical integrity the separate side cheek swings down,
		# leaving a forked silhouette even with motion and colour removed.
		k.beam(Vector3(0.52,-0.19,0.13),Vector3(1.43,-0.50,0.34),0.15,0.26,BRASS)
		k.box(1.42,-0.59,0.33,0.237,0.82,0.47,ENAMEL,Kit.METAL,Basis(Vector3.BACK,0.43))
		k.box(1.48,-0.72,0.33,0.25,0.18,0.48,INK,Kit.METAL,Basis(Vector3.BACK,0.43))
	var cable := [Vector3(0.44,-0.29,0.1),Vector3(0.78,-0.51,0.26),
		Vector3(0.84,-0.89,0.22),Vector3(0.76,-1.21,0.32),Vector3(0.87,-1.36,0.33)]
	if _civic:
		# The live cable remains attached to the broken cheek and hangs
		# into the gap below it. Its bare tip has no emissive material.
		cable = [Vector3(1.327,-0.76,0.397),Vector3(1.063,-1.09,0.604),
			Vector3(1.101,-1.271,0.948),Vector3(1.309,-1.39,1.069),Vector3(1.374,-1.514,1.065)]
	for i in range(1,cable.size()):
		k.beam(cable[i-1],cable[i],0.097,0.097,INK if i<4 else Color("ed8246"))
	return k.build()

func _burnout(camera := false) -> ArrayMesh:
	var k := Kit.new()
	# Scorched metal and buckled cross-brace replace the intact shutter.
	k.box(0,0,0,1.06,0.75,0.16,INK)
	if camera:
		# The brass rim folds off the darkened centre. Its glass drops
		# opposite the severed lead, with an unlit face angled up.
		var face := Basis(Vector3.RIGHT,0.79)
		var center := Vector3(-0.674,-0.801,0.426)
		k.beam(Vector3(-0.19,0.05,0.1),center,0.139,0.15,IRON)
		k.drum(center,0.397,0.319,Color("835239"),Kit.METAL,12,face)
		k.drum(center+face.y*0.181,0.307,0.061,INK,Kit.METAL,12,face)
		k.box(0,0,0.112,0.69,0.66,0.098,Color("070c12"))
	else:
		k.beam(Vector3(0.13,0.099,0.14),Vector3(0.44,-0.51,0.27),0.158,0.135,IRON)
		k.drum(Vector3(0.48,-0.72,0.27),0.251,0.33,Kit.STEEL,Kit.METAL,10,Basis(Vector3.RIGHT,0.61))
		k.globe(Vector3(0.48,-0.85,0.21),0.236,0.49,INK)
	for s in [-1,1]:
		k.beam(Vector3(0.40*s,0.28,0.12),Vector3(-0.40*s,-0.29,0.12),0.115,0.084,Color("ab6345"))
	return k.build()

# Stamped in both surfaces. The dark inlay is inert. Only the projected
# status and live shutter change when an accepted charge crosses the reader.
func _tread(strip: Dictionary):
	var station: Node3D = _stations[strip.reader].root
	var kit := Kit.new()
	var w: float = float(strip.x1-strip.x0)/256.0
	var center := Vector3((strip.x0+strip.x1)*0.5,strip.y,strip.z)/256.0
	kit.box(0,0.012,0,w,0.021,0.88,INK)
	kit.box(0,0.023,0,w-0.06,0.008,0.76,Kit.STEEL)
	kit.box(0,0.029,0,w-0.10,0.008,0.64,IRON)
	for side in [-1,1]:
		var half := w*0.5
		# The notch is inert. The actual trip spans the whole tread.
		kit.box(0,0.024,side*0.529,0.706,0.023,0.339,INK)
		for x in [-1,1]:
			kit.beam(Vector3(x*0.29,0.041,side*0.596),Vector3(0,0.041,side*0.428),0.009,0.097,ENAMEL)
		kit.box(side*(half-0.06),0.041,0,0.112,0.009,0.82,ENAMEL)
		for i in floori((half-0.61)/0.28):
			var x: float = side*(half-0.31-i*0.28)
			kit.box(x,0.036,0,0.135,0.005,0.58,Color("d4a351"),Kit.METAL,Basis(Vector3.UP,0.47))
		for z in [-0.23,0.23]:
			kit.drum(Vector3(side*(half-0.14),0.036,z),0.043,0.006,ENAMEL,Kit.METAL,6)
	kit.box(0,0.034,0,1.05,0.008,0.65,ENAMEL)
	var tread := _part(self,"Tread"+strip.id,kit.build(),center)
	kit.notice(tread,Vector3.UP*0.044,strip.id,0.91,0.61,INK)
	tread.get_child(0).rotation.x = -PI/2
	var shoe := Kit.new()
	shoe.box(0,0.19,0.12,0.119,0.169,1.15,IRON,Kit.METAL)
	shoe.box(0,0.265,0.734,1.09,0.53,0.127,BRASS,Kit.METAL)
	shoe.box(0,0.265,0.814,1.01,0.455,0.046,INK,Kit.METAL)
	_part(station,"Stamp",shoe.build())
	kit.notice(station,Vector3(0,0.263,0.848),strip.id,0.923,0.452,ENAMEL)

func _conduit(posts: Dictionary,recipe: Dictionary):
	# Captive conduit runs from the base to the legal ground interaction point.
	# Keep it under 4 cm and finish it with a bolted steel plate, clear of the mount.
	var circuits := {}
	for socket in recipe.sockets:
		if socket.kind!="camera":
			continue
		var wall: Dictionary = posts[socket.mount]
		var pad := Vector3(socket.x,socket.y,socket.z)/256.0
		var mount := Vector3((wall.x0+wall.x1)*0.5,wall.y0,(wall.z0+wall.z1)*0.5)/256.0
		var kit: Kit = circuits.get(socket.surface)
		if not kit:
			kit = Kit.new()
			circuits[socket.surface] = kit
		var delta := pad-mount
		kit.space = Transform3D(Basis(Vector3.UP,atan2(delta.x,delta.z)),pad)
		var d := delta.length()
		kit.box(0,0.011,-d*0.5,0.21,0.017,d,INK)
		kit.box(0,0.022,-d*0.5,0.076,0.007,d,BRASS)
		kit.box(0,0.027,0,1.15,0.007,0.89,IRON)
		for s in [-1,1]:
			kit.box(s*0.51,0.031,0,0.069,0.007,0.85,BRASS)
			for end in [-1,1]:
				kit.drum(Vector3(s*0.415,0.032,end*0.32),0.042,0.006,ENAMEL,Kit.METAL,6)
	for key in circuits:
		_part(self,"Conduit"+key,circuits[key].build())

func install(recipe: Dictionary):
	_civic = recipe.has("strips")
	_iris.radial_segments = 16
	_iris.rings = 6
	var shutter := _shutter()
	var wire := _wire()
	var cracks := _fracture()
	var burnt := _burnout()
	var dead_camera := _burnout(true) if _civic else burnt
	var last_bar := Vector3(1.04/3-0.074,0.053,0.26)
	var cover_plate := _cover(last_bar) if _civic else null
	var posts := {}
	for solid in recipe.solids:
		posts[solid.id] = solid
	for socket in recipe.sockets:
		var n := Node3D.new()
		n.name = "Station"+socket.id
		add_child(n)
		var relay: bool = socket.kind == "relay"
		var pad := Vector3(socket.x,socket.y,socket.z)/256.0
		if relay:
			n.position = pad
		else:
			var wall: Dictionary = posts[socket.mount]
			n.position = Vector3((wall.x0+wall.x1)*0.5,wall.y1,(wall.z0+wall.z1)*0.5)/256.0
			var delta := pad-n.position
			n.rotation.y = atan2(delta.x,delta.z)
		var kind: String = "relay" if relay else socket.get("sensor","dome")
		var shape := _housing(kind)
		var body := _part(n,"Housing",shape.body)
		# Project the full feet-to-hood interval onto the housing. Extending
		# its lower bound accounts for the body between the two sight rays.
		var sight: AABB = (n.global_transform * shape.body.get_aabb()).grow(0.35)
		sight.position.y -= 1.85
		sight.size.y += 1.85
		var lens := _part(n,"Lens",_box if relay else _iris,shape.lens,shape.glass,MINT if relay else LIGHT)
		var cover := Vector3(0,0.96,0.45) if relay else lens.position
		var scale_x := 1.46 if kind=="trafficReader" else 1.0
		var plate := _part(n,"Shutter",shutter,cover,Vector3(scale_x,1,1))
		var ruin := _part(n,"Burnout",burnt if relay else dead_camera,cover,Vector3(scale_x,1,1))
		ruin.rotation.z = -0.42
		if shape.stub:
			ruin.position.y -= 0.57
		var flags := []
		for j in 4:
			flags.append(_part(n,"Release"+str(j),_box,cover+Vector3((j-1.5)*0.29*scale_x,0.506,0),
				Vector3(0.194*scale_x,0.108,0.39),ENAMEL))
			if _civic:
				flags[j].position += Vector3(0,0.49,0.32)
				flags[j].rotation.x = 0.50
		for flag in flags:flag.visible = false
		var tabs := []
		var count := 4 if relay else 3
		for i in count:
			var pitch := 1.04/count
			var offset := Vector3((i-(count-1)*0.5)*pitch,0.074,0)
			if _civic and not relay and i==count-1:
				tabs.append(_part(n,"Integrity3",cover_plate,shape.roof+offset,last_bar))
			else:
				tabs.append(_part(n,"Integrity"+str(i+1),_box,shape.roof+offset,Vector3(pitch-0.074,0.053,0.26),Color("fff1c8")))
		# Keep one unshadowed lamp and the same spill radius per camera.
		var glow: OmniLight3D = null
		if not relay:
			glow = OmniLight3D.new()
			glow.position = lens.position+Vector3(0,-0.25,0.35)
			glow.omni_range = 3.4
			glow.omni_attenuation = 1.6
			glow.light_volumetric_fog_energy = 1.5
			glow.shadow_enabled = false
			n.add_child(glow)
		_stations[socket.id] = {"root":n,"glass":lens,"shutter":plate,"ruin":ruin,"tabs":tabs,"flags":flags,
			"fracture":_part(n,"Fracture",cracks,shape.roof),"wire":_part(n,"Wire",wire,shape.roof),
			"case":body,"model":shape,"relay":relay,"at":lens.position,"surface":socket.surface,"glow":glow,"sight":sight}
		_lenses[socket.id] = lens.global_position
		n.visible = false
	if recipe.get("strips",[]):
		_conduit(posts,recipe)
		for strip in recipe.strips:
			_tread(strip)

func lenses() -> Dictionary:
	return _lenses

func present(state: Dictionary, reduced: bool, eye_offset := Vector3.ZERO):
	var p: Dictionary = state.player
	var feet := Vector3(p.x,p.y,p.z)/256.0
	var states := {}
	for node in state.get("nodes",{}).get("nodes",[]):
		states[node.id] = node
	var watching := {}
	for camera in state.contact.cameras:
		watching[camera.id] = camera.contact
		if not states.has(camera.id):
			states[camera.id] = camera
	for id in _stations:
		var item: Dictionary = _stations[id]
		var n: Node3D = item.root
		n.visible = states.has(id) and item.surface == state.player.surface
		if not n.visible:
			continue
		# Cut only the 3D hardware. Keep the operating lens anchor, pad,
		# incident cues and condition current even during the cutaway.
		if eye_offset != Vector3.ZERO and item.sight.intersects_segment(feet+Vector3.UP*0.12,feet+eye_offset) != null:
			n.visible = false
		var node: Dictionary = states[id]
		var on: bool = node.status == "active"
		if item.get("status")=="suppressed" or node.status=="suppressed":
			# Each raised vane represents up to half a second, capped at two.
			# Even in reduced mode the last tick must retain one vane.
			var left: int = maxi(0,node.get("until",0)-state.get("tick",0)) if node.status=="suppressed" else 0
			for i in 4:
				item.flags[i].visible = left>i*30
			item.shutter.scale.y = 1.0 if _civic or reduced or left<=0 else 1.0+0.18*minf(1.0,left/120.0)
		elif not item.has("status"):
			for flag in item.flags:
				flag.visible = false
		if item.get("status")!=node.status or item.get("integrity")!=node.integrity:
			if item.model.stub:
				var gone: bool = node.status=="destroyed"
				item.case.mesh = item.model.stub if gone else item.model.body
				item.fracture.position = item.model.roof-Vector3.UP*(1.15 if gone else 0.0)
				item.wire.position = item.fracture.position
			item.glass.visible = on
			item.shutter.visible = node.status == "suppressed"
			item.ruin.visible = node.status == "destroyed"
			item.fracture.visible = node.integrity < item.tabs.size()
			item.wire.visible = node.integrity <= 1
			for i in item.tabs.size():
				item.tabs[i].visible = i<node.integrity
			item.status = node.status
			item.integrity = node.integrity
		if item.relay:
			continue
		var seen: bool = watching.get(id,false)
		if seen and not _paints.has(ACTIVE):
			var amber: StandardMaterial3D = _paints[LIGHT].duplicate()
			amber.emission = ACTIVE
			amber.albedo_color = ACTIVE
			_paints[ACTIVE] = amber
		if item.glow.visible != on or item.get("seen") != seen:
			item.glass.material_override = _paints[ACTIVE if seen else LIGHT]
			item.glow.visible = on
			item.glow.light_color = ACTIVE if seen else LIGHT
			item.glow.light_energy = 1.3 if seen else 0.9
			item.seen = seen
		item.glass.position = item.at + Vector3.RIGHT*(0.09 if seen and not reduced else 0.0)
		_lenses[id] = item.glass.global_position
