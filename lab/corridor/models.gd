extends RefCounted
## Original low-poly rigid pieces. Each color-blocked assembly shares one draw surface.
const INK := Color("182436")
const DARK := Color("090f1a")
const GREY := Color("586879")
const FOAM := Color("faf2d8")
const CITRUS := Color("ffb817")
const ORANGE := Color("f3610a")
const MINT := Color("38ffe1")
const RED := Color("ff3848")

var _meshes := {}
var _builder: SurfaceTool
var _cloth := StandardMaterial3D.new()

func _init() -> void:
	_cloth.vertex_color_use_as_albedo = true
	_cloth.vertex_color_is_srgb = true
	_cloth.roughness = 0.72

func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_builder.set_normal((c-a).cross(b-a).normalized())
	_builder.set_color(color)
	_builder.add_vertex(a)
	_builder.add_vertex(b)
	_builder.add_vertex(c)

# Octagonal cross section, with either clipped corners or nearly round facets.
func _piece(center: Vector3, size: Vector3, color: Color, taper := 1.0, bevel := 0.72, pitch := 0.0) -> void:
	var h := Vector3.UP.rotated(Vector3.RIGHT, pitch) * (size.y * 0.5)
	var points := []
	for p in [Vector2(1,bevel), Vector2(bevel,1), Vector2(-bevel,1), Vector2(-1,bevel),
			Vector2(-1,-bevel), Vector2(-bevel,-1), Vector2(bevel,-1), Vector2(1,-bevel)]:
		points.append(Vector3(p.x * size.x, 0, p.y * size.z).rotated(Vector3.RIGHT, pitch) * 0.5)
	for i in 8:
		var a: Vector3 = points[i-1]
		var b: Vector3 = points[i]
		_triangle(center+h, center+h+a*taper, center+h+b*taper, color)
		_triangle(center-h, center-h+b, center-h+a, color)
		_triangle(center-h+a, center-h+b, center+h+b*taper, color)
		_triangle(center-h+a, center+h+b*taper, center+h+a*taper, color)

func attach(parent: Node, kind: String, offset := Vector3.ZERO) -> MeshInstance3D:
	if not _meshes.has(kind):
		_builder = SurfaceTool.new()
		_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		_builder.set_material(_cloth)
		_shape(kind)
		_meshes[kind] = _builder.commit()
		_builder = null
	var part := MeshInstance3D.new()
	part.name = kind
	part.mesh = _meshes[kind]
	part.position = offset
	parent.add_child(part, true)
	return part

