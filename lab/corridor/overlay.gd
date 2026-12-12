extends CanvasLayer
## U-02. Read-only HUD in a 1920×1080 design space. The shell owns all input.
const Cast := preload("res://cast.gd")
const INK := Color("071420f0")
const PAPER := Color("fcf6e8")
const MINT := Color("63f6d0")
const SUN := Color("ffbf50")
const RED := Color("ff6864")
const MUTED := Color("b6c8ce")
const SLATE := Color("30434f")
const GOALS := ["Civic Plaza", "Service Seam", "Grid Junction", "Search Daemon", "The Moderate", "Phoenix Steps"]
const OPTIONS := {
	"signalJammer":"Reduce exposure gains and heat reinforcements.",
	"ricochetPulse":"Bounce a shot after a defeat or camera hit.",
	"ghostStep":"Dodge faster and briefly evade camera contact.",
	"shortMemory":"Start losing exposure sooner after breaking contact.",
	"deadAir":"Block a pulse shortly after dodging.",
	"longWire":"Increase the range of your second hit.",
	"closedCircuit":"Bounce on surviving enemies and skip camera rebounds.",
	"longFade":"Extend camera immunity after a dodge.",
	"slipstream":"Cross a field during a dodge to reduce its cooldown."
}
var _canvas := Node2D.new()
var _heading := Label.new()
var _detection := Label.new()
var _destination := Label.new()
var _contact := Label.new()
var _heavy := FontVariation.new()
var _s: Dictionary
var _camera: Camera3D
var _state: String
var _factor := 1.0
var _hit := {}
var _hits := []
var _impacts := []
var _damage := Label.new()
var _last_tick := -1
var _last_seed: int

func _ready() -> void:
	layer = 10
	_damage.name = "Damage"
	_damage.z_index = 1
	_damage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage.add_theme_color_override("font_color",PAPER)
	_damage.add_theme_color_override("font_outline_color",INK)
	_damage.add_theme_constant_override("outline_size",7)
	add_child(_damage)
	_heavy.base_font = ThemeDB.fallback_font
	_heavy.variation_embolden = .63
	add_child(_canvas)
	_canvas.draw.connect(_paint)
	for title in [_detection, _destination, _heading, _contact]:
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_font_override("font",_heavy)
		_canvas.add_child(title)

func _label(label: Label, text: String, x: float, y: float, size: int, color: Color) -> void:
	label.position = Vector2(x,y)
	if label.text != text:
		label.text = text
		label.add_theme_font_size_override("font_size",size)
		label.add_theme_color_override("font_color",color)

func impact_positions() -> Array:
	return _impacts.map(func(e):return e.pos)

func hit_origins() -> Array:
	return _hits.map(func(e):return e.origin)

func present(s: Dictionary, camera: Camera3D, status: String, events: Array = []) -> void:
	if s.tick < _last_tick or s.seed != _last_seed or s.tick == 0:
		_hit = {}
		_hits.clear()
		_impacts.clear()
	_hits = _hits.filter(func(h):return s.tick-h.tick < 42)
	_impacts = _impacts.filter(func(h):return s.tick-h.tick < 12)
	_last_tick = s.tick
	_last_seed = s.seed
	for event in events:
		if event.type == "playerDamaged":
			_hit = event.duplicate(true)
			_hits.append(_hit)
		elif event.type in ["projectileHit","projectileBlocked","echoHit","cameraDestroyed"] or (event.type == "projectileMissed" and event.get("reason") == "cover"):
			_impacts.append(event.duplicate(true))
	_s = s
	_state = status
	_camera = camera
	_factor = get_viewport().get_visible_rect().size.x / 1920.0
	_canvas.scale = Vector2.ONE * _factor
	var terminal := status == "failure"
	var shown := _hits.filter(func(h):return h.tick == s.tick) if terminal else _hits
	_damage.visible = not shown.is_empty() and status in ["running","failure"]
	if _damage.visible:
		var total := 0
		var kinds := PackedStringArray()
		for hit in shown:
			total += int(hit.amount)
			var label: String = hit.damageKind.capitalize().to_upper()
			if label not in kinds:
				kinds.append(label)
		_damage.text = "−%d HP   /   %s" % [total," + ".join(kinds)]
		_damage.add_theme_font_size_override("font_size",roundi(20*_factor))
		_damage.size = Vector2(1120,50) * _factor
		_damage.position = Vector2(400,468 if terminal else 104) * _factor
	_detection.visible = status == "running"
	_destination.visible = _detection.visible
	_heading.visible = not _detection.visible
	_contact.visible = _detection.visible and s.cameras.any(func(lens): return lens.contact)
	if _contact.visible:
		_label(_contact,"CAMERA CONTACT",53,179,16,RED)
	if _detection.visible:
		_label(_detection,s.detection.to_upper(),84,45,20,_alert_color())
		_label(_destination,GOALS[s.stage],1602,67,23,PAPER)
	else:
		var title: String = {"paused":"Paused","choice":"Choose a countermeasure" if s.pending == 1 else "Choose a specialization",
			"success":"Extraction complete","invalid":"Run invalid","failure":"Signal lost"}.get(status,"Run ended")
		_label(_heading,title,592,329,44,PAPER)
	_canvas.queue_redraw()

