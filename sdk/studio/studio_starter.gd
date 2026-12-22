extends Button
## Template selector. City icons use the template's actual pad and link plan.
const UI := preload("res://studio_ui.gd")
const Kit := preload("res://sdk_kit.gd")
const Source := preload("res://world_source.gd")
const DESCRIPTIONS := {
	"harbor":["City", "Waterfront turn", Color("70d6c1")],
	"compact":["City", "Folded route", Color("becb85")],
	"standard":["City", "Long eastbound route", Color("9dc4e2")],
	"player":["Player", "Courier with accessory slot", Color("70d6c1")],
	"enemy":["Enemy", "Victorian Vendor", Color("becb85")],
	"boss":["Boss", "Algorithmic Moderate", Color("efbd79")],
}

var kind: String
var caption: Array
var color: Color
var plan: Array


func _init(template: String) -> void:
	kind = template
	caption = DESCRIPTIONS[kind]
	color = caption[2]
	plan = Kit.template(kind).declaration.get("districts", [])
	accessibility_name = "New %s   /   %s   /   %s" % [caption[0], Kit.NAMES[kind], caption[1]]
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(260, 244)
	add_theme_stylebox_override("normal", UI.plate(UI.PANEL, UI.EDGE, 1))
	add_theme_stylebox_override("hover", UI.plate(Color("1c3641"), color, 2))
	add_theme_stylebox_override("focus", UI.plate(Color.TRANSPARENT, UI.GOLD, 2))


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(19, 32), caption[0].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
	draw_string(font, Vector2(size.x - 38, 34), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, color)
	var zone := Rect2(16, 47, size.x - 32, size.y - 130)
	draw_rect(zone, UI.WELL)
	for i in 9:
		var origin := zone.position + Vector2(zone.size.x * (i + 1) / 10, 0)
		draw_line(origin, origin + Vector2(0, zone.size.y), Color("142c37"))
	for i in 5:
		var origin := zone.position + Vector2(0, zone.size.y * (i + 1) / 6)
		draw_line(origin, origin + Vector2(zone.size.x, 0), Color("142c37"))
	if plan:
		_city(zone)
	else:
		_badge(zone)
	draw_string(font, Vector2(17, size.y - 45), Kit.NAMES[kind], HORIZONTAL_ALIGNMENT_LEFT, size.x - 34, 22, UI.PAPER)
	draw_string(font, Vector2(18, size.y - 18), caption[1], HORIZONTAL_ALIGNMENT_LEFT, size.x - 34, 15, UI.MIST)


func _city(zone: Rect2) -> void:
	var scale_px := minf(zone.size.x / 5.4, zone.size.y / 3.1)
	var dots := PackedVector2Array()
	for d in plan:
		dots.append(Vector2(d.x * 0.87 - d.z * 0.66, d.x * 0.29 + d.z * 0.55) * scale_px)
	var bounds := Rect2(dots[0], Vector2.ZERO)
	for p in dots:
		bounds = bounds.expand(p)
	for i in dots.size():
		dots[i] += zone.get_center() - bounds.get_center()
	for link in Source.PLAN.links:
		draw_line(dots[link[0]-1], dots[link[1]-1], color, 4, true)
	for i in dots.size():
		var corners := PackedVector2Array()
		for v in [Vector2(-0.52,0.08), Vector2(-0.07,-0.28), Vector2(0.52,-0.08), Vector2(0.07,0.28)]:
			corners.append(dots[i] + v * scale_px)
		var shade := UI.GOLD if i == 6 else color
		draw_colored_polygon(corners, shade.darkened(0.34))
		corners.append(corners[0])
		draw_polyline(corners, shade, 1.6, true)
		draw_circle(dots[i], 2.4, UI.INK, true, -1, true)


func _badge(zone: Rect2) -> void:
	var center := zone.get_center()
	var r := 0.41 * minf(zone.size.x, zone.size.y)
	for i in 12:
		draw_arc(center, r, i * TAU / 12 + 0.045, (i + 1) * TAU / 12 - 0.045, 9, UI.EDGE, 2, true)
	match kind:
		"player":
			_face(center, r, [-6,3,-5,-4,-2,-7,2,-7,5,-4,6,3,3,7,-3,7], color)
			_face(center, r, [-4,-2,0,-4,4,-2,3,3,0,5,-3,3], UI.INK)
			_face(center, r, [-2,1,2,1,2,2,-2,2], UI.GOLD)
		"enemy":
			_face(center, r, [-8,-1,-4,-5,4,-5,8,-1], color)
			_face(center, r, [-6,0,6,0,4,5,-4,5], color.darkened(0.25))
			_face(center, r, [-3,1,3,1,3,4,-3,4], UI.INK)
			draw_circle(center + Vector2(0,r * 0.25), r * 0.09, UI.GOLD, true, -1, true)
		"boss":
			_face(center, r, [-8,-5,-3,-3,0,-8,3,-3,8,-5,5,1,-5,1], color)
			_face(center, r, [-5,2,5,2,0,8], color.darkened(0.28))
			_face(center, r, [-2,0,0,-3,2,0,0,3], UI.INK)


func _face(center: Vector2, r: float, steps: Array, fill: Color) -> void:
	var vertices := PackedVector2Array()
	for i in range(0, steps.size(), 2):
		vertices.append(center + Vector2(steps[i], steps[i + 1]) * (r / 10))
	draw_colored_polygon(vertices, fill)
