extends Control
## Home sits above a live view of Residential Wedge. No run advances here.
const MODES := ["tutorial","quick","standard","daily","history","settings","quit"]
const OPTIONS := ["Field training","Quick","Standard","Daily","Run history","Settings","Quit"]
const DETAIL := [
	"Learn to break contact and extract.",
	"Three contracts. One shortcut. Both bosses.",
	"Take the long route through Transit Cut.",
	"New seed at midnight UTC. Normal only.",
	"Review runs saved on this device.",
	"Text, graphics, sound and vibration.",
	"Close the game."
]
const INK := Color("06141f")
const MINT := Color("79ffda")
const GOLD := Color("ffc768")
const DIM := Color("b6cee0")
const CONTENT := Rect2(1502,36,356,76)
var index := 0
var pad := false
var profile := {}
var date := ""
var confirm_quit := false
var face := FontVariation.new()
var _a11y_rows: Array[Control] = []

func _ready():
	face.base_font = ThemeDB.fallback_font
	face.variation_embolden = 0.8
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1920,1080)
	accessibility_name = "Ultimate Surveillance Survivor Title Menu" + (" • Civic Seam" if preload("res://calendar.gd").civic_enabled() else "")
	accessibility_live = AccessibilityServer.LIVE_POLITE
	for i in OPTIONS.size():
		var item := Control.new()
		item.mouse_filter = MOUSE_FILTER_IGNORE
		item.position = Vector2(92, 351 + 74 * i)
		item.size = Vector2(726, 68)
		item.accessibility_name = OPTIONS[i]
		item.accessibility_description = DETAIL[i]
		add_child(item)
		_a11y_rows.append(item)
	_sync_accessibility()
	hide()

func _sync_accessibility():
	var current_label: String = "Confirm quit" if confirm_quit else OPTIONS[index]
	accessibility_description = "%s: %s. Press %s for Content and local kits." % [current_label, DETAIL[index], "X" if pad else "C"]
	for i in _a11y_rows.size():
		_a11y_rows[i].accessibility_name = "Confirm quit" if (i == index and confirm_quit) else OPTIONS[i]
		_a11y_rows[i].accessibility_description = ("Selected. " if i == index else "") + DETAIL[i]

func _notification(what: int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and confirm_quit:
		confirm_quit = false
		_sync_accessibility()
		queue_redraw()

func open(data: Dictionary, day: String, controller: bool):
	profile = data
	date = day
	pad = controller
	confirm_quit = false
	_sync_accessibility()
	show()
	queue_redraw()

func event_action(event: InputEvent) -> String:
	var key: int = event.keycode if event is InputEventKey else -1
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	pad = event is InputEventJoypadButton
	queue_redraw()
	if key==KEY_C or button==JOY_BUTTON_X or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and CONTENT.has_point(event.position)):
		confirm_quit=false
		return "content"
	var accept := key in [KEY_ENTER,KEY_KP_ENTER] or button==JOY_BUTTON_A
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		var at: Vector2 = event.position
		if not Rect2(92,351,726,518).has_point(at):
			return ""
		var row := floori((at.y-351)/74)
		if row!=index:
			confirm_quit = false
		index = row
		accept = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	elif key==KEY_UP or button==JOY_BUTTON_DPAD_UP:
		index = posmod(index-1,MODES.size())
		confirm_quit = false
	elif key==KEY_DOWN or button==JOY_BUTTON_DPAD_DOWN:
		index = (index+1)%MODES.size()
		confirm_quit = false
	elif key==KEY_ESCAPE or button==JOY_BUTTON_B:
		confirm_quit = false
	if accept:
		if MODES[index]=="quit" and not confirm_quit:
			confirm_quit = true
			_sync_accessibility()
			return ""
		_sync_accessibility()
		return MODES[index]
	_sync_accessibility()
	return ""

func _text(x: float,y: float,text: String,px: int,color: Color,width := 800):
	var actual := px
	while actual>30 and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x>width:
		actual -= 1
	draw_string(face,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,actual,color)

