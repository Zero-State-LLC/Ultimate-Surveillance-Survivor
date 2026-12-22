extends Control
## Live preview only. The shell applies effects and saves on explicit return.
const DEFAULTS := {
	"enlarged":false, "reduced":false, "captions":true, "contrast":false,
	"ghost":true, "rumble":false, "quality":"performance", "mix":[100,100,100]
}
var values := DEFAULTS.duplicate(true)


static func checked(raw: Variant) -> Dictionary:
	var fallback := DEFAULTS.duplicate(true)
	if not raw is Dictionary or raw.size() != DEFAULTS.size():
		return fallback
	for key in DEFAULTS:
		if DEFAULTS[key] is bool and not raw.get(key) is bool:
			return fallback
	if raw.get("quality") not in ["performance","high"]:
		return fallback
	if not raw.get("mix") is Array or raw.mix.size() != 3:
		return fallback
	var mix := []
	for level in raw.mix:
		if not (level is int or level is float) or not (0 <= level and level <= 100):
			return fallback
		if level != int(level) or int(level) % 25 != 0:
			return fallback
		mix.append(int(level))
	var result: Dictionary = raw.duplicate()
	result.mix = mix
	return result


const FIELDS := ["enlarged","reduced","captions","contrast","ghost","rumble","quality"]
const COUNT := 10
var _row := 0
var _pad := false
var _error := ""
var _session_only := false
var _notice := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1920,1080)
	accessibility_name = "Settings"
	accessibility_live = AccessibilityServer.LIVE_POLITE
	hide()


func open(saved: Dictionary, pad: bool) -> void:
	values = checked(saved)
	_row = 0
	_pad = pad
	_session_only = false
	_error = ""
	_notice = ""
	show()
	_refresh()


func event_action(event: InputEvent) -> String:
	if not visible or not event or not event.is_pressed() or event.is_echo():
		return ""
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	var button: int = event.button_index if event is InputEventJoypadButton else JOY_BUTTON_INVALID
	var result := ""
	if event is InputEventMouseButton:
		_pad = false
		if event.button_index == MOUSE_BUTTON_LEFT and Rect2(1200,952,656,108).has_point(event.position):
			return "save"
		if event.button_index == MOUSE_BUTTON_LEFT and Rect2(1200,830,616,56).has_point(event.position):
			return "backup"
		if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			return ""
		for row in COUNT:
			if Rect2(64,183+row*72,1056,66).has_point(event.position):
				_row = row
				var change := 0
				if event.button_index != MOUSE_BUTTON_LEFT:
					change = 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
				_notice = ""
				result = _adjust(change)
				_refresh()
				return result
		return ""
	elif key == KEY_ESCAPE or button == JOY_BUTTON_B:
		result = "save"
	elif key == KEY_UP or button == JOY_BUTTON_DPAD_UP:
		_row = posmod(_row-1,COUNT)
		_notice = ""
	elif key == KEY_DOWN or button == JOY_BUTTON_DPAD_DOWN:
		_row = (_row+1)%COUNT
		_notice = ""
	elif key == KEY_LEFT or button == JOY_BUTTON_DPAD_LEFT:
		_notice = ""
		result = _adjust(-1)
	elif key == KEY_RIGHT or button == JOY_BUTTON_DPAD_RIGHT:
		_notice = ""
		result = _adjust(1)
	elif key in [KEY_ENTER,KEY_KP_ENTER] or button == JOY_BUTTON_A:
		_notice = ""
		result = _adjust(0)
	elif key == KEY_B or button == JOY_BUTTON_X:
		_pad = event is InputEventJoypadButton
		_refresh()
		return "backup"
	else:
		return ""
	_pad = event is InputEventJoypadButton
	_refresh()
	return result


func _adjust(direction: int) -> String:
	if _row >= FIELDS.size():
		var channel := _row-FIELDS.size()
		var before: int = values.mix[channel]
		var after := clampi(before+25*direction,0,100) if direction else (before+100)%125
		if before == after:
			return ""
		values.mix[channel] = after
	elif FIELDS[_row] == "quality":
		values.quality = "high" if values.quality == "performance" else "performance"
	else:
		var field: String = FIELDS[_row]
		values[field] = not values[field]
	_error = ""
	_session_only = false
	return "changed"


const Palette := preload("res://large.gd")
const SLATE := Color("0d2333")
const DIM := Color("b1c6d3")
const NAMES := ["Text size","Reduced motion","Captions","High contrast","Personal best ghost",
	"Gamepad rumble","Graphics quality","Master volume","Effects volume","Music volume"]
const HELP := [
	"Enlarge text in runs and settings. The title menu stays the same.",
	"Reduce character motion and visual effects while keeping danger cues.",
	"Show important sound cues as text, even when muted.",
	"Darken panels and outline warnings and Camera fields.",
	"Show your fastest verified run when the route and setup match.",
	"Allow vibration on a compatible gamepad.",
	"Choose Performance for smoother play or High for extra visual detail.",
	"Set the volume of all audio. Choose 0% to mute the game.",
	"Adjust cues and effects independently of the music.",
	"Adjust music without changing sound effects.",
]
var _used := 0


