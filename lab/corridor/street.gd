extends Node3D
## One non-authoritative scene. The kernel supplies every blocking footprint, including gates.
const M := preload("res://adapter.gd").METRES
## Civic Seam palette (docs/art/ART_DIRECTION.md). Albedo stays in the lower-middle range so
## that light, not paint, decides what is bright. Saturated colour is reserved for information.
const PAINT := ["8a5f55", "4f7f7b", "b9ab98", "5c6a78", "9a7c66", "6c7870", "a67769"]
const LAMP := Color("ffb866")
const WINDOW := Color("ffc47a")
const GLASS := ["264353","345363","416075","1d3e52","7d9ca1"]
var cover := Node3D.new()
var previous: Array = []
var previous_gates: Array = []
var batch: Array = []
var origin := Transform3D.IDENTITY
var initialized := false
var details: Array = []

func present(s: Dictionary, camera: Camera3D, _status: String) -> void:
	if not initialized:
		cover.name = "Cover"
		add_child(cover)
		light_scene(camera)
		build_quay()
		initialized = true
	if s.solids != previous or s.gate_rects != previous_gates:
		rebuild(s.solids,s.gate_rects)
		previous = s.solids.duplicate()
		previous_gates = s.gate_rects.duplicate()
	var targets := [s.pos]
	for e in s.enemies:
		targets.append(e.pos)
	for c in s.cameras:
		if c.hp > 0:
			targets.append(c.pos)
	for part in details:
		var tall := true
		var bounds: Rect2 = part.bounds
		for p in targets:
			var foot := Vector3(p.x*M,0,-p.y*M)
			var ray := camera.global_position - foot
			var end: Vector3 = foot + ray * (float(part.height) / maxf(ray.y,1.0))
			if segment_hits(bounds.grow(0.25), Vector2(foot.x,foot.z), Vector2(end.x,end.z)):
				tall = false
				break
		part.art.visible = tall

func segment_hits(box: Rect2, a: Vector2, b: Vector2) -> bool:
	if box.has_point(a) or box.has_point(b):
		return true
	var d := b-a
	var mid := (a+b)*0.5-box.get_center()
	var h := box.size*0.5
	return absf(mid.x) <= h.x+absf(d.x)*0.5 and absf(mid.y) <= h.y+absf(d.y)*0.5 and absf(mid.cross(d)) <= h.x*absf(d.y)+h.y*absf(d.x)

func light_scene(camera: Camera3D) -> void:
	# Overcast late afternoon. Flat neutral sky light carries the frame, a soft key gives form
	# and one shadow direction, and practicals (lamps, shop fronts, windows) are small accents.
	var low := OS.get_cmdline_user_args().has("--performance")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("5c676b")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a3a9ab")
	env.ambient_light_energy = 0.78
	env.ssao_enabled = not low
	env.ssao_radius = 1.0
	env.ssao_intensity = 2.5
	env.fog_enabled = true
	env.fog_density = 0.008
	env.fog_light_color = Color("8d999b")
	env.fog_light_energy = 0.8
	env.fog_sun_scatter = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.name = "Key"
	sun.light_color = Color("c9cfd4")
	sun.light_energy = 0.5
	# Penumbra filtering costs about 2 ms at 1440p, so the Performance preset keeps plain shadows.
	sun.light_angular_distance = 0.0 if low else 5.0
	sun.shadow_blur = 1.5 if low else 2.5
	sun.rotation_degrees = Vector3(-46, -42, 0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.025
	sun.shadow_opacity = 0.5
	sun.directional_shadow_max_distance = 72
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)

## One warm pool. Only practicals that exist as geometry may call this.
func pool(parent: Node3D, at: Vector3, energy: float, reach: float, cone := 0.0, tint := LAMP) -> void:
	var lamp: Light3D
	if cone > 0.0:
		var spot := SpotLight3D.new()
		spot.spot_range = reach
		spot.spot_angle = cone
		spot.spot_angle_attenuation = 0.7
		spot.spot_attenuation = 1.3
		spot.rotation_degrees.x = -90
		lamp = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = reach
		omni.omni_attenuation = 1.4
		lamp = omni
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.light_specular = 0.6 if cone > 0.0 else 0.12
	lamp.shadow_enabled = false
	lamp.position = at
	parent.add_child(lamp)

