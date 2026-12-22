extends Node3D
## #24 U-15. Original Service Seam drizzle, local metres on surface 24.
var _half: float
var _rain := ShaderMaterial.new()

func install(recipe: Dictionary):
	var pad: Dictionary = recipe.surfaces[3]
	position = Vector3(pad.x,pad.y,pad.z)/256.0
	_half = (pad.x1-pad.x)/256.0
	_build(pad,recipe.solids)
	hide()

func present(state: Dictionary,reduced: bool):
	var p: Dictionary = state.player
	var player := Vector2(p.x,p.z)/256.0 - Vector2(position.x,position.z)
	var edge := _half - maxf(absf(player.x),absf(player.y))
	visible = not reduced and edge > 0
	if visible:
		_rain.set_shader_parameter("committed_tick",state.tick)
		_rain.set_shader_parameter("player",player)
		_rain.set_shader_parameter("strength",smoothstep(0,4,edge))

func _build(pad: Dictionary,solids: Array):
	var exclusions: Array[Rect2] = []
	for solid in solids:
		if solid.surface == pad.id:
			var low := Vector2(solid.x0-pad.x,solid.z0-pad.z)/256.0
			var size := Vector2(solid.x1-solid.x0,solid.z1-solid.z0)/256.0
			exclusions.append(Rect2(low,size).grow(1.1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 240415
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 762:
		var point := Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))*(_half-1.1)
		if exclusions.any(func(rect): return rect.has_point(point)):
			continue
		var phase := Vector2(rng.randf(),rng.randf())
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			var corner: Vector2 = point + (uv-Vector2(0.5,0.5))*0.40
			mesh.set_uv(uv)
			mesh.set_uv2(phase)
			mesh.add_vertex(Vector3(corner.x,0.012,corner.y))
	var model := MeshInstance3D.new()
	model.mesh = mesh.commit()
	_rain.shader = Shader.new()
	_rain.shader.code = DRIZZLE
	model.material_override = _rain
	model.extra_cull_margin = 5.0
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)

# Each pavement quad spends part of its cycle airborne, then opens at impact.
# Keep the projected streak clear of the courier at the tactical camera angle.
const DRIZZLE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int committed_tick;
uniform vec2 player;
uniform float strength;
varying float opacity;
varying float age;
varying vec2 impact;