func _alert_color() -> Color:
	match _s.detection:
		"hidden": return MINT
		"observed", "tracked": return SUN
		_: return RED

func _project(p: Vector2, h := 0.0) -> Vector2:
	return _camera.unproject_position(Cast.world(p,h)) / _factor

func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
	if w > 0 and h > 0:
		_canvas.draw_rect(Rect2(x,y,w,h),color)

func _card(x: float, y: float, w: float, h: float, accent: Color) -> void:
	_box(x,y+4,w,h,Color("03132143"))
	_box(x,y,w,h,INK)
	_box(x,y,4,h,accent)
	_box(x+4,y,w-4,1,Color("adcddd44"))

func _text(value: String, x: float, y: float, size := 18, color := PAPER, bold := false) -> void:
	_canvas.draw_string(_heavy if bold else ThemeDB.fallback_font, Vector2(x,y),value,
		HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _arrow(p: Vector2, d: Vector2, size: float, tint: Color) -> void:
	var side := d.orthogonal()
	_canvas.draw_colored_polygon([p+d*size,p-d*size+side*.71*size,p-d*.52*size,p-d*size-side*.71*size],tint)

func _diamond(p: Vector2, tint: Color) -> void:
	_canvas.draw_circle(p,18,INK)
	_canvas.draw_polyline([p+Vector2.UP*12,p+Vector2.RIGHT*12,p+Vector2.DOWN*12,
		p+Vector2.LEFT*12,p+Vector2.UP*12],tint,2.5,true)
	_canvas.draw_circle(p,3,tint)

func _key(value: String, x: float, y: float, w: float) -> void:
	_box(x,y,w,29,SLATE)
	_box(x,y+28,w,1,MUTED)
	var extent := _heavy.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,15)
	_text(value,x+round((w-extent.x)/2),y+20,15,PAPER,true)

func _vitals() -> void:
	var color := _alert_color()
	_card(34,32,340,132,color)
	if _contact.visible:
		_card(34,170,202,39,RED)
	var eye := Vector2(61,59)
	_canvas.draw_polyline([eye+Vector2(-13,0),eye+Vector2(-6,-7),eye+Vector2(6,-7),eye+Vector2(13,0),
		eye+Vector2(6,7),eye+Vector2(-6,7),eye+Vector2(-13,0)],color,2.1,true)
	_canvas.draw_circle(eye,3.8,color)
	_text("%d  /  %d" % [_s.hp,_s.max_hp],246,66,18,PAPER,true)
	_box(56,83,11,21,PAPER)
	_box(51,88,21,11,PAPER)
	_box(84,88,267,11,SLATE)
	_box(84,88,267.0*_s.hp/_s.max_hp,11,MINT if _s.hp*3 > _s.max_hp else RED)
	for i in range(1,10):
		_box(84+26.7*i,88,2,11,INK)
	_text("EXPOSURE",53,129,15,MUTED,true)
	_text("%04d   /   %d" % [_s.exposure,_s.limits.max_exposure],239,129,15,color,true)
	_box(53,139,298,6,SLATE)
	_box(53,139,298.0*_s.exposure/_s.limits.max_exposure,6,color)
	if _s.floor:
		_box(53+298.0*minf(1.0,float(_s.floor)/_s.limits.max_exposure),136,2,12,PAPER)

