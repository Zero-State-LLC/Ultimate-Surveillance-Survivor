extends Node3D
## SDK-P2 · decorative, read-only overlay on admitted district surfaces.
## No colliders, lights, shadows or per-frame callbacks.
const PALETTES := {
	"harbor":[Color("233f4d"),Color("467779"),Color("87a9a4"),Color("d2b78a")],
	"slate":[Color("283341"),Color("596481"),Color("9faac4"),Color("d1c7b4")],
	"moss":[Color("333e39"),Color("65784f"),Color("abb585"),Color("d8b494")]
}
var _batch := SurfaceTool.new()
var _ink: Color
var _body: Color
var _trim: Color
var _brass: Color


# Every registered ramp has one edge-centered landing on each of its pads.
static func landings(recipe: Dictionary, pad: Dictionary) -> Array[Vector3]:
	var sides: Array[Vector3] = []
	for link in recipe.get("links",[]):
		if link.from == pad.id or link.to == pad.id:
			var end: Array = link.a if link.from == pad.id else link.b
			sides.append(Vector3(signi(end[0]-pad.x),0,signi(end[2]-pad.z)))
	return sides


func install(recipe: Dictionary, city: Dictionary):
	for child in get_children():
		child.free()
	if city.is_empty():
		return
	var paint: Array = PALETTES[city.theme]
	_ink = paint[0].srgb_to_linear()
	_body = paint[1].srgb_to_linear()
	_trim = paint[2].srgb_to_linear()
	_brass = paint[3].srgb_to_linear()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.71
	for i in recipe.surfaces.size():
		var pad: Dictionary = recipe.surfaces[i]
		var d: Dictionary = city.districts[i]
		_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		# The two far elevations face the fixed tactical camera. Leave the pier
		# open and the near walls to the existing cutaway shader.
		for side in [Vector3.FORWARD,Vector3.LEFT]:
			if i == 6 and side == Vector3.FORWARD:
				continue
			for bay in [-14,-7,7,14]:
				_front(side,bay,d.facade)
		for direction in landings(recipe,pad):
			_landing(direction)
		_stamp(i+1)
		_batch.set_material(material)
		var tile := MeshInstance3D.new()
		tile.mesh = _batch.commit()
		tile.name = "District"+str(i+1)
		tile.position = Vector3(pad.x,pad.y,pad.z)/256.0
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.visibility_range_end = 90.0
		tile.visibility_range_end_margin = 6.0
		add_child(tile)
		_batch.clear()


func _panel(center: Vector3, across: Vector3, down: Vector3, dye: Color):
	var corner := center-(across+down)*0.5
	_batch.set_normal(down.cross(across).normalized())
	_batch.set_color(dye)
	for offset in [Vector3.ZERO,across,across+down,across+down,down,Vector3.ZERO]:
		_batch.add_vertex(corner+offset)


# Enamel shopfronts. All trim stays on the far side of the 24 m boundary.
func _front(outward: Vector3, bay: int, facade: String):
	var side := Vector3.UP.cross(outward)
	var base := outward*24.12 + side*bay
	_panel(base+Vector3.UP*1.42,side*5.9,Vector3.UP*2.62,_ink)
	_panel(base+Vector3.UP*2.56-outward*0.01,side*5.95,Vector3.UP*0.3,_body)
	_panel(base+Vector3.UP*2.75-outward*0.02,side*5.95,Vector3.UP*0.06,_brass)
	var face := base-outward*0.03
	match facade:
		"brick":
			for row in 5:
				for col in range(-3,4):
					var joint := col*0.76 + (0.19 if row%2 else -0.19)
					var dye := _body if (row+col+bay)%4 else _trim
					_panel(face+side*joint+Vector3.UP*(0.4+row*0.41),side*0.715,Vector3.UP*0.37,dye)
		"glass":
			for col in range(-2,3):
				var pane := face+side*(col*1.11)+Vector3.UP*1.32
				_panel(pane,side*1.05,Vector3.UP*2.05,_body)
				_panel(pane+Vector3.UP*0.72-outward*0.012,side*1.05,Vector3.UP*0.32,_trim)
				_panel(pane+side*0.45-outward*0.012,side*0.055,Vector3.UP*1.96,_brass)
		"steel":
			for row in 12:
				_panel(face+Vector3.UP*(0.34+row*0.176),side*5.33,Vector3.UP*0.138,_body)
			for x in [-2.65,-0.32,0.32,2.65]:
				_panel(face+side*x+Vector3.UP*1.31-outward*0.012,side*0.08,Vector3.UP*2.22,_trim)


# Guide stripes follow the actual ramp edge. Their center stays empty even
# when the corresponding gate is closed.
func _landing(axis: Vector3):
	var side := Vector3.UP.cross(axis)
	for edge in [-1,1]:
		var center: Vector3 = axis*21.4 + side*(edge*1.85) + Vector3.UP*0.0225
		_panel(center,side*0.24,axis*4.92,_ink)
		for n in 5:
			_panel(center+axis*(n-2)+Vector3.UP*0.002,side*0.13,axis*0.79,_brass)


# District number and double tide line, inlaid at the corner of the block.
const DIGITS := ["","bc","abged","abgcd","fgbc","afgcd","afgecd","abc"]
func _stamp(number: int):
	var base := Vector3(-10,0.011,-8)
	var h := Vector3.RIGHT
	var v := Vector3.BACK
	_panel(base,h*3.84,v*2.2,_ink)
	base.y += 0.004
	_panel(base,h*3.68,v*2.07,_body)
	base.y += 0.004
	_panel(base-h*1.03,h*1.46,v*1.8,_ink)
	_panel(base+h*0.78-v*0.61,h*1.72,v*0.10,_brass)
	base.y += 0.004
	var origin := base-h*1.03
	for i in 7:
		if "abcdefg"[i] not in DIGITS[number]:
			continue
		var at: Vector2 = [Vector2(0,-0.68),Vector2(0.36,-0.34),Vector2(0.36,0.34),
			Vector2(0,0.68),Vector2(-0.36,0.34),Vector2(-0.36,-0.34),Vector2.ZERO][i]
		var horizontal := i in [0,3,6]
		_panel(origin+h*at.x+v*at.y,h*(0.63 if horizontal else 0.15),v*(0.15 if horizontal else 0.57),_brass)
	for row in 2:
		for i in 24:
			var x := i/24.0
			var z := 0.095*sin(TAU*x*1.5)
			var next := 0.095*sin(TAU*(x+1.0/24.0)*1.5)
			var p := base+h*(x*1.69-0.025)+v*(0.34*row+0.5*(z+next))
			_panel(p,h*(1.69/24.0)+v*(next-z),v*0.124,_trim)