## Paint goes through one grade so the hundreds of literal swatches stay one family:
## lower value, less chroma, slight cool shift. glow > 0 marks an emissive practical and
## bypasses the grade.
static func grade(c: Color) -> Color:
	var v := pow(c.v, 1.25) * 0.82
	return Color.from_hsv(c.h, c.s * 0.6, v) * Color(0.99, 1.0, 1.01)

func block(x:float, y:float, z:float, w:float, h:float, d:float, rgb:String, tilt:=0.0, glow:=0.0) -> void:
	var t := Transform3D(Basis(Vector3.UP,tilt) * Basis.from_scale(Vector3(w,h,d)),Vector3(x,y,z))
	var paint := Color(rgb) if glow > 0.0 else grade(Color(rgb))
	batch.append([origin*t,paint.srgb_to_linear(),glow])

var _paint: ShaderMaterial

func paint_material() -> ShaderMaterial:
	if _paint == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
varying float glow;
void vertex(){
	glow=INSTANCE_CUSTOM.x;
}
void fragment(){
	ALBEDO=COLOR.rgb*(1.0-min(glow,1.0)*0.6);
	ROUGHNESS=0.78;
	EMISSION=COLOR.rgb*glow*0.5;
}
"""
		_paint = ShaderMaterial.new()
		_paint.shader = shader
	return _paint

func flush(parent:Node3D, label:String, mesh:Mesh=null) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.mesh = mesh if mesh else BoxMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.instance_count = batch.size()
	for i in batch.size():
		multi.set_instance_transform(i,batch[i][0])
		multi.set_instance_color(i,batch[i][1])
		multi.set_instance_custom_data(i,Color(batch[i][2],0,0,0))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	node.material_override = paint_material()
	parent.add_child(node)
	batch.clear()
	return node

func rebuild(solids:Array, gates:Array) -> void:
	for child in cover.get_children():
		child.free()
	details.clear()
	for i in solids.size():
		var r: Rect2 = solids[i]
		var a := Rect2(r.position.x*M,-r.end.y*M,r.size.x*M,r.size.y*M)
		var center := a.get_center()
		var gate := gates.has(r)
		var wall := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(a.size.x,0.76,a.size.y)
		wall.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = grade(Color("b94431" if gate else "65747a"))
		material.roughness = 0.8
		wall.material_override = material
		wall.position = Vector3(center.x,0.38,center.y)
		wall.name = ("Gate" if gate else "Wall") + str(i)
		cover.add_child(wall)
		var w := a.size.x
		var d := a.size.y
		var ht := 1.35 if gate else (4.65 if i < 2 else 2.2 + 0.25 * (i % 4))
		var paint: String = PAINT[i % PAINT.size()]
		block(center.x,0.79,center.y,w,0.06,d,"ffc345" if gate else "84938d")
		if minf(w,d) > 1.0:
			for k in int(w / 0.26):
				block(a.position.x+0.18+k*0.26,0.824,center.y,0.065,0.006,d*0.91,"657679")
		flush(wall.get_parent(),"Coping"+str(i))
		origin = Transform3D(Basis.IDENTITY,Vector3(center.x,0,center.y))
		block(0,(0.82+ht)/2,0,w,ht-0.82,d,"bd4438" if gate else paint)
		if gate:
			for k in 9:
				block((k-4)*w/9,ht+0.02,0,w/9,0.035,d,"322f38" if k%2 else "efb43f")
		else:
			if w > 1.2 and d > 1.2:
				# Cornice, transoms and inset shades. All stay over the exact footprint.
				block(0,2.06,0,w,0.15,d,"e3c694")
				for k in maxi(2,int(w*3.25)):
					var bars := maxi(2,int(w*3.25))
					block((k+0.5)*w/bars-w/2,2.18,d/2-0.041,w/bars,0.17,0.085,"cf673b" if k%2 else "eee0bb")
			if i < 2:
				for side in [-1,1]:
					block(0,4.09,side*(d*0.5),w,0.075,0.056,"d3aa79")
					block(side*(w*0.5),4.09,0,0.056,0.075,d,"d3aa79")
				for k in int(w/0.92):
					var offset := (k+0.5)*w/int(w/0.92)-w*0.5
					block(offset,3.21,d/2,0.74,1.39,0.062,"e7cda8")
					var on := (k*3+i)%3 == 0
					block(offset,3.22,d/2+0.036,0.63,1.27,0.03,"eeb878" if on else "324b5f",0.0,0.8 if on else 0.0)
					block(offset,3.36,d/2+0.06,0.64,0.065,0.025,"d1bda3")
				for k in int(d/1.05):
					var offset := (k+0.5)*d/int(d/1.05)-d*0.5
					block(w/2,3.22,offset,0.074,1.39,0.91,"e7cda8")
					block(w/2+0.042,3.22,offset,0.032,1.28,0.78,"28465b")
					block(w/2+0.055,3.36,offset,0.034,0.063,0.78,"dcc6a9")
			for k in maxi(1,int(w/0.9)):
				var panes := maxi(1,int(w/0.9))
				var px := (k+0.5)*w/panes-w/2
				var lit := (i*7+k*3)%4 == 0
				block(px,1.48,d*0.5,w/panes*0.82,0.94,0.028,"f2b06a" if lit else "1b3949",0.0,1.0 if lit else 0.0)
				if lit and (i+k)%2 == 0:
					pool(wall,Vector3(px,1.12,d*0.5+1.1),0.6,4.0,0.0,WINDOW)
				block(px,1.94,d*0.5,w/panes*0.86,0.055,0.09,"d6c6a8")
			for k in maxi(1,int(d)):
				var pz := (k+0.5)*d/maxi(1,int(d))-d/2
				var warm := (i*5+k*3)%5 == 0
				block(w*0.5,1.55,pz,0.025,1.28,d/maxi(1,int(d))*0.85,"f2b06a" if warm else "284652",0.0,0.9 if warm else 0.0)
				block(w*0.5,1.88,pz,0.04,0.06,d/maxi(1,int(d))*0.85,"a2ccc9")
			block(0,ht,0,w,0.14,d,"e5d8bd")
			block(0,ht+0.08,0,w-0.19,0.05,d-0.19,"495861")
			block(0,ht+0.14,0,w*0.68,0.065,d*0.7,"606d6c")
			if minf(w,d)>1.3:
				block(0,ht+0.31,0,0.83,0.35,0.9,"c9d2ce")
				for k in 6:
					block(0,ht+0.49,(k-2.5)*0.11,0.66,0.01,0.06,"52636d")
		origin = Transform3D.IDENTITY
		var art := flush(cover,"Upper"+str(i))
		details.append({"bounds":a,"art":art,"height":ht+0.5})

func build_quay() -> void:
	# All traffic markings are flush. Only Cover derives a blocking footprint.
	block(20,-0.36,-16,64,0.7,36,"746e63")
	for j in 21:
		for i in 41:
			var stone: String = ["898f93","8e9396","868c91","92969a","888e92"][(i*47+j*j*29+i*j*11)%5]
			block(i*1.2-2.4,-0.025,-j*1.5+0.6,1.178,0.05,1.482,stone)
	road(Vector3(21.6,0,-6.3),0.0,48.0,7.2,true)
	road(Vector3(8.1,0,-17.85),PI/2.0,16.2,6.8,false)
	road(Vector3(34.5,0,-17.85),PI/2.0,16.2,6.8,false)
	road(Vector3(21.6,0,-20.1),0.0,22.0,4.6,false)
	# The two approaches to the crossing. Worn bright stripes on graphite.
	for x in [3.8,12.2,30.2,38.7]:
		for i in 9:
			block(x,0.023,-3.3-0.75*i,1.8,0.007,0.38,"e5dcca")
		for side in [-1,1]:
			block(x+side*1.1,0.023,-6.3,0.08,0.007,6.7,"ddd6bf")
	for x in [8.1,34.5]:
		for i in 9:
			block(x+3-0.75*i,0.023,-10.95,0.37,0.007,1.45,"d8d7c4")
	for x in [6.0, 16.5, 24.0, 32.0, 41.0]:
		block(x,0.017,-2.55,1.8,0.02,0.25,"ad4633")
		for k in 7:
			block(x+k*0.055,0.019,-9.4,0.034,0.009,0.36,"242e35")
	# Quay edge and red-ochre loading apron.
	block(21.6,-0.65,1.08,53,1.24,1.72,"756851")
	for k in 64:
		block(k*0.8-3,0.024,0.11,0.78,0.14,0.18,"e2caa0")
		for t in 5:
			block(k*0.8-3,0.0,t*0.35+0.4,0.794,0.05,0.34,"8d644c" if (k+t)%2 else "8c6c53")
	for k in 23:
		var x := k*2.25-2.0
		block(x,0.33,0.28,0.082,0.7,0.082,"284357")
		block(x,0.69,0.28,0.115,0.055,0.115,"ffb866",0.0,2.2)
		block(x,0.085,0.28,0.21,0.15,0.21,"344758")
	for h in [0.22,0.42,0.64]:
		block(21.6,h,0.28,51,0.034,0.037,"2d4855")
	for k in 9:
		block(k*5.7,-0.52,2.0,0.32,1.6,0.32,"433f37")
		block(k*5.7,0.3,2.0,0.35,0.18,0.35,"e0c698")
	flush(self,"Embarcadero")
	# The bay sits below the pedestrian deck.
	block(21.6,-1.38,16,109,0.3,32,"1f3a42")
	var r := RandomNumberGenerator.new()
	r.seed = 1938
	for i in 2700:
		var source_x := r.randf_range(-22,63)
		var water_z := r.randf_range(2,19)
		var hue: String = ["27474f","223f47","2f525a","1d3941","2b4c54","36585e"][i%6]
		if i%11 == 0:
			hue = "6d8a86"
		block(source_x,-1.21+i%7*0.003,water_z,r.randf_range(0.05,1.0),0.009,r.randf_range(0.015,0.09),hue,0.06)
	flush(self,"Bay").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Terraces, alternating bay windows and stepped parapets around the arena.
	for i in 10:
		facade(Vector3(-1.18,0,-32.0+i*3.65), PI/2,3.59,2+i%3,i)
	for i in 12:
		facade(Vector3(2.2+i*4.45,0,-30.4),0,4.39,2+(i*5)%3,i+2)
	for i in 8:
		facade(Vector3(48.6,0,-30.6+i*4.0),-PI/2,3.94,2+(i%2),i+4)
	origin = Transform3D.IDENTITY
	flush(self,"PaintedLadies")
	for i in 12:
		var x := i*4.0
		streetlamp(Vector3(x,0,-29.35))
	for i in 6:
		streetlamp(Vector3(-0.58,0,-1-i*5))
	for i in 8:
		var z := -1.0-i*3.8
		block(44.65,0.30,z,0.72,0.53,1.6,"8b6959")
		block(44.65,1.62,z,0.17,3.25,0.19,"674e3a")
	for i in 4:
		var z := -3.6-i*6.75
		block(-0.52,0.32,z,0.8,0.6,1.21,"965337")
		block(-0.52,1.46,z,0.14,2.9,0.14,"573b32")
	flush(self,"BayFurniture")
	var tree := SphereMesh.new()
	tree.radial_segments = 10
	tree.rings = 5
	for i in 12:
		var x := -0.52 if i<4 else 44.65
		var z := -3.6-i*6.75 if i<4 else -1.0-(i-4)*3.8
		for k in 13:
			var size := r.randf_range(0.88,1.52)
			var hue: String = ["3a6652","557944","749342","759454","5b8a53"][k%5]
			block(x+r.randf_range(-0.77,0.77),2.62+k*0.078,z+r.randf_range(-0.86,0.86),size,size*1.17,size*1.23,hue,r.randf())
	flush(self,"BayOaks",tree)
	harbor()
	add_wear()

func stencil(word:String, p:Vector3, size:float, ink:String, angle:float=0.0) -> void:
	var mark := Label3D.new()
	mark.text = word
	mark.font_size = 100
	mark.pixel_size = size / 100
	mark.outline_size = 0
	mark.modulate = Color(ink)
	mark.shaded = true
	mark.rotation = Vector3(-PI/2,angle,0)
	mark.position = p
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)

func harbor() -> void:
	# Pier stencils, studded tram lanes, tactile curb stones and iron drainage covers.
	for i in 4:
		var x := 4.2+i*10.8
		stencil("PIER   %02d" % (7+2*i),Vector3(x,0.028,-0.96),0.56,"63583e")
		for side in [-1,1]:
			block(x+side*1.57,0.019,-0.98,0.044,0.011,0.73,"605446")
	for x in [8.1,20.6,34.5]:
		stencil("TRANSIT",Vector3(x,0.027,-8.67),0.59,"c0b998")
		block(x+2,0.018,-8.69,1.04,0.007,0.079,"c9bb98")
		for k in [-1,1]:
			block(x+2.38,0.018,-8.69+0.11*k,0.37,0.007,0.082,"c9bb98",0.68*k)
	for k in 86:
		for side in [-1,1]:
			block(k*0.5,0.018,-6.3+1.47*side,0.06,0.006,0.16,"31363e")
	for x in [3.8,12.2,30.2,38.7]:
		for z in [-2.42,-10.16]:
			block(x,0.016,z,1.7,0.011,0.39,"b78949")
			for k in 16:
				block(x-0.79+k*0.105,0.023,z,0.055,0.008,0.3,"cfab61")
	for x in [2.1, 9.1, 16.6, 26.0, 32.0, 40.0]:
		for z in [-3.1,-9.5]:
			block(x,0.019,z,0.52,0.007,0.28,"252e35")
			for k in 8:
				block(x-0.21+k*0.061,0.024,z,0.027,0.007,0.27,"495662")
	flush(self,"StreetHardware")
	# A bike and pedestrian strip separates the track from the ferry deck.
	for k in 6:
		var x: float = [1.0,8.0,11.0,20.0,30.0,40.0][k]
		block(x,0.01,-1.73,0.88,0.019,1.31,"458785")
		for j in 4:
			block(x,0.023,-1.25-j*0.3,0.73,0.006,0.057,"a1bbae")
	flush(self,"Wayfinding")
	for x in [2.65,22.2,38.7]:
		origin = Transform3D(Basis(Vector3.UP,-0.09),Vector3(x,-1.11,4.65))
		var color: String = "a43c27" if x<30 else "21475b"
		block(0,0.19,0,5.55,0.56,1.84,color)
		block(0,0.51,0,5.57,0.13,1.93,"f6e6bd")
		block(0,0.62,0,5.36,0.14,1.78,"927453")
		block(-0.34,0.98,0,2.48,0.75,1.54,"eee8c9")
		block(-0.34,1.47,0,2.32,0.52,1.4,"283e49")
		for k in 5:
			block(k*0.58-1.5,1.48,0,0.09,0.54,1.46,"edf0cf")
		block(-0.34,1.8,0,2.63,0.17,1.6,"f5efe1")
		block(0.03,1.97,0,0.83,0.23,0.77,"c8c8b9")
		block(-0.83,2.25,0,0.062,1.05,0.062,"243542")
		block(-1.04,2.61,0,0.41,0.23,0.04,"d8482f")
		for side in [-1,1]:
			block(0,0.89,side*0.87,5.3,0.044,0.05,"eedbb7")
			for k in 7:
				block(k*0.85-2.55,0.72,side*0.87,0.039,0.42,0.039,"ede1be")
			for k in 3:
				block(k*1.81-1.86,0.36,side,0.28,0.54,0.28,"1e333c")
	origin = Transform3D.IDENTITY
	flush(self,"FerrySlips")

func road(center:Vector3, angle:float, length:float, width:float, rails:bool) -> void:
	origin = Transform3D(Basis(Vector3.UP,angle),center)
	block(0,0.005,0,length,0.009,width,"444951")
	for side in [-1,1]:
		var z: float = side*(width/2-0.2)
		block(0,0.011,z,length,0.002,0.28,"596166")
		block(0,0.012,side*(width/2-0.42),length,0.003,0.052,"d6cdb9")
		block(0,0.012,side*0.09,length,0.003,0.061,"dc9a3d")
		if rails:
			block(0,0.011,side*1.47,length,0.003,0.8,"514e4b")
			block(0,0.014,side*1.47,length,0.004,0.13,"202834")
			block(0,0.016,side*1.47,length,0.004,0.052,"858883")
	for k in int(length/2):
		block(-length/2+2*k+0.3,0.016,width/2-0.6,0.36,0.005,0.037,"b6a582")
	origin = Transform3D.IDENTITY

func streetlamp(p:Vector3) -> void:
	block(p.x,1.93,p.z,0.085,3.86,0.085,"203543")
	block(p.x,0.26,p.z,0.25,0.52,0.25,"243844")
	block(p.x,3.83,p.z+0.42,0.06,0.06,0.87,"233747")
	block(p.x,3.79,p.z+0.92,0.21,0.14,0.42,"1d3441")
	block(p.x,3.71,p.z+0.92,0.18,0.035,0.37,"ffd9a0",0.0,4.0)
	pool(self,Vector3(p.x,3.66,p.z+0.92),2.4,6.5,58.0)

func facade(at:Vector3, yaw:float, w:float, floors:int, index:int) -> void:
	origin = Transform3D(Basis(Vector3.UP,yaw),at)
	var h := 3.0*floors+0.26
	var col: String = PAINT[index%PAINT.size()]
	var edge: String = "d3cbaa" if index%2 else "eadac4"
	block(0,h/2,-3.15,w,h,6.3,col)
	var open := index%3 != 1
	block(0,1.26,0.035,w*0.87,2.49,0.08,"e9a45c" if open else "223541",0.0,0.75 if open else 0.0)
	if index%3 == 0:
		pool(self,origin*Vector3(0,2.1,1.6),0.9,5.0,0.0,WINDOW)
	for j in 5:
		block((j-2)*w*0.21,1.23,0.12,0.077,2.5,0.16,edge)
	for k in 12:
		var x := (k-5.5)*w*0.078
		block(x,2.36,0.49,w*0.079,0.09,0.98,"dfdac2" if k%2 else "984831" if index%2 else "2a5961")
		block(x,2.24,0.95,w*0.079,0.21,0.06,"f4e6c8" if k%2 else "9b533c" if index%2 else "1d4052")
	for f in range(1,floors):
		var height := 3.0*f+0.16
		block(0,height-0.1,0.12,w,0.17,0.71,edge)
		for k in 3:
			var x := (k-1)*w*0.283
			var width := w*0.244
			var z := 0.31 if k==1 else 0.13
			block(x,height+1.34,z,width+0.14,2.34,z*2+0.11,edge)
			var lit := (f*5+k*7+index*3)%6 == 0
			block(x,height+1.34,2*z+0.077,width,2.08,0.08,"e8b274" if lit else GLASS[(f+k+index)%GLASS.size()],0.0,0.7 if lit else 0.0)
			block(x,height+1.38,2*z+0.14,width,0.067,0.055,edge)
			block(x,height+1.42,2*z+0.13,0.043,2,0.055,edge)
			block(x,height+0.27,2*z+0.12,width+0.14,0.14,0.22,edge)
			block(x,height+2.51,2*z+0.12,width+0.14,0.11,0.22,edge)
	for k in 11:
		block((k-5)*w*0.088,h-0.31,0.17,0.16,0.3,0.4,edge)
	block(0,h-0.1,-3.0,w,0.17,6.93,edge)
	block(0,h+0.07,-3.0,w,0.17,6.78,col)
	block(0,h+0.17,-3.1,w-0.38,0.04,6.02,"485663")
	block(0,h+0.29,-3.1,w-0.68,0.2,5.65,"687278")
	block(0.47,h+0.57,-2.4,0.83,0.54,1.13,"a6aaa6")
	for k in 6:
		block(0.47,h+0.85,-2.86+k*0.18,0.66,0.048,0.10,"53636a")

func add_wear() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec2 site;
varying vec3 ink;
float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*0.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p){
	vec2 a=floor(p),t=fract(p);
	t=t*t*(3.0-2.0*t);
	return mix(mix(hash(a),hash(a+vec2(1.,0.)),t.x),mix(hash(a+vec2(0.,1.)),hash(a+vec2(1.,1.)),t.x),t.y);
}
void vertex(){
	site=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	ink=COLOR.rgb;
}
void fragment(){
	float patches=grain(site*0.8)+0.55*grain(site*3.8)+0.22*grain(site*21.);
	float wear=clamp(0.81+patches*0.21+0.13*(hash(floor(site*92.0))-0.5),0.68,1.24);
	float wet=smoothstep(0.75,1.25,patches);
	ALBEDO=ink*wear*mix(1.0,0.72,wet);
	ROUGHNESS=mix(0.66,0.3,wet);
	SPECULAR=0.6;
}
"""
	var ground := ShaderMaterial.new()
	ground.shader = shader
	$Embarcadero.material_override = ground