func _draw():
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(1008,0),Vector2(879,1080),Vector2(0,1080)]),Color("04131ef4"))
	draw_line(Vector2(1008,0),Vector2(879,1080),Color("80ffdb90"),2)
	for i in 5:
		draw_line(Vector2(102+i*17,67),Vector2(90+i*17,96),MINT if i<4 else GOLD,9)
	_text(208,96,"U L T I M A T E",36,MINT)
	if preload("res://calendar.gd").civic_enabled():
		_text(565,96,"CIVIC SEAM",36,GOLD,238)
		_text(808,96,"R6",32,DIM,78)
	_text(86,208,"SURVEILLANCE",98,Color.WHITE,815)
	_text(86,315,"SURVIVOR",109,Color.WHITE)
	for i in OPTIONS.size():
		var top := 351+74*i
		var active := index==i
		var selected := GOLD if confirm_quit else MINT
		if active:
			draw_rect(Rect2(92,top,726,68),selected)
			_text(729,top+53,"→",50,INK)
		else:
			draw_line(Vector2(92,top+68),Vector2(818,top+68),Color("244055"),2)
		_text(119,top+51,"%02d" % (i+1),34,INK if active else DIM)
		_text(211,top+53,"Confirm quit" if active and confirm_quit else OPTIONS[i],44,INK if active else Color.WHITE)
	_text(92,930,DETAIL[index],36,GOLD,740)
	_text(92,1013,"D-pad   Browse      A   Select" if pad else "↑ ↓   Browse      Enter   Select",36,DIM,732)
	draw_rect(CONTENT,Color("04131eed"))
	draw_rect(CONTENT,Color("7babae"),false,2)
	_text(1524,89,"X" if pad else "C",40,MINT,45)
	_text(1582,88,"Local kits   ↗",36,Color.WHITE,254)
	var awards := preload("res://awards.gd").labels(profile.get("unlocks",{}))
	draw_rect(Rect2(932,970,988,110),Color("04131eea"))
	draw_rect(Rect2(932,970,988,3),Color("719795"))
	_text(975,1016,"RESIDENTIAL WEDGE    /    DUSK",33,MINT,887)
	var footer := date+" UTC" if index==3 else "Saved runs   •   %d" % profile.get("receipts",[]).size()
	if awards and index!=3:
		footer = "Earned    /    "+awards.front()+"    +"+str(awards.size()-1) if awards.size()>1 else awards.front()
	_text(975,1060,footer if profile else "Profile unavailable   •   Session only",36,Color.WHITE,885)

var _corner: Node3D
var _evening: Environment

func leave_corner(eye: Camera3D):
	if is_instance_valid(_corner): _corner.hide()
	if _evening and eye.environment==_evening: eye.environment=null

# A stage for the live menu only. Gameplay always reinstates the city camera.
# The real courier, kiosk 71 and wet intersection are already in the scene.
func frame_corner(eye: Camera3D, courier: Node3D, weather: Environment, lens: Vector3):
	var at := courier.position
	var arm := Vector3(2.05,1.95,4.6)
	eye.position = at+arm
	eye.look_at(at+Vector3.UP*1.12+Vector3(-arm.z,0,arm.x).normalized()*arm.length()*0.39)
	courier.rotation.y = 0.98-courier._yaw
	if not is_instance_valid(_corner) or _corner.get_parent()!=eye.get_parent():
		_corner = Node3D.new()
		_corner.name = "TitleBackdrop"
		eye.get_parent().add_child(_corner)
		_evening = weather.duplicate()
		_evening.background_color = Color("566d79")
		_evening.ambient_light_color = Color("a2c6df")
		_evening.ambient_light_energy = 0.72
		_evening.fog_enabled = true
		_evening.fog_light_color = Color("344c65")
		_evening.fog_depth_begin = 8
		_evening.fog_depth_end = 46
		_evening.fog_density = 0.74
		_evening.fog_depth_curve = 0.98
		_evening.tonemap_exposure = 0.73
		_evening.adjustment_enabled = true
		_evening.adjustment_contrast = 1.09
		_evening.adjustment_saturation = 0.94
		_span(at)
		_waterfront(at)
		_last_crossing(at,lens)
		# An enamel notice and a real light pool on the title corner.
		var notice := Label3D.new()
		notice.position = at+Vector3(-7.76,3.2,-16.05)
		notice.rotation.y = 0.43
		notice.text = "EVERY STEP\nACCOUNTED FOR"
		notice.font_size = 65
		notice.pixel_size = 0.0052
		notice.outline_size = 3
		notice.modulate = Color("ffe4b5")
		_corner.add_child(notice)
		var pool := OmniLight3D.new()
		pool.position = at+Vector3(-10.5,2.1,-12)
		pool.light_color = Color("ffd3a1")
		pool.light_energy = 4.5
		pool.omni_range = 8
		_corner.add_child(pool)
		for side in [-1,1]:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("ffc57c") if side<0 else Color("89cdff")
			lamp.light_energy = 3.1
			lamp.omni_range = 6
			lamp.position = at+Vector3(side*1.7,2.8,-1.6 if side<0 else 1.4)
			_corner.add_child(lamp)
	_corner.show()
	eye.environment = _evening

