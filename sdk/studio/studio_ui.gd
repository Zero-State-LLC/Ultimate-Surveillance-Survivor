extends RefCounted
## Shared colors, controls and spacing for the authoring window.
const INK := Color("09151e")
const PANEL := Color("12252f")
const WELL := Color("0c1c26")
const EDGE := Color("33515c")
const MIST := Color("abc5cf")
const PAPER := Color("eef7f6")
const FOAM := Color("77e1cb")
const GOLD := Color("fac781")
const FAULT := Color("ffab96")
const FILL := Control.SIZE_EXPAND_FILL


static func plate(color: Color, rim := Color.TRANSPARENT, border := 0, pad := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = rim
	box.set_border_width_all(border)
	box.set_corner_radius_all(7)
	box.set_content_margin_all(pad)
	return box


static func skin() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	for node_type in ["Button", "OptionButton", "LineEdit"]:
		t.set_color("font_color", node_type, PAPER)
		t.set_color("font_disabled_color", node_type, Color("8198a1"))
		t.set_stylebox("normal", node_type, plate(WELL if node_type == "LineEdit" else Color("1c3641"), EDGE, 1, 9))
		t.set_stylebox("hover", node_type, plate(Color("284855"), FOAM, 1, 9))
		t.set_stylebox("pressed", node_type, plate(Color("245350"), FOAM, 2, 9))
		t.set_stylebox("disabled", node_type, plate(WELL, EDGE, 1, 9))
		t.set_stylebox("focus", node_type, plate(Color.TRANSPARENT, GOLD, 2, 9))
	t.set_color("caret_color", "LineEdit", FOAM)
	t.set_color("selection_color", "LineEdit", Color("23656b"))
	t.set_color("font_color", "Label", PAPER)
	return t


static func attach(parent: Node, child: Control, key := "", expand := false) -> void:
	if key:
		child.name = key
	if expand:
		child.size_flags_horizontal = FILL
		child.size_flags_vertical = FILL
	parent.add_child(child)


static func box(parent: Control, vertical := true, gap := 8, expand := false) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	attach(parent, b, "", expand)
	return b


static func panel(parent: Control, pad := 16, color := PANEL, expand := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", plate(color, EDGE, 1, pad))
	attach(parent, p, "", expand)
	return p


static func label(parent: Control, title: String, size := 17, color := PAPER, wrap := false) -> Label:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	attach(parent, l)
	return l


static func spring(parent: Control) -> void:
	attach(parent, Control.new(), "", true)


static func button(parent: Control, key: String, title: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = title
	b.pressed.connect(action)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		b.add_theme_stylebox_override("normal", plate(FOAM, FOAM, 1, 9))
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_focus_color", INK)
		b.add_theme_stylebox_override("hover", plate(FOAM.lightened(0.2), PAPER, 1, 9))
		b.add_theme_color_override("font_hover_color", INK)
	attach(parent, b, key)
	return b


static func line(parent: Control, key: String, title: String, limit: int, action: Callable) -> LineEdit:
	label(parent, title, 15, MIST)
	var field := LineEdit.new()
	field.max_length = limit
	field.accessibility_name = title
	field.text_changed.connect(action)
	field.text_submitted.connect(func(_value): field.release_focus())
	attach(parent, field, key)
	return field


static func option(parent: Control, key: String, title: String, captions: Array, action: Callable) -> OptionButton:
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.accessibility_name = title
	for item in captions:
		pick.add_item(str(item))
	pick.item_selected.connect(action)
	pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	attach(parent, pick, key)
	return pick


static func scroll(parent: Control, width: int) -> BoxContainer:
	var wrap := panel(parent)
	wrap.custom_minimum_size.x = width
	var s := ScrollContainer.new()
	s.follow_focus = true
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	attach(wrap, s)
	var content := box(s, true, 7)
	content.size_flags_horizontal = FILL
	return content


static func truncate_label(parent: Control, key: String, size := 17, color := PAPER) -> Label:
	var l := label(parent, "", size, color)
	l.name = key
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = FILL
	return l
