extends Node3D
## #24 U-15 A04/A14/A16. Original Phoenix Steps ferry apron, drawn in local metres.
const ENAMEL := Color("263841")
const IRON := Color("30353c")
const BRASS := Color("a98759")
const PATINA := Color("406260")
const BONE := Color("dbc59a")
var _batch := SurfaceTool.new()

func install(recipe: Dictionary):
	var ramps := preload("res://sdk_streets.gd").landings(recipe,recipe.surfaces[6])
	if Vector3.FORWARD in ramps or Vector3.BACK in ramps:
		rotation.y = PI/2
	for slot in recipe.slots:
		if slot.kind == "phoenixSteps":
			position = Vector3(slot.x,slot.y,slot.z)/256.0
			_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			_apron(recipe.has("strips"))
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

func _apron(civic: bool):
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
				if civic:
					# Sun-bleached timber endgrain inside the iron retaining
					# strip. Stagger the joints on opposite sides of the deck.
					for end in 4:
						var edge := x+(end-1.5)*0.695
						var shade := Color("bd9870") if (end+i+side)%3 else Color("856751")
						_rect(edge,side*1.782,0.628,0.127,shade,0.014)
						_rect(edge,side*1.438,0.587,0.145,Color("472e29"),0.013)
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
	# Antique riveted insets carry the wing motif. The hold is always the
	# smaller projected circle. No second illuminated rim on the octagon.
	for side: int in [-1,1]:
		for i in 7:
			_rect(side*(2.61+i*0.271),-0.58,0.074,4.26-0.19*absf(i-3),Color("1d3038"),0.0075)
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

# Beyond the north rail, broad stone steps lead to a sloped dedication.
# The inland approach and all real hold positions remain completely flat.
static func memorial(kit,root: Node3D,pad: Dictionary,material: ShaderMaterial):
	var stone := Color("888278")
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	kit.box(0,-0.87,-2.64,6.98,1.74,5.26,stone)
	for step in 5:
		var depth := 5.11-step*0.31
		kit.box(0,step*0.176+0.088,-5.13+depth/2,6.96,0.176,depth,Color("958f84"))
	for side in [-1,1]:
		kit.box(side*3.21,0.77,-2.62,0.52,1.54,5.15,stone)
		kit.box(side*3.21,1.61,-2.62,0.55,0.15,5.17,BONE)
		kit.box(side*3.21,1.81,-0.37,0.64,0.42,0.64,stone)
		kit.box(side*3.21,2.07,-0.37,0.65,0.13,0.65,BONE)
	kit.box(0,1.37,-3.63,5.91,1.05,2.95,stone)
	var slope := Basis(Vector3.RIGHT,-0.64)
	kit.box(0,1.93,-2.96,5.76,1.82,0.37,IRON,kit.METAL,slope)
	kit.box(0,2.04,-2.81,5.57,1.68,0.10,BRASS,kit.METAL,slope)
	for side in [-1,1]:
		for corner in [-1,1]:
			kit.drum(Vector3(2.61*side,2.10+0.514*corner,-2.74-0.387*corner),0.067,0.14,IRON,kit.METAL,6,slope*Basis(Vector3.RIGHT,PI/2))
	var model = kit.facade(root,hub+Vector3.FORWARD*24,0,material)
	kit.notice(model,Vector3(0,2.12,-2.72),"GOLD IN PEACE / DATA IN WAR",5.24,1.26,IRON)
	model.get_child(-1).rotation.x = -0.64