# Reuse the district foundry for the title's near silhouettes. The
# suspended lamp sits between the lens and the buildings, above the car.
func _span(at: Vector3):
	var k := preload("res://street_detail.gd").Kit.new()
	for lane in 2:
		var h := Vector3(-19,6.57,-8.1-lane*5.12)
		for i in range(1,15):
			var u := i/14.0
			var p := Vector3(-19+21*u,6.57-1.43*sin(u*PI),-8.1-u*2.82-lane*5.12)
			k.beam(h,p,0.043,0.043,k.BLACK)
			if i%3==2:
				k.drum(p,0.077,0.26,k.BRASS,k.METAL,8)
				k.drum(p,0.088,0.14,k.IRON,k.METAL,8)
			h = p
	var lamp := Vector3(-10,4.75,-9.31)
	k.lantern(lamp.x,lamp.y,lamp.z,Color("ffe3ad")*1.8)
	k.beam(lamp+Vector3.UP*0.43,Vector3(-13.4,5.33,-14),0.04,0.04,k.BLACK)
	k.beam(lamp+Vector3.UP*0.43,Vector3(-12,7.2,-7.5),0.04,0.04,k.BLACK)
	var shape := MeshInstance3D.new()
	shape.mesh = k.build()
	shape.position = at
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shape.material_override = paint
	_corner.add_child(shape)

func _waterfront(at: Vector3):
	var blocks := []
	# Tiered rooflines, cornices and lit office bays in three depth bands.
	for tier in 3:
		for col in 15:
			var x := -64.0+col*5.7-tier*2.2
			var z := -37.0-tier*10.0
			var floors := 3+(col*7+tier*3)%4+tier*2
			var height := floors*2.6
			var shade := Color("142737").lerp(Color("526069"),float((col*7)%5)/6.0)
			blocks.append([Vector3(x,height*0.5-2,z),Vector3(5.5,height+4,5),shade])
			blocks.append([Vector3(x,height,z),Vector3(5.7,0.48,5.3),Color("102434")])
			blocks.append([Vector3(x-0.72,height+0.64,z),Vector3(2.5,1.3,3),shade])
			# The nearest roofs screen the low floors behind them.
			for floor_index in range(tier*3,floors):
				for bay in 4:
					var lit := (bay*11+floor_index*5+col*7+tier*5)%13<3
					var glass := Color("cbad8d") if lit else Color("182936")
					var window := Vector3(x-1.95+1.3*bay,1.8+floor_index*2.6,z+2.55)
					blocks.append([window,Vector3(0.83,1.29,0.13),glass])
					blocks.append([window+Vector3(0,0.19,0.075),Vector3(0.90,0.13,0.07),shade])
	# Frontage and enameled poster share the same batch as the distant skyline.
	for side in [-1,1]:
		blocks.append([Vector3(-7.86+side*1.18,1.97,-16.32-side*0.54),Vector3(0.11,3.96,0.14),Color("4c6262")])
	blocks.append([Vector3(-7.86,3.2,-16.3),Vector3(3.1,1.55,0.15),Color("c39556")])
	blocks.append([Vector3(-7.83,3.2,-16.24),Vector3(3.0,1.45,0.16),Color("0c2831")])
	var solid := BoxMesh.new()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	solid.material = finish
	var street := MultiMesh.new()
	street.transform_format = MultiMesh.TRANSFORM_3D
	street.use_colors = true
	street.mesh = solid
	street.instance_count = blocks.size()
	for idx in blocks.size():
		var yaw := 0.43 if idx>=blocks.size()-2 else 0.0
		street.set_instance_transform(idx,Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(blocks[idx][1]),blocks[idx][0]))
		street.set_instance_color(idx,blocks[idx][2])
	var skyline := MultiMeshInstance3D.new()
	skyline.multimesh = street
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skyline.position = at
	_corner.add_child(skyline)

