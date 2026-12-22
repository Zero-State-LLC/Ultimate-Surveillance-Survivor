extends VBoxContainer
## The turntable has its own 3D world. Slider position is an inspection aid,
## never an animation event or a clock for the game.
const UI := preload("res://studio_ui.gd")
const Preview := preload("res://sdk_preview.gd")
const Courier := preload("res://sdk_courier.gd")
const COURIER_MOTIONS := ["idle", "run", "dodge", "fire", "hurt", "defeat", "complete"]
const ENEMY_MOTIONS := ["spawn", "warning", "attack", "recovery", "defeat"]
const EVENT_FRAMES := {"enemy":[40,48,6,12,30], "boss":[60,60,1,150,30]}
const LEVEL := {"player":0.92, "enemy":1.05, "boss":1.48}

var role := ""
var _camera := Camera3D.new()
var _preview := Preview.new()
var _actor := {}
var _motions: Array
var _clip: OptionButton
var _scrub := HSlider.new()
var _reading: Label
var _description: Label
var _play: Button
var _close: Button
var _tactical: Button
var _turn: Button
var _distant: CheckBox
var _angle := 0.25
var _phase := 0.0


func build(decl: Dictionary) -> void:
	role = decl.role
	_actor = decl
	set_process(false)
	add_theme_constant_override("separation", 10)
	var toolbar := UI.box(self, false)
	_close = UI.button(toolbar, "CloseView", "Close up", _frame.bind(false))
	_tactical = UI.button(toolbar, "Tactical", "Gameplay", _frame.bind(true))
	_close.toggle_mode = true
	_tactical.toggle_mode = true
	UI.spring(toolbar)
	if role == "enemy":
		_distant = CheckBox.new()
		_distant.text = "Distant mesh"
		_distant.tooltip_text = "Inspect the lower-detail Vendor at this same viewing angle."
		_distant.toggled.connect(func(_enabled):
			_frame(_tactical.button_pressed)
			_sample())
		UI.attach(toolbar, _distant, "Distant")
	_turn = UI.button(toolbar, "Turn", "Turn 45°", _rotate)
	var host := SubViewportContainer.new()
	host.stretch = true
	UI.attach(UI.panel(self, 1, UI.WELL, true), host, "Turntable", true)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	host.add_child(viewport)
	viewport.add_child(_camera)
	viewport.add_child(_preview)
	_camera.current = true
	_lighting(viewport)
	_floor(viewport)
	_description = UI.truncate_label(self, "ViewInfo", 16, UI.MIST)
	var row := UI.box(self, false)
	_motions = COURIER_MOTIONS if role == "player" else ENEMY_MOTIONS
	_clip = UI.option(row, "Motion", "Motion", _motions.map(func(m):return m.capitalize()), _choose)
	_clip.custom_minimum_size.x = 154
	_play = UI.button(row, "PlayMotion", "Play", _toggle)
	_play.custom_minimum_size.x = 80
	_scrub.max_value = 1.0
	_scrub.step = 0.001
	_scrub.size_flags_horizontal = UI.FILL
	_scrub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scrub.accessibility_name = "Motion phase"
	_scrub.value_changed.connect(_seek)
	UI.attach(row, _scrub, "Timeline")
	_reading = UI.label(row, "", 16, UI.FOAM)
	_reading.custom_minimum_size.x = 58
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_frame(false)
	_choose(0)


func present(decl: Dictionary) -> void:
	_actor = decl
	_sample()


func configure(motion: String, tactical: bool, distant := false) -> void:
	if _distant:
		_distant.button_pressed = distant
	_frame(tactical)
	if motion in _motions:
		_choose(_motions.find(motion))
		_seek(0.5)


func _lighting(viewport: SubViewport) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("132a36")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4cde1")
	env.ambient_light_energy = 0.78
	_camera.environment = env
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-51, -39, 0)
	key.light_color = Color("ffeed5")
	key.light_energy = 1.85
	key.shadow_enabled = true
	viewport.add_child(key)
	var edge := DirectionalLight3D.new()
	edge.rotation_degrees = Vector3(-24, 145, 0)
	edge.light_color = Color("96dce8")
	edge.light_energy = 2.0
	viewport.add_child(edge)


