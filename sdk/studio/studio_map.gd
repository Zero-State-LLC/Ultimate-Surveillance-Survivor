extends Control
## Projection only. Coordinates and bounds for the live overlays come from
## City.compile. Invalid edits show a placement grid without any playable data.
const UI := preload("res://studio_ui.gd")
const Source := preload("res://world_source.gd")
const City := preload("res://sdk_city.gd")
const Q := float(Source.TUNING.unit)
const M := float(City.GRID)
const WATER := Color("0b1a24")
const LINE := Color("203540")
const ROUTE := Color("6ecbbd")
const WALK := {"slate":Color("354558"), "harbor":Color("234551"), "moss":Color("304d43")}

signal district_picked(index: int)
signal placement_requested(cell: Vector2i)

var district := 0
var mode := "Route"
var layers := {"Ramps":true, "Cover":true, "Signals":true, "Objectives":true}
var _city := {}
var _world := {}
var _problem := -1
var _cell := 1.0
var _origin := Vector2.ZERO
var _tips := []
var _hover := Vector2i(99, 99)


func _ready() -> void:
	clip_contents = true
	accessibility_name = "District plan. Select a district or use the inspector."
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	gui_input.connect(_point)
	mouse_exited.connect(func():
		_hover = Vector2i(99, 99)
		queue_redraw())


func present(city: Dictionary, recipe: Dictionary, index: int, problem: int) -> void:
	_city = city
	_world = recipe
	district = index
	_problem = problem
	queue_redraw()


func _project() -> void:
	var center := size * 0.5
	if mode == "Grid":
		_cell = minf(size.x, size.y) / 9.0
		_origin = center
		return
	if mode == "Detail":
		var row: Dictionary = _city.districts[district]
		_cell = minf(size.x, size.y)
		_origin = center - Vector2(row.x, row.z) * _cell
		return
	var bounds := Rect2(_location(0), Vector2.ZERO)
	for i in _city.districts.size():
		bounds = bounds.expand(_location(i))
	var fit := (size - Vector2(38, 48)) / (bounds.size + Vector2.ONE)
	_cell = maxf(1, minf(fit.x, fit.y))
	_origin = center - bounds.get_center() * _cell


func _location(index: int) -> Vector2:
	var row: Dictionary = _city.districts[index]
	return Vector2(clampi(row.x, -4, 4), clampi(row.z, -4, 4))


func _at(x: float, z: float) -> Vector2:
	return _origin + Vector2(x, z) * (_cell / (M * Q))


func _bounds(r: Dictionary) -> Rect2:
	return Rect2(_at(r.x0, r.z0), Vector2.ZERO).expand(_at(r.x1, r.z1))


func _point(event: InputEvent) -> void:
	if mode == "Detail" or not event is InputEventMouse:
		return
	_project()
	var cell := Vector2i(((event.position - _origin) / _cell).round())
	if cell != _hover:
		_hover = cell
		queue_redraw()
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for i in _city.districts.size():
		if _location(i) == Vector2(cell):
			district_picked.emit(i)
			return
	if mode == "Grid" and absi(cell.x) <= 4 and absi(cell.y) <= 4:
		placement_requested.emit(cell)


func _get_tooltip(at: Vector2) -> String:
	for i in range(_tips.size() - 1, -1, -1):
		if _tips[i][0].has_point(at):
			return _tips[i][1]
	return ""


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), WATER)
	if not _city or size.x < 50 or size.y < 50:
		return
	_project()
	_tips.clear()
	_grid()
	if _world:
		if layers.Ramps:
			for l in _world.links:
				var rect := _bounds(l)
				var color := ROUTE if l.gate in ["open", "quick"] else UI.GOLD
				draw_rect(rect, color)
				draw_dashed_line(_at(l.a[0], l.a[2]), _at(l.b[0], l.b[2]), WATER, 1.5, 4)
				_tips.append([rect.grow(3), "Ramp   /   " + l.gate.capitalize()])
		for i in _world.surfaces.size():
			_pad(i, _bounds(_world.surfaces[i]), true)
		if mode != "Grid":
			_overlays()
	else:
		var side := Vector2.ONE * _cell * 0.75
		for i in _city.districts.size():
			_pad(i, Rect2(_origin + _location(i) * _cell - side / 2, side), false)
		_caption("DRAFT   /   Preview paused", Vector2(12, 23), UI.FAULT, 15)
	for i in _city.districts.size():
		if mode == "Detail" and i != district:
			continue
		_tag(i)
	if mode == "Detail" and _world:
		_caption("− Z", Vector2(size.x / 2 - 12, 22), UI.MIST)
		_caption("+ Z", Vector2(size.x / 2 - 12, size.y - 10), UI.MIST)


func _grid() -> void:
	if mode == "Grid":
		for x in range(-4, 5):
			for z in range(-4, 5):
				var center := _origin + Vector2(x, z) * _cell
				var rect := Rect2(center - Vector2.ONE * _cell / 2, Vector2.ONE * _cell)
				draw_rect(rect, LINE, false, 1)
				_caption("%d,%d" % [x, z], center + Vector2(-13, 5), Color("7f9da7"), 13)
				if _hover == Vector2i(x,z):
					draw_rect(rect.grow(-1), UI.FOAM, false, 2)
		return
	var step := _cell / (8.0 if mode == "Detail" else 4.0)
	for x in int(size.x / step) + 1:
		var start := Vector2(fposmod(_origin.x, step) + x * step, 0)
		draw_line(start, start + Vector2(0, size.y), LINE)
	for z in int(size.y / step) + 1:
		var start := Vector2(0, fposmod(_origin.y, step) + z * step)
		draw_line(start, start + Vector2(size.x, 0), LINE)