# A stationary fan of light over the title set only. The operating view uses
# the kernel's clipped field. This prop never creates a sensor or an actor.
func _last_crossing(at: Vector3, lens: Vector3):
	var center := at+Vector3(-1.72,0.038,-0.58)
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow := Color(1.0,0.65,0.25,0.33)
	var rim := Color(1.0,0.62,0.19,0.052)
	for i in 40:
		var a := TAU*i/40.0
		var b := TAU*(i+1)/40.0
		var edge := center+Vector3(cos(a)*1.18,0.0,sin(a)*1.45)
		var next := center+Vector3(cos(b)*1.18,0.0,sin(b)*1.45)
		fan.set_color(glow)
		fan.add_vertex(lens)
		fan.set_color(rim)
		fan.add_vertex(edge)
		fan.add_vertex(next)
		fan.set_color(Color(1.0,0.63,0.22,0.28))
		fan.add_vertex(center)
		fan.set_color(rim)
		fan.add_vertex(next)
		fan.add_vertex(edge)
	# Broken specular streaks from the car, the municipal eye and
	# suspended lamp on the same additive material as the title light.
	for source: Vector3 in [Vector3(-4.52,0.022,-3.11),Vector3(-7.91,0.022,-9.63),Vector3(-10,0.022,-9.31)]:
		var axis := Vector3(2.05-source.x,0,4.6-source.z).normalized()
		var tangent := axis.cross(Vector3.UP)
		var tint := Color("73e1ef") if source.z< -9.5 else Color("ffbe72")
		for i in 31:
			var s := sin(i*7.91)
			var t := float(i)/30
			var pos := at+source+axis*(0.39+3.1*t)+tangent*(s*0.069)
			var width := tangent*(0.17+0.11*cos(1.321*i))
			tint.a = (1.0-t)*(0.29+0.085*s)
			fan.set_color(tint)
			fan.add_vertex(pos-width)
			fan.add_vertex(pos+width)
			fan.add_vertex(pos+axis*0.071)
	var light := StandardMaterial3D.new()
	light.vertex_color_use_as_albedo = true
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var beam := MeshInstance3D.new()
	beam.mesh = fan.commit()
	beam.material_override = light
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.name = "Trace"
	_corner.add_child(beam)
	var headlamp := OmniLight3D.new()
	headlamp.position = at+Vector3(-4.5,1.04,-2.65)
	headlamp.light_color = Color("ffbd65")
	headlamp.light_energy = 2.3
	headlamp.omni_range = 3.6
	_corner.add_child(headlamp)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.071,0.036,11.8)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("ab9475")
	steel.roughness = 0.18
	steel.metallic = 0.6
	rail.material = steel
	for side in [-1,1]:
		var line := MeshInstance3D.new()
		line.mesh = rail
		line.rotation.y = 0.33
		line.position = at+Vector3(-4.9,0.027,-4.0)+line.basis*Vector3(0.52*side,0,1)
		_corner.add_child(line)
