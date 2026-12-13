extends Control
## Title and Close only. The map mark is decorative and owns no run state.

func _ready() -> void:
	get_tree().auto_accept_quit = false
	$Exit.pressed.connect(_close)
	$Exit.grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		_close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()


func _close() -> void:
	get_tree().quit()


func _draw() -> void:
	var center := Vector2(960, 360)
	var amber := Color("faad57")
	var route := PackedVector2Array([
		Vector2(824, 560), Vector2(824, 448), Vector2(872, 400),
		Vector2(960, 400), Vector2(1040, 320), Vector2(1040, 208), Vector2(1104, 144)
	])
	for radius in [64, 116, 168, 220, 272]:
		draw_arc(center, radius, 0, TAU, 180, Color("19404a"), 1.5, true)
	draw_polyline(route, Color("75c5bc"), 5, true)
	for point in route:
		draw_circle(point, 11, Color("08141b"), true, -1, true)
		draw_circle(point, 8, amber, false, 3, true)
	draw_circle(route[3], 24, amber, false, 2, true)
	draw_circle(route[3], 7, amber, true, -1, true)