# Low ironwork joins the streamed pier capstones beyond the true north
# edge. The open span between posts leaves a sightline across the water.
static func moorings(kit,root: Node3D,pad: Dictionary,material: ShaderMaterial,water: float):
	var bank := Vector3(pad.x,pad.y,pad.z0)/256.0
	var pale := Color("acccd3")
	var copper := Color("b87345")
	var rope := Color("bd9161")
	var ink := Color("283239")
	var lamp := Color("e8ddc5")
	# Low launch against the first open water. A high skyline disappears
	# above the 45 degree framing. Keep this profile below the promenade.
	var keel := water-bank.y+0.08
	kit.space.origin = Vector3(8.7,keel,-18.23)
	kit.box(0,0.36,0,8.57,0.71,1.89,ink,kit.METAL)
	kit.box(0,0.74,0,9.03,0.106,2.12,copper,kit.METAL)
	for side in [-1,1]:
		kit.beam(Vector3(side*4.09,0.36,0),Vector3(side*4.95,0.88,0),0.23,1.77,ink)
		kit.box(side*3.62,1.03,0,0.09,0.54,0.097,ink,kit.METAL)
	kit.box(-0.26,1.23,0,5.35,0.98,1.54,ink)
	kit.box(-0.26,1.78,0,5.76,0.143,1.95,pale,kit.METAL)
	for i in 8:
		kit.box(-2.52+i*0.64,1.36,0.78,0.46,0.357,0.059,Color("ffc989"),kit.LIT)
	kit.drum(Vector3(-1.53,2.27,0),0.36,0.898,ink)
	kit.drum(Vector3(-1.53,2.47,0),0.367,0.16,copper)
	kit.box(1.44,2.17,0,1.14,0.72,1.16,ink)
	kit.box(1.44,2.54,0,1.35,0.09,1.35,pale)
	kit.box(1.44,2.24,0.588,0.91,0.31,0.033,lamp,kit.LIT)
	# The waterline remains distant in the street camera. A raked
	# mast and its open rig identify the ferry in the gap over the rail.
	kit.beam(Vector3(0.51,1.77,0),Vector3(0.02,4.86,0),0.13,0.143,pale)
	for side in [-1,1]:
		kit.beam(Vector3(0.05,4.53,0),Vector3(side*3.613,1.256,0),0.067,0.076,ink)
	kit.box(0.206,3.38,0,2.09,0.093,0.124,copper,kit.METAL)
	kit.space = Transform3D.IDENTITY
	var y := 1.52
	for x in [5.0,7.0,9.0,12.0,14.0,16.0]:
		kit.box(x,0.365,-1.36,0.68,0.61,0.677,ink,kit.METAL)
		for rail in [0.681,1.385]:
			kit.box(x,rail,-1.36,0.65,0.122,0.651,copper,kit.METAL)
		kit.box(x,1.732,-1.36,0.74,0.143,0.737,ink,kit.METAL)
		if x in [9.0,16.0]:
			kit.drum(Vector3(x,1.951,-1.36),0.373,0.314,BRASS)
			kit.drum(Vector3(x,2.274,-1.36),0.26,0.351,lamp,kit.LIT,16)
			kit.drum(Vector3(x,2.506,-1.36),0.412,0.139,ink)
			kit.globe(Vector3(x,2.576,-1.36),0.25,0.197,copper,true)
			for side in [-1,1]:
				kit.box(x+side*0.254,2.285,-1.36,0.043,0.41,0.096,ink,kit.METAL)
	# Rope loop on the first cleats. A single orange life ring hangs on
	# the harbor side, well outside the shot lane and the legal hold.
	for legs in [[5.0,7.0],[7.0,9.0],[9.0,12.0],[12.0,14.0],[14.0,16.0]]:
		var p := Vector3(legs[0],y,-1.05)
		for n in 8:
			var t := (n+1)/8.0
			var q := Vector3(lerpf(legs[0],legs[1],t),y-0.569*sin(PI*t),-1.05)
			kit.beam(p,q,0.087,0.09,rope,0)
			p=q
	for i in 20:
		var a := i*TAU/20
		var b := (i+1)*TAU/20
		var center := Vector3(10.47,0.979,-0.798)
		var p := center+Vector3(sin(a),cos(a),0)*0.559
		var q := center+Vector3(sin(b),cos(b),0)*0.559
		kit.beam(p,q,0.176,0.193,pale if i%5==0 else Color("ab4b2f"),0)
	kit.box(10.47,0.216,-0.351,13.88,0.241,0.502,pale)
	kit.box(10.47,0.366,-0.351,13.88,0.068,0.57,ENAMEL,kit.METAL)
	for n in 13:
		kit.box(4.098+n*1.062,0.405,-0.351,0.742,0.012,0.208,BONE,kit.METAL)
	var pier = kit.facade(root,bank,0,material)
	pier.name = "FerryRope"
	for x in [9.0,16.0]:
		kit.spill(pier,Vector3(x,2.327,-0.72),4.17)
		var glow := pier.get_child(-1) as OmniLight3D
		glow.light_color = pale
		glow.omni_range = 8.94
		glow.light_volumetric_fog_energy = 1.46

	# At 45 degrees the first water visible from the pad is nearly 40 m
	# away. Put the low glint on that plane, behind the ferries and pier,
	# never on a walkable plank. No scrolling texture or clock dependence.
	var wake := MeshInstance3D.new()
	wake.name = "DawnWake"
	var surface := PlaneMesh.new()
	surface.size = Vector2(32,35)
	wake.mesh = surface
	var dawn := ShaderMaterial.new()
	dawn.shader = Shader.new()
	dawn.shader.code = WAKE
	wake.material_override = dawn
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.visibility_range_end = 97
	wake.position = Vector3(bank.x+10.5,water+0.049,bank.z-20.13)
	root.add_child(wake)