void vertex() {
	vec2 corner = UV * 2.0 - 1.0;
	vec2 foot = VERTEX.xz - corner * 0.2;
	impact = foot;
	float cycle = 66.0 + floor(UV2.y * 38.0);
	age = mod(float(committed_tick) + UV2.x * cycle, cycle) - 30.0;
	opacity = strength * (1.0 - smoothstep(19.0, 23.0, max(abs(foot.x), abs(foot.y))));
	vec2 projected = foot;
	if (age < 0.0) {
		float h = -age * 0.135;
		float y = h + UV.y * 0.56;
		VERTEX.y += y;
		VERTEX.xz = foot + vec2(-0.14, 0.04) * y + vec2(0.018,-0.009) * corner.x;
		// Where the airborne streak lands on the pavement from the actual eye.
		vec3 eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
		projected = eye.xz + (VERTEX.xz - eye.xz) * eye.y / max(eye.y - y, 0.5);
		opacity *= 0.33 * (1.0 - smoothstep(3.2,4.05,h));
	} else {
		opacity *= 0.28 * (1.0 - smoothstep(0.0,23.0,age));
	}
	opacity *= smoothstep(1.8, 3.4, min(distance(player,foot), distance(player,projected)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float mask;
	if (age < 0.0) {
		mask = (1.0 - p.x*p.x) * (1.0 - UV.y);
	} else {
		float d = length(p) - (0.13 + 0.032 * age);
		float width = max(fwidth(d),0.06);
		mask = (1.0 - smoothstep(0.0,width + 0.06,abs(d))) * (0.42 + 0.58*abs(p.y));
	}
	float pool = distance(abs(impact),vec2(6.7,6.7));
	ALBEDO = mix(vec3(0.54,0.70,0.87),vec3(0.94,0.74,0.48),1.0-smoothstep(0.75,3.8,pool));
	ALPHA = opacity * mask;
}
"""

# An occupied loading bay closes each side of the north ramp. Grid borrows
# the warehouse shell as an exchange, with porcelain bus bars on its roof.
static func works(kit,root: Node3D,pad: Dictionary,material: ShaderMaterial,grid: bool,offset: float):
	var iron := Color("302f31")
	var rust := Color("865333")
	var brick := Color("6b5148") if grid else Color("754b3d")
	var zinc := Color("716d63")
	kit.box(0,-0.83,-3.5,6.98,1.66,6.96,zinc)
	kit.box(0,4.63,-4.05,6.96,9.26,5.82,brick,kit.BRICK)
	kit.box(0,0.31,-1.08,6.97,0.62,0.31,zinc)
	kit.box(0,9.27,-3.81,6.99,0.31,6.54,iron,kit.METAL)
	for edge in [-1,1]:
		kit.box(edge*3.26,4.66,-1.12,0.37,9.31,0.42,brick,kit.BRICK)
		kit.box(edge*3.26,0.52,-1.03,0.44,1.04,0.57,zinc)
		kit.box(edge*3.26,8.73,-0.86,0.43,0.27,0.39,zinc)
	for i in [-1,0,1]:
		var x: float = i*1.97
		kit.box(x,6.87,-1.09,1.49,2.78,0.36,iron)
		kit.box(x,6.87,-0.89,1.32,2.59,0.09,kit.LIGHT if i==1 else kit.GLASS,kit.LIT if i==1 else kit.PANE)
		kit.box(x,5.44,-0.96,1.72,0.16,0.68,zinc)
		for bar in [-1,1]:
			kit.box(x+bar*0.212,6.83,-0.83,0.066,2.64,0.10,iron,kit.METAL)
		for bar in 5:
			kit.box(x,5.78+bar*0.51,-0.81,1.38,0.054,0.074,iron,kit.METAL)
	# Roller door and bolted hood
	kit.box(0.73,1.83,-0.94,3.96,3.66,0.28,iron)
	for section in 19:
		kit.box(0.73,0.099+section*0.187,-0.81,3.67,0.168,0.088,zinc,kit.METAL,Basis(Vector3.RIGHT,-0.23))
	for side in [-1,1]:
		kit.box(0.73+side*1.94,1.83,-0.88,0.21,3.66,0.41,rust,kit.METAL)
		kit.box(0.73+side*1.61,0.41,-0.75,0.21,0.13,0.10,kit.BRASS,kit.METAL)
	kit.box(0.73,3.81,-0.81,4.27,0.41,0.72,rust,kit.METAL)
	kit.box(0.73,3.48,-0.69,4.16,0.16,0.37,iron,kit.METAL)
	for strip in 13:
		kit.box(-1.13+strip*0.314,3.48,-0.49,0.14,0.155,0.033,kit.BRASS,kit.METAL,Basis(Vector3.BACK,0.41))
	kit.poster(-2.18,1.94,-1.08)
	kit.box(-2.14,2.99,-1.04,1.60,0.49,0.30,kit.BONE)
	kit.box(0.73,4.22,-0.86,0.24,0.26,0.93,iron,kit.METAL)
	kit.drum(Vector3(0.73,4.17,-0.54),0.305,0.12,iron)
	kit.drum(Vector3(0.73,4.02,-0.54),0.22,0.19,kit.LIGHT,kit.LIT)
	# Fire escape, suspended ladder and drain pipe
	kit.box(-0.86,5.19,-0.64,4.87,0.143,1.13,iron,kit.METAL)
	kit.box(-0.86,6.23,-0.16,4.87,0.092,0.104,rust,kit.METAL)
	for baluster in 19:
		kit.box(-3.23+baluster*0.261,5.71,-0.16,0.046,0.981,0.073,iron,kit.METAL)
	for side in [-1,1]:
		kit.box(-2.16+side*0.391,4.42,-0.085,0.067,1.79,0.089,iron,kit.METAL)
	for rung in 6:
		kit.box(-2.16,3.61+rung*0.29,-0.075,0.79,0.071,0.061,zinc,kit.METAL)
	kit.drum(Vector3(2.92,4.62,-0.83),0.091,9.21,iron)
	for ring in 8:
		kit.drum(Vector3(2.92,0.48+ring*1.22,-0.83),0.13,0.14,zinc)
	if grid:
		for post in [-1,0,1]:
			var x: float = post*1.93
			kit.drum(Vector3(x,10.55,-3.31),0.43,2.4,iron)
			for insulator in 9:
				kit.drum(Vector3(x,9.61+insulator*0.25,-3.31),0.57,0.136,kit.BONE)
			kit.drum(Vector3(x,12.21,-3.31),0.18,1.11,kit.BRASS)
		kit.box(0,12.69,-3.31,5.61,0.19,0.37,BRONZE_BUS,kit.METAL)
	else:
		for i in 3:
			_parrot(kit,Vector3(-1.32+i*0.43,6.32,-0.18),i==0)
	var at := Vector3(pad.x,pad.y,pad.z)/256.0+Vector3(offset,0,-24)
	var model = kit.facade(root,at,0,material)
	kit.spill(model,Vector3(0.73,3.82,-0.21),2.57)
	kit.notice(model,Vector3(-2.14,2.99,-0.87),"ALWAYS OFFLINE" if grid else "NO LOITERING",1.55,0.45,kit.IRON)

# R4 · The hoist control room sits on steel outriggers over the dry side
# of the real northbound turn. No doors or standing walls on the deck.
# Clip its high work lights and steel alongside the existing masked spans.
static func dispatch(kit,grate,root: Node3D,pad: Dictionary,wall: ShaderMaterial,span: ShaderMaterial):
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var oxide := Color("925337")
	var lime := Color("8dd766")
	var slate := Color("34434d")
	var brick := Color("925740")
	var roof := Color("414e59")
	var glass := Color("678999")
	var post := Color("97694d")
	# A suspended clerestory wall with a close-set roller door and the
	# lit operator's bay facing upstream. A low sill leaves the floor clear.
	kit.box(-16.32,5.97,-5.27,15.92,3.34,1.78,brick,kit.BRICK)
	kit.box(-16.32,7.65,-5.27,16.11,0.241,2.13,slate,kit.METAL)
	kit.box(-16.32,7.79,-5.27,16.31,0.098,2.24,kit.STEEL,kit.METAL)
	for sheet in 26:
		kit.box(-8.58-sheet*0.62,7.881,-5.27,0.071,0.123,2.24,roof,kit.METAL)
	for bay in [-20.51,-17.33,-10.04]:
		kit.box(bay,6.09,-4.357,2.56,2.32,0.173,kit.IRON,kit.METAL)
		kit.box(bay,4.91,-4.391,2.72,0.155,0.63,kit.STEEL,kit.METAL)
		for col in 4:
			var cx: float = bay+(col-1.5)*0.588
			kit.box(cx,6.11,-4.242,0.524,2.07,0.081,kit.LIGHT if bay==-10.04 or col==2 else glass,kit.LIT if bay==-10.04 or col==2 else kit.PANE)
		for y in [5.67,6.39]:
			kit.box(bay,y,-4.19,2.46,0.072,0.08,kit.IRON,kit.METAL)
	for x in [-22.07,-18.94,-15.77,-11.68,-8.42]:
		kit.box(x,5.97,-4.346,0.307,3.39,0.389,brick,kit.BRICK)
		kit.box(x,7.31,-4.332,0.345,0.196,0.461,kit.BONE)
	# A torn notice on the return wall faces the approach, turned away
	# from the lit windows. Keep it attached to the same overhead mask.
	kit.space = Transform3D(Basis(Vector3.UP,PI/2),Vector3(-8.331,5.68,-5.34))
	kit.poster(0,0,0)
	kit.space = Transform3D.IDENTITY
	kit.box(-13.7,5.912,-4.321,3.39,2.917,0.213,kit.IRON)
	for row in 13:
		kit.box(-13.7,4.58+row*0.192,-4.18,3.18,0.156,0.094,kit.STEEL if row%3 else slate,kit.METAL,Basis(Vector3.RIGHT,-0.24))
	kit.box(-13.7,7.184,-4.09,3.81,0.309,0.572,oxide,kit.METAL)
	kit.box(-13.7,7.05,-3.787,3.03,0.091,0.057,kit.LIGHT,kit.LIT)
	# Deep opening and a cantilevered maintenance stair. The last tread
	# sits above the full clearance, with the same cutaway as the gallery.
	for side in [-1,1]:
		kit.box(-13.7+side*1.81,5.75,-3.91,0.246,2.82,0.801,slate,kit.METAL)
		kit.box(-13.7+side*1.81,5.76,-3.486,0.061,2.79,0.054,oxide,kit.METAL)
		var rail: float = -2.94+side*0.591
		for lift in [0.0,1.06]:
			kit.beam(Vector3(-16.4,4.29+lift,rail),Vector3(-11.92,6.89+lift,rail),0.123,0.13,oxide if lift else kit.IRON)
		for i in 6:
			kit.box(-16.4+i*0.896,4.82+i*0.52,rail,0.067,1.12,0.082,kit.IRON,kit.METAL)
	for i in 11:
		kit.box(-16.2+i*0.406,4.49+i*0.236,-2.94,0.424,0.116,1.226,Color("8f877c"),kit.METAL)
	kit.box(-11.44,6.89,-3.27,1.28,0.198,1.93,slate,kit.METAL)
	for x in [-10.86,-11.98]:
		kit.beam(Vector3(x,5.31,-4.34),Vector3(x,6.85,-2.42),0.158,0.143,oxide)
		kit.box(x,7.39,-2.404,0.112,1.05,0.107,kit.IRON,kit.METAL)
	kit.box(-11.42,7.9,-2.404,1.33,0.107,0.137,oxide,kit.METAL)
	for i in 4:
		kit.box(-11.75+i*0.234,7.391,-2.404,0.06,0.94,0.072,kit.STEEL,kit.METAL)
	# Splayed stays reach the truss and bolt to its underside.
	for z in [-4.3,-6.1]:
		kit.box(-16.31,4.181,z,16.18,0.271,0.244,kit.IRON,kit.METAL)
		kit.box(-16.31,4.06,z,16.24,0.089,0.392,oxide,kit.METAL)
		for x in [-19.17,-12.42,-8.51]:
			kit.beam(Vector3(x,7.82,z),Vector3(-24.16,11.32,z),0.077,0.09,slate)
			kit.box(x,4.111,z,0.399,0.452,0.399,post,kit.METAL)
	# The beak and the tail of the local parrots repeat the green lamp.
	kit.box(-8.78,6.55,-3.91,0.102,0.125,0.94,kit.IRON,kit.METAL)
	kit.box(-8.78,5.46,-3.539,0.97,1.96,0.196,kit.IRON,kit.METAL)
	for i in 3:
		kit.box(-8.78,4.89+i*0.56,-3.40,0.712,0.278,0.101,lime,kit.LIT,Basis(Vector3.BACK,0.24))
	# Offset the perch from the lamp. Two distinct profiles break
	# the silhouette against the dark yard in the 45 degree view.
	kit.beam(Vector3(-8.78,6.55,-3.58),Vector3(-8.78,7.34,-2.72),0.113,0.146,kit.IRON)
	kit.box(-8.56,7.34,-2.72,2.28,0.122,0.145,oxide,kit.METAL)
	for side in [-1,1]:
		kit.space = Transform3D(Basis.from_scale(Vector3.ONE*1.54),Vector3(-8.56+0.592*side,7.4,-2.72))
		_parrot(kit,Vector3.ZERO,side==1)
	kit.space = Transform3D.IDENTITY
	# The gantry is south of the hoist. At this height the initial north
	# placement projected its shutters straight across CAM 80 on approach.
	var gallery = kit.facade(root,hub+Vector3.BACK*9.4,0,span)
	gallery.name = "DispatchGallery"
	gallery.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.spill(gallery,Vector3(-8.71,4.66,-3.01),3.5)
	var pilot := gallery.get_child(-1) as OmniLight3D
	pilot.light_color = lime
	pilot.omni_range = 7.15
	pilot.light_volumetric_fog_energy = 1.0
	kit.spill(gallery,Vector3(-13.66,4.31,-3.99),3.3)
	gallery.get_child(-1).omni_range = 7.64
	# Recess a short cast channel against the apron. Avoid the warning lane.
	grate.box(-7.53,0.01,-5.49,4.8,0.018,0.72,kit.IRON,kit.METAL)
	grate.box(-7.53,0.021,-5.49,4.67,0.008,0.572,kit.BLACK)
	for i in 24:
		grate.box(-9.775+i*0.196,0.03,-5.49,0.094,0.011,0.618,kit.STEEL,kit.METAL,Basis(Vector3.UP,-0.21))
	for i in 3:
		grate.box(-6.09,0.023,-4.69+i*0.54,1.47,0.012,0.176,lime,0,Basis(Vector3.UP,0.11))
	var drain = grate.facade(root,hub+Vector3.BACK*9.4,0,wall)
	drain.name = "Spillway"
	drain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

const BRONZE_BUS := Color("a8734a")

static func _parrot(kit,p: Vector3,left: bool):
	var s := -1.0 if left else 1.0
	var green := Color("649343")
	kit.drum(p+Vector3(0,0.16,0),0.13,0.29,green,0,9,Basis(Vector3.BACK,-0.31*s))
	kit.drum(p+Vector3(0.064*s,0.36,0),0.117,0.165,Color("86a945"),0,9)
	kit.box(p.x+0.175*s,p.y+0.34,p.z,0.13,0.071,0.092,kit.BONE)
	kit.box(p.x+0.11*s,p.y+0.37,p.z+0.092,0.047,0.044,0.038,kit.IRON)
	kit.box(p.x-0.036*s,p.y+0.14,p.z+0.105,0.145,0.235,0.061,Color("3e732e"),0,Basis(Vector3.BACK,-0.39*s))
	kit.beam(p+Vector3(0,0.11,0),p+Vector3(-0.21*s,-0.31,0.09),0.104,0.077,Color("487140"),0)