func _shape(kind: String) -> void:
	match kind:
		"Jacket":
			# Waist at local zero. Local forward is -Z.
			_piece(Vector3(0,0.02,0), Vector3(.39,.19,.31), INK, 1, .46)
			_piece(Vector3(0,.13,0), Vector3(.47,.18,.37), ORANGE, .91, .46)
			_piece(Vector3(0,.34,0), Vector3(.43,.4,.34), CITRUS, 1.17, .46)
			_piece(Vector3(0,.46,0), Vector3(.52,.065,.4), FOAM, 1, .46)
			_piece(Vector3(0,.55,0), Vector3(.55,.14,.39), CITRUS, .72, .46)
			_piece(Vector3(0,.61,.05), Vector3(.44,.15,.42), ORANGE, .87, .41)
			_piece(Vector3(0,.34,-.188), Vector3(.025,.44,.03), DARK)
			for side in [-1,1]:
				_piece(Vector3(.155*side,.38,-.165), Vector3(.075,.4,.09), INK)
				_piece(Vector3(.155*side,.48,-.205), Vector3(.08,.09,.03), GREY)
			# Pack with roll top, signal strips and buckles.
			_piece(Vector3(0,.34,.242), Vector3(.42,.48,.225), INK, 1.06)
			_piece(Vector3(0,.58,.25), Vector3(.48,.13,.24), GREY, .94)
			_piece(Vector3(0,.25,.36), Vector3(.35,.2,.07), DARK)
			_piece(Vector3(0,.38,.363), Vector3(.28,.055,.032), MINT)
			for side in [-1,1]:
				_piece(Vector3(side*.135,.52,.25), Vector3(.053,.19,.29), DARK)
				_piece(Vector3(side*.135,.515,.397), Vector3(.056,.055,.02), FOAM)
			# Hood, headphones, face and broad dark shield with cyan rim.
			_piece(Vector3(0,.72,-.076), Vector3(.306,.36,.31), Color("8e492f"), 1.05, .43)
			_piece(Vector3(0,.79,-.038), Vector3(.38,.315,.38), CITRUS, .94, .42)
			_piece(Vector3(0,.97,-.038), Vector3(.356,.08,.35), CITRUS, .62, .42)
			_piece(Vector3(0,.79,-.214), Vector3(.33,.143,.11), DARK, 1.07, .49)
			_piece(Vector3(0,.824,-.262), Vector3(.265,.03,.026), MINT)
			_piece(Vector3(0,.877,-.229), Vector3(.35,.044,.21), ORANGE)
			for side in [-1,1]:
				_piece(Vector3(side*.19,.78,-.064), Vector3(.073,.16,.16), INK)
		"UpperArm":
			_piece(Vector3(0,-.12,0), Vector3(.18,.36,.2), CITRUS, 1.24, .44)
			_piece(Vector3(0,-.22,0), Vector3(.2,.055,.222), FOAM, 1, .44)
			_piece(Vector3(0,-.296,0), Vector3(.167,.1,.18), ORANGE, 1, .44)
		"Forearm":
			_piece(Vector3(0,-.127,0), Vector3(.131,.268,.141), ORANGE, 1.31, .44)
			_piece(Vector3(0,-.24,0), Vector3(.146,.065,.153), DARK)
			_piece(Vector3(0,-.326,0), Vector3(.125,.147,.16), INK, 1.12, .48)
		"Thigh":
			_piece(Vector3(0,-.18,0), Vector3(.17,.435,.196), INK, 1.31, .43)
			_piece(Vector3(0,-.178,0), Vector3(.213,.082,.234), GREY, 1.02, .45)
		"Shin":
			_piece(Vector3(0,-.17,0), Vector3(.143,.373,.153), GREY, 1.2, .48)
			_piece(Vector3(0,-.045,-.07), Vector3(.148,.14,.068), INK)
			_piece(Vector3(0,-.256,0), Vector3(.176,.11,.193), DARK)
			_piece(Vector3(0,-.251,0), Vector3(.18,.036,.203), CITRUS)
		"Boot":
			_piece(Vector3(0,-.012,-.054), Vector3(.195,.136,.318), INK, .85)
			_piece(Vector3(0,-.077,-.054), Vector3(.2,.05,.327), DARK)
			_piece(Vector3(0,-.05,.093), Vector3(.13,.044,.038), FOAM)
		"Mast":
			_piece(Vector3(0,.15,0), Vector3(.4,.3,.4), INK, .79, .41)
			_piece(Vector3(0,1.09,0), Vector3(.134,2.15,.134), GREY, .81, .41)
			_piece(Vector3(0,.44,0), Vector3(.194,.32,.194), CITRUS, .92, .41)
			_piece(Vector3(0,1.85,0), Vector3(.26,.22,.26), INK, 1, .41)
			_piece(Vector3(0,2.09,-.08), Vector3(.21,.16,.39), ORANGE)
		"Camera":
			_piece(Vector3(0,0,-.073), Vector3(.45,.37,.75), INK, 1, .69, -.32)
			_piece(Vector3(0,.117,-.105), Vector3(.512,.247,.81), FOAM, .89, .72, -.32)
			_piece(Vector3(0,-.109,-.454), Vector3(.246,.171,.124), DARK, 1, .44, -.32)
			_piece(Vector3(0,-.125,-.515), Vector3(.16,.14,.046), RED, 1, .44, -.32)
			for side in [-1,1]:
				_piece(Vector3(.244*side,.078,-.1), Vector3(.033,.095,.37), ORANGE, 1, .8, -.32)
		"autonomousInformant":
			# Pursuit drone with twin shrouded fans.
			_piece(Vector3.ZERO,Vector3(.44,.41,.57),INK,1.15,.42)
			_piece(Vector3(0,.17,0),Vector3(.47,.16,.56),FOAM,.61,.42)
			_piece(Vector3(0,0,-.288),Vector3(.29,.13,.057),RED)
			for i in [-1,1]:
				_piece(Vector3(.345*i,0,.075),Vector3(.265,.18,.39),DARK,.96,.41)
				_piece(Vector3(.345*i,.1,.075),Vector3(.22,.04,.32),RED,.96,.41)
				_piece(Vector3(.345*i,.13,.075),Vector3(.146,.031,.231),INK,1,.41)
		"fogAnalyticsCloud":
			for i in 6:
				var point := Vector3(.244*cos(i*PI/3), .082*(i%2), .244*sin(i*PI/3))
				_piece(point,Vector3(.36,.38,.36),Color("b3cddc"),.78,.43)
				_piece(point-Vector3.UP*.226,Vector3(.19,.133,.19),GREY,1.34,.44)
			_piece(Vector3(0,.234,0),Vector3(.46,.11,.46),INK,.82,.42)
			_piece(Vector3(0,.305,0),Vector3(.23,.069,.23),RED,.82,.42)
		"cableCarCorrelator":
			_piece(Vector3(0,-.1,0),Vector3(.67,.44,.92),Color("aa2532"))
			_piece(Vector3(0,.21,0),Vector3(.65,.27,.86),INK)
			_piece(Vector3(0,.38,0),Vector3(.735,.094,.94),CITRUS)
			_piece(Vector3(0,.51,0),Vector3(.21,.19,.22),FOAM,.63,.42)
			for i in [-1,1]:
				_piece(Vector3(.246*i,.21,0),Vector3(.046,.28,.918),RED)
				_piece(Vector3(.204*i,-.06,-.47),Vector3(.14,.113,.077),FOAM)
		"sutroSignalWitch":
			_piece(Vector3.ZERO,Vector3(.72,1.02,.65),Color("704b94"),.24,.43)
			_piece(Vector3(0,.53,0),Vector3(.37,.3,.32),INK,.85,.44)
			_piece(Vector3(0,.53,-.156),Vector3(.26,.08,.07),RED)
			_piece(Vector3(0,.7,0),Vector3(.73,.092,.64),DARK,.7,.42)
			for i in [-1,0,1]:
				_piece(Vector3(.12*i,.898,0),Vector3(.065,.34,.065),RED,.39)
		"victorianVendor":
			_piece(Vector3.ZERO,Vector3(.66,.93,.58),Color("354562"),.86)
			_piece(Vector3(0,.52,0),Vector3(.79,.14,.77),RED,1,.42)
			_piece(Vector3(0,.697,0),Vector3(.78,.24,.77),FOAM,.26,.42)
			_piece(Vector3(0,.24,-.285),Vector3(.38,.12,.067),CITRUS)
			for i in [-1,1]:
				_piece(Vector3(.342*i,0,0),Vector3(.17,.63,.25),CITRUS,.93)
		"improperSearchDaemon", "algorithmicModerate":
			var boss := kind == "algorithmicModerate"
			var trim := CITRUS if boss else Color("e65bab")
			_piece(Vector3.ZERO,Vector3(.68,1.12,.68),INK,1.4,.45)
			_piece(Vector3(0,.664,0),Vector3(.52,.36,.51),FOAM,.78,.42)
			_piece(Vector3(0,.65,-.235),Vector3(.41,.167,.1),RED)
			for i in 6:
				var q := Vector3(.58*cos(i*PI/3),.19,.58*sin(i*PI/3))
				_piece(q,Vector3(.264,.62,.269),trim,1.35,.44)
				_piece(q+Vector3.UP*.418,Vector3(.25,.193,.25),DARK,.73,.44)
				if boss:
					_piece(q+Vector3.UP*.814,Vector3(.16,.407,.16),trim,.25,.42)
			if not boss:
				_piece(Vector3(0,.873,0),Vector3(.86,.124,.86),trim,.82,.41)