func _objective() -> void:
	var at := _project(_s.pos)
	var goal := _project(_s.objective)
	var delta := goal-at
	var dir := delta.normalized() if delta.length_squared() > .01 else Vector2.UP
	var meters: float = _s.pos.distance_to(_s.objective)*Cast.UNIT
	var caption := "REACH"
	if _s.armed:
		caption = "HOLD  /  %.1f s" % (_s.remaining/60.0)
	elif _s.wave:
		caption = "CLEAR   /   WAVE " + _s.wave
	elif _s.phase:
		caption = _s.phase.capitalize().to_upper()
	elif _s.stage >= 3:
		caption = "DEFEAT"
	var pin := goal-Vector2(0,125 if _s.wave or _s.stage in [3,4] else 55)
	# Clamp the marker to the playfield with the arrow pointing toward the true destination.
	var edge := pin.clamp(Vector2(52,194),Vector2(1868,936))
	var tint := MINT if _s.armed else SUN
	if not pin.is_equal_approx(edge):
		_canvas.draw_circle(edge,22,INK)
		_arrow(edge,dir,12,tint)
	elif delta.length() > 78:
		_diamond(pin,tint)
	_card(1522,32,364,91,tint)
	_canvas.draw_arc(Vector2(1563,77),23,0,TAU,40,SLATE,2,true)
	_arrow(Vector2(1563,77),dir,13,tint)
	_text(caption,1603,59,15,tint,true)
	_text("%.1f m" % meters,1800,91,18,PAPER,true)

func _controls() -> void:
	var cooldown := "Dodge"
	if _s.dodge > 0:
		cooldown = "Dodge %.1f s" % (_s.dodge/60.0)
	_card(34,991,790,56,MUTED)
	_key("WASD",53,1004,63)
	_text("or arrows   Move",125,1025)
	_key("SPACE",293,1004,72)
	_text(cooldown,376,1025,18,MINT if _s.dodge == 0 else MUTED)
	_key("ESC",511,1004,48)
	_text("Pause",569,1025)
	_key("R",649,1004,29)
	_text("Retry",686,1025)
	_key("Q",747,1004,29)
	_text("Exit",782,1025,16)
	_card(1515,966,371,81,MINT)
	_text(_s.weapon.capitalize(),1536,1000,22,PAPER,true)
	_text("AUTO TARGET",1745,998,15,MINT,true)
	var status := "Ready"
	if _s.sync:
		status = "Sync   %.1f s" % (_s.sync_left/60.0)
	elif _s.prime:
		status = "Primed"
	elif _s.focus_count:
		status = "Focus   %d" % _s.focus_count
	elif _s.target >= 0:
		status = "Target acquired"
	if _s.ghost:
		status = "Ghost"
	elif _s.shield:
		status = "Pulse shield"
	elif _s.attenuating:
		status = "Attenuating"
	_text(status,1536,1029,17,SUN)
	var spec: String = _s.spec if _s.spec else _s.base
	_text(spec.capitalize(),1721,1029,17,MUTED)