func _floor(viewport: SubViewport) -> void:
	# Derivative-scaled lines keep the metre grid readable at both camera
	# distances. Its fade ends before the edge of the physical plane.
	var ground := MeshInstance3D.new()
	var tile := PlaneMesh.new()
	tile.size = Vector2(166, 166)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec2 metres;
uniform float radius;
void vertex() {
	metres = VERTEX.xz;
}
void fragment() {
	vec2 rate = max(fwidth(metres), vec2(0.001));
	vec2 cell = abs(fract(metres + 0.5) - 0.5) / rate;
	float grid = 1.0 - smoothstep(0.1, 1.0, min(cell.x, cell.y));
	float distance_m = length(metres);
	float ring = 1.0 - smoothstep(0.5, 1.6, abs(distance_m - radius) / max(fwidth(distance_m), 0.001));
	float foreground = 1.0 - smoothstep(2.0, 34.0, distance_m);
	ALBEDO = vec3(0.014, 0.032, 0.046) * foreground;
	EMISSION = vec3(0.0065, 0.023, 0.037) + vec3(0.04, 0.073, 0.082) * grid * foreground
		+ vec3(0.12, 0.36, 0.33) * ring;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("radius", {"player":0.85, "enemy":1.05, "boss":1.7}[role])
	tile.material = mat
	ground.mesh = tile
	ground.position.y = -0.01
	viewport.add_child(ground)


func _rotate() -> void:
	_angle += PI / 4.0
	_frame(false)


func _frame(tactical: bool) -> void:
	_tactical.set_pressed_no_signal(tactical)
	_close.set_pressed_no_signal(not tactical)
	_turn.disabled = tactical
	if tactical:
		_camera.fov = 43
		_camera.position = Vector3(7, 25, 14)
		_camera.look_at(Vector3.ZERO)
		_description.text = "Gameplay camera   /   43° field of view   /   1 m floor grid"
	else:
		var target := Vector3.UP * float(LEVEL[role])
		_camera.fov = 35
		_camera.position = target + Vector3(0, 0.6, target.y * 4.5).rotated(Vector3.UP, _angle)
		_camera.look_at(target)
		var hint := "Check foot contact and attachment fit." if role == "player" else "Check the silhouette and warning lamps."
		_description.text = "Close up   /   1 m floor grid   /   " + hint
	if _distant and _distant.button_pressed:
		_description.text = "Distant mesh   /   " + _description.text.get_slice("   /   ", 0) + "   /   Same angle and scale"


func _choose(index: int) -> void:
	_clip.select(index)
	_seek(0.0)


func _seek(phase: float) -> void:
	if is_processing():
		_toggle()
	_phase = phase
	_sample()


func _toggle() -> void:
	if not is_processing() and _phase >= 1.0:
		_phase = 0.0
	set_process(not is_processing())
	_play.text = "Pause" if is_processing() else "Play"


func _process(delta: float) -> void:
	var motion: String = _motions[_clip.selected]
	var seconds := 1.0
	if role == "player":
		seconds = 0.30 if motion == "dodge" else Courier.CLIPS[motion][0]
	else:
		seconds = EVENT_FRAMES[role][_clip.selected] / 60.0
	_phase += delta / seconds
	if _phase >= 1.0:
		if role == "player" and Courier.CLIPS[motion][1]:
			_phase = fposmod(_phase, 1.0)
		else:
			_phase = 1.0
			_toggle()
	_sample()


func _sample() -> void:
	_scrub.set_value_no_signal(_phase)
	_reading.text = "%d%%" % roundi(_phase * 100)
	_preview.show_actor(_actor, _motions[_clip.selected], _phase, _distant != null and _distant.button_pressed)