const WAKE := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, fog_disabled;
void fragment() {
	vec2 p = UV * vec2(32.,35.);
	float pulse = sin(p.y*5.9 + 1.53*sin(p.x*1.68 + p.y*.32));
	float flecks = sin(p.y*18.5 + .78*sin(p.x*2.14) + pulse*.71);
	float drift = abs(UV.x-.55 + .036*flecks + .041*pulse);
	float bar = 1.-smoothstep(.0,.17,drift);
	float spark = smoothstep(1.21,1.79,flecks+pulse);
	float falloff = 1.-smoothstep(.31,.49,max(abs(UV.x-.5),abs(UV.y-.5)));
	vec3 ice = vec3(.055,.21,.31)*(.79+.19*flecks+.26*spark);
	vec3 dawn = vec3(.97,.53,.19)*(.48+.54*spark);
	ALBEDO = ice + dawn*bar;
	ALPHA = .71*falloff;
}
"""

static func spire(kit,root: Node3D,pad: Dictionary,material: ShaderMaterial):
	var hub := Vector3(pad.x,pad.y,pad.z)/256.0
	var steel := Color("536675")
	var ceramic := Color("9ba39f")
	var water := -4.0-hub.y
	kit.drum(Vector3(0,water,0),1.39,1.37,steel,0,12)
	kit.drum(Vector3(0,water+0.69,0),1.32,0.32,ceramic,0,12)
	for leg in 3:
		kit.space.basis = Basis(Vector3.UP,TAU*leg/3)
		kit.beam(Vector3(0,water+0.68,1.13),Vector3(0,2.11,0.31),0.176,0.176,steel)
		kit.beam(Vector3(0,2.08,0.31),Vector3(0,6.37,1.14),0.17,0.17,steel)
		kit.box(0,7.86,1.13,0.154,3.27,0.154,steel,kit.METAL)
		kit.box(0,9.74,1.13,0.098,1.21,0.098,ceramic,kit.METAL)
		for rung in 3:
			kit.box(0,6.51+rung*0.67,1.13,0.161,0.27,0.161,ceramic)
		for platform in [6.36,5.32,2.02,0.45]:
			var radius := 0.78 if platform<3.0 else 1.14
			kit.beam(Vector3(0,platform,radius),Vector3(0.866*radius,platform,-0.5*radius),0.12,0.14,steel)
	kit.facade(root,hub+Vector3(4,0,-32.1),0,material)