func _world_labels() -> void:
	var head := _project(_s.pos,1.94)
	var feet := _project(_s.pos)
	# Permanent screen-space courier indicator above the roofline, including behind cover.
	_arrow(head-Vector2(0,17),Vector2.DOWN,12,INK)
	_arrow(head-Vector2(0,17),Vector2.DOWN,8,MINT)
	for side in [-1,1]:
		_canvas.draw_arc(feet,26,PI*side*.5+1.2,PI*side*.5+1.94,12,INK,4,true)
		_canvas.draw_arc(feet,26,PI*side*.5+1.2,PI*side*.5+1.94,12,MINT,2,true)
	var warning := ""
	for lens in _s.cameras:
		if lens.hp <= 0:
			continue
		var p := _project(lens.pos,2.65)
		if lens.contact:
			_canvas.draw_line(_project(lens.origin,.04),feet,RED,2,true)
		var color := RED if lens.contact else SUN
		_box(p.x-17,p.y-8,34,11,INK)
		for i in lens.max_hp:
			_box(p.x-14+i*10,p.y-5,8,5,color if i < lens.hp else SLATE)
		if lens.id == _s.target or lens.id == _s.secondary:
			_canvas.draw_arc(_project(lens.anchor,2.25),19,0,TAU,32,PAPER,2,true)
	for e in _s.enemies:
		var p := _project(e.pos,1.84)-Vector2(0,15)
		var telegraph: bool = e.state == "telegraph"
		var w := 68 if e.encounter in ["boss","elite"] else 35
		_box(p.x-w*.5-2,p.y-2,w+4,8,INK)
		_box(p.x-w*.5,p.y,w*float(e.hp)/e.max_hp,4,RED if e.aware else SUN)
		if telegraph:
			_canvas.draw_circle(p-Vector2(0,16),11,INK)
			_canvas.draw_arc(p-Vector2(0,16),11,-PI/2,TAU*(1.0-float(e.timer)/maxi(1,e.duration))-PI/2,24,RED,3,true)
			_text("!",p.x-3,p.y-10,16,RED,true)
			warning = e.attack.capitalize().to_upper()
	for effect in _impacts:
		var impact := _project(effect.pos,.84)
		var expansion := 6.0 + float(_s.tick-effect.tick)*1.4
		_canvas.draw_arc(impact,expansion,0,TAU,20,INK,5,true)
		_canvas.draw_arc(impact,expansion,0,TAU,20,PAPER,2.6,true)
	for source in hit_origins():
		var from := _project(source) - feet
		if from.length() > 1:
			_arrow(feet+from.normalized()*51,-from.normalized(),13,RED)
	if _s.lethal:
		warning = "LETHAL THREAT"
	if warning:
		var width := _heavy.get_string_size(warning,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		_card(940-width*.5,43,width+40,44,RED)
		_text(warning,960-width*.5,72,18,RED,true)

func _modal() -> void:
	var choice := _state == "choice"
	var paused := _state == "paused"
	_box(0,0,1920,1080,Color("06111e85"))
	var accent := RED if _state in ["failure","invalid"] else SUN if choice else MINT
	_card(544,258,832,564 if choice else 440,accent)
	_text("CIVIC SEAM     /     %02d:%02d" % [floori(_s.tick/3600.0),floori(_s.tick/60.0)%60],593,312,17,accent,true)
	if choice:
		_text("Press a number to continue",594,424,20,MUTED)
		for i in _s.choices.size():
			var code: String = _s.choices[i]
			var y: int = 452+i*99
			_box(592,y,735,88,Color("152b39"))
			_key(str(i+1),614,y+28,35)
			_text(code.capitalize(),676,y+34,22,SUN,true)
			_text(OPTIONS.get(code,""),676,y+65,18)
	else:
		var summary := "%d defeated      %d / %d cameras down      %d HP" % [_s.stats.defeats,_s.destroyed,_s.limits.lens_count,_s.hp]
		_text(summary,593,444,22)
		if _state == "failure" and _damage.visible:
			# The separate label retains every source from the terminal tick.
			_box(592,508,736,2,RED)
		elif _state == "invalid":
			_text("The run could not be verified.",593,495,20,RED)
		else:
			_text(GOALS[_s.stage]+"    /    "+_s.detection.capitalize(),593,495,20,MUTED)
		_box(592,551,736,1,SLATE)
		if paused:
			_key("ESC",593,604,50)
			_text("Resume",655,626,20,MINT,true)
		_key("R",818,604,34)
		_text("Retry",865,626,20)
		_key("Q",993,604,34)
		_text("Exit",1040,626,20)

func _paint() -> void:
	if _s.is_empty() or not is_instance_valid(_camera):
		return
	if _state == "running":
		_world_labels()
		_objective()
		_vitals()
		_controls()
	else:
		_modal()