func set_error(message: String, failed_save := false) -> void:
	if failed_save:
		_session_only = true
	_error = message
	_notice = ""
	_refresh()


func set_notice(message: String) -> void:
	_notice = message
	_error = ""
	_refresh()


func set_pad(pad: bool) -> void:
	if _pad != pad:
		_pad = pad
		_refresh()


func _value(row: int) -> String:
	if row >= FIELDS.size():
		return "%d%%" % values.mix[row-FIELDS.size()]
	match FIELDS[row]:
		"enlarged":
			return "200%" if values.enlarged else "100%"
		"quality":
			return values.quality.capitalize()
	return "On" if values[FIELDS[row]] else "Off"


func _draw() -> void:
	draw_rect(Rect2(0,0,1920,1080),Palette.INK)
	draw_rect(Rect2(64,146,1792,2),Palette.MINT)
	draw_rect(Rect2(64,936,1792,2),SLATE)
	draw_rect(Rect2(64,183+_row*72,1056,66),Palette.MINT)
	draw_rect(Rect2(1160,183,696,714),SLATE)
	draw_rect(Rect2(1200,362,616,2),Palette.INK)
	if _row >= FIELDS.size():
		var level: int = values.mix[_row-FIELDS.size()]
		for i in 4:
			draw_rect(Rect2(1200+i*156,650,148,14),Palette.MINT if i*25 < level else Palette.INK)


func _line(x: int, y: int, width: int, text: String, tint: Color, px: int = 28,
		right: bool = false, height: int = 60) -> void:
	if _used == get_child_count():
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
	var line: Label = get_child(_used)
	_used += 1
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	line.add_theme_font_size_override("font_size",maxi(36,px) if values.enlarged else px)
	line.add_theme_color_override("font_color",tint)
	line.text = text
	line.accessibility_name = text
	line.position = Vector2(x,y)
	line.size = Vector2(width,height)
	line.show()


# Lay out complete rows before first draw, including cold-start controller entry.
func _paragraph(y: int, text: String, tint: Color, px: int, max_lines := 0):
	var font := get_theme_font("font","Label")
	var actual := maxi(px,36) if values.enlarged else px
	var lines: Array[String] = []
	var row := ""
	for word in text.split(" ",false):
		var next := word if row.is_empty() else row+" "+word
		if not row.is_empty() and font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x>616:
			lines.append(row)
			row = word
		else:
			row = next
	if not row.is_empty():
		lines.append(row)
	if max_lines > 0 and lines.size() > max_lines:
		_paragraph(y,"Could not save settings.",tint,px,0)
		return
	for idx in lines.size():
		_line(1200,y+idx*52,616,lines[idx],tint,px,false,52)

func _refresh() -> void:
	_used = 0
	_line(64,40,950,"Settings",Palette.MINT,56,false,80)
	_line(1100,52,756,"LIVE PREVIEW",DIM,24,true)
	for i in COUNT:
		var active := _row == i
		var y := 186+i*72
		_line(92,y,650,("›   " if active else "")+NAMES[i],Palette.INK if active else Color.WHITE)
		_line(756,y,332,_value(i),Palette.INK if active else Palette.BLUE,28,true)
	_line(1200,216,616,"%02d   /   %02d" % [_row+1,COUNT],Palette.GOLD,24)
	_line(1200,280,616,NAMES[_row],Palette.MINT,40)
	_paragraph(392,HELP[_row],Color.WHITE,30)
	if _error:
		var message := _error if _error.length() <= 66 else "Could not save settings."
		_paragraph(690,message,Palette.ALERT,28,2)
	elif _notice:
		_line(1200,770,616,_notice,Palette.MINT,28,false,56)
	else:
		_line(1200,770,616,"Session only" if _session_only else "Save to this device",DIM,28,false,56)
	_line(1200,830,616,("X" if _pad else "B")+"   Back up profile",Palette.MINT,28,false,56)
	_line(64,972,498,"D-pad   Browse" if _pad else "↑ ↓   Browse",Palette.BLUE)
	_line(580,972,616,"← →  /  A   Change" if _pad else "← →  /  Enter   Change",Palette.MINT)
	var back := "   Back" if _session_only else "   Save and back"
	_line(1200,972,656,("B" if _pad else "Esc")+back,Color.WHITE,28,true)
	accessibility_description = "%s: %s. %s" % [NAMES[_row], _value(_row), _error if _error else (_notice if _notice else ("Session only" if _session_only else HELP[_row]))]
	for i in range(_used,get_child_count()):
		var unused: Label = get_child(i)
		unused.accessibility_name = ""
		unused.hide()
	queue_redraw()