func _pad(index: int, rect: Rect2, valid: bool) -> void:
	var row: Dictionary = _city.districts[index]
	var surface: Color = WALK.get(_city.theme, LINE) if valid else LINE
	var rim := UI.FAULT if index == _problem else UI.FOAM if index == district else UI.MIST
	var selected := index in [district, _problem]
	draw_rect(rect, surface.lightened(0.08) if selected else surface)
	draw_rect(rect, rim, false, 3 if selected else 1)
	_tips.append([rect, "%02d    %s\nGrid %d, %d    /    %d m" % [index + 1, row.name, row.x, row.z, row.height]])
	if mode != "Grid":
		draw_rect(rect.grow(-_cell / 16), Color(1, 1, 1, 0.11), false)
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			var span: Vector2 = axis * rect.size / 2
			draw_dashed_line(rect.get_center() - span, rect.get_center() + span, Color(1,1,1,0.22), 1, 5)


func _tag(index: int) -> void:
	var row: Dictionary = _city.districts[index]
	var center := _origin + _location(index) * _cell
	var accent := UI.FAULT if index == _problem else UI.FOAM if index == district else UI.PAPER
	var text := str(index + 1) if index != _problem else "!" + str(index + 1)
	if mode == "Grid":
		draw_circle(center, 11, WATER)
		_caption(text, center + Vector2(-5, 6), accent, 16)
	elif mode == "Route":
		var width := _cell - 7
		var at := center + Vector2(-width / 2, _cell * 0.39)
		draw_rect(Rect2(at, Vector2(width, 24)), Color(WATER, 0.74))
		var title: String = text + "  " + row.name.left(24)
		var font := get_theme_default_font()
		if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > width:
			while title.length() > 1 and font.get_string_size(title + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > width:
				title = title.left(-1)
			title += "…"
		draw_string(font, at + Vector2(0, 18), title, HORIZONTAL_ALIGNMENT_CENTER, width, 15, accent)


func _overlays() -> void:
	if layers.Cover or layers.Ramps:
		for solid in _world.solids:
			var gate: bool = solid.kind == "gate"
			if not (layers.Ramps if gate else layers.Cover):
				continue
			var rect := _bounds(solid)
			if not rect.intersects(Rect2(Vector2.ZERO, size)):
				continue
			draw_rect(rect, UI.FAULT if gate else UI.GOLD)
			draw_rect(rect, WATER, false)
			_tips.append([rect.grow(3), "Gate   /   " + solid.until.capitalize() if gate else "Cover   /   " + solid.kind.capitalize()])
	if layers.Signals:
		for p in _world.sockets:
			_mark(p)
		for p in _world.spawns:
			_mark(p)
	if layers.Objectives:
		for p in _world.slots:
			_mark(p)


func _mark(p: Dictionary) -> void:
	if mode == "Detail" and p.surface != _world.surfaces[district].id:
		return
	var pos := _at(p.x, p.z)
	if not Rect2(Vector2.ZERO, size).has_point(pos):
		return
	var r := 8.0 if mode == "Detail" else clampf(_cell / 38, 2.5, 5)
	var title := str(p.kind).capitalize()
	var tip := title
	var color := UI.PAPER
	match p.kind:
		"camera":
			color = UI.GOLD
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-r, -r), pos + Vector2(r, -r), pos + Vector2(0, r)]), color)
		"relay":
			color = UI.GOLD
			draw_circle(pos, r * 1.45, color, false, 2.0, true)
		"arrival":
			title = "Spawn"
			tip = "Spawn   /   %d ticks of warning" % p.warningTicks
			color = UI.FAULT
			draw_line(pos - Vector2.RIGHT * r, pos + Vector2.RIGHT * r, color, 2)
			draw_line(pos - Vector2.UP * r, pos + Vector2.UP * r, color, 2)
		_:
			tip += "   /   " + ", ".join(p.requires)
			if p.has("holdTicks"):
				color = UI.FOAM
				draw_circle(pos, p.radius * _cell / (M * Q), color, false, 1.5, true)
			draw_colored_polygon(PackedVector2Array([pos + Vector2.RIGHT * r, pos + Vector2.DOWN * r, pos + Vector2.LEFT * r, pos + Vector2.UP * r]), color)
	_tips.append([Rect2(pos - Vector2.ONE * r, Vector2.ONE * r * 2).grow(3), tip])
	if mode == "Detail" and (p.kind != "relay" or district != 4 or not layers.Objectives):
		var width := get_theme_default_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		if p.kind == "disrupt" and layers.Signals:
			title += " + Relay"
			width = get_theme_default_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_caption(title, pos + Vector2(-width / 2, 27), color, 14)


func _caption(text: String, at: Vector2, color: Color, font_size := 15) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
