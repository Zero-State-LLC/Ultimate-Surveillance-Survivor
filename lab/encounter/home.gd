extends Control
## Home sits above a live view of Residential Wedge. No run advances here.
const MODES := ["tutorial","quick","standard","daily","history","settings","quit"]
const OPTIONS := ["Field training","Quick","Standard","Daily","Run history","Settings","Quit"]
const DETAIL := [
	"Learn to break contact and extract.",
	"Three contracts. One shortcut. Both bosses.",
	"Cross all seven districts to reach the water.",
	"A shared route each UTC day. Fixed Normal.",
	"Inspect private receipts on this device.",
	"Text, contrast, feedback and audio.",
	"Close the game."
]
const INK := Color("06141f")
const MINT := Color("79ffda")
const GOLD := Color("ffc768")
const DIM := Color("b6cee0")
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
	accessibility_name = "Ultimate Surveillance Survivor Title Menu"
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
	accessibility_description = "%s: %s" % [current_label, DETAIL[index]]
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
	var awards := preload("res://awards.gd").labels(profile.get("unlocks",{}))
	draw_rect(Rect2(1112,916,742,118),Color("04131eea"))
	_text(1146,965,"RESIDENTIAL WEDGE    /    DUSK",35,MINT,677)
	var footer := date+" UTC" if index==3 else "Local records   •   %d runs" % profile.get("receipts",[]).size()
	if awards and index!=3:
		footer = "Earned    /    "+awards.front()+"    +"+str(awards.size()-1) if awards.size()>1 else awards.front()
	_text(1146,1013,footer if profile else "Profile unavailable   •   Session only",36,Color.WHITE,679)
