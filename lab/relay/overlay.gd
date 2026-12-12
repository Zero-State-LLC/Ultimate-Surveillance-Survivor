extends Control
## Navigation layer for the isolated traversal course. No writes to authority.
const Course := preload("res://route.gd")
const SUN := Color("ffca51")
const MINT := Color("72ffdc")
const WHITE := Color("f0f6f5")
const BLUE := Color("a0bcca")
const SHADOW := Color("07131df0")
const LINE := Color("33505c")
const INK := Color("07131d")
var trial: Course
var area := ""
var stopped := false
var silent := false
var record := 0
var pad := false
var flash := -100
var pulse := 0.0
var bold := FontVariation.new()

func _ready():
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.75
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_view(c: Course, district: String, paused: bool, muted: bool, best: int, controller: bool, last_tag: int):
	trial = c
	area = district
	stopped = paused
	silent = muted
	record = best
	pad = controller
	flash = last_tag

func _process(dt):
	if not stopped:
		pulse += dt
	queue_redraw()

func _label(x: float, y: float, value: String, size_px: int, color := WHITE, weight := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0):
	draw_string(bold if weight else ThemeDB.fallback_font,Vector2(x,y),value,align,width,size_px,color)

func _panel(x: float, y: float, w: float, h: float, col := SHADOW):
	draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h-12),Vector2(x+w-12,y+h),Vector2(x,y+h)]),col)

func _time(tick: int) -> String:
	return "%02d:%02d.%02d" % [floori(tick/3600.0),floori(tick/60.0)%60,floori((tick%60)*100.0/60.0)]

func _diamond(pos: Vector2, extent: float, tint: Color):
	var d := Vector2.RIGHT * extent
	draw_colored_polygon(PackedVector2Array([pos+d,pos+Vector2(0,extent),pos-d,pos-Vector2(0,extent)]),tint)

func _wayfinding():
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var player: Dictionary = trial.state.player
	var t := trial.target(trial.reached)
	var here := Vector3(player.x,player.y,player.z)/256.0
	var goal := Vector3(t.x,t.y,t.z)/256.0
	var direction := (goal-here).normalized()
	var center := cam.unproject_position(here)
	var axis := (cam.unproject_position(here+direction)-center).normalized()
	var normal := axis.orthogonal()
	var reach := minf(725.0/maxf(0.001,absf(axis.x)),332.0/maxf(0.001,absf(axis.y)))
	var distant := cam.is_position_behind(goal)
	var pt := center + axis*reach if distant else cam.unproject_position(goal)
	if (pt-center).length() > reach:
		pt = center+axis*reach
		distant = true
	var d := trial.distance_to_mark(trial.reached)
	if not distant:
		var halo := PackedVector2Array()
		for n in 49:
			var theta := TAU*n/48.0
			halo.append(cam.unproject_position(goal + Vector3(cos(theta),0.05,sin(theta))*1.25))
		draw_colored_polygon(halo,Color(SUN,0.19))
		draw_polyline(halo,INK,8,true)
		draw_polyline(halo,SUN,4,true)
		var marker := pt-Vector2(0,88+5*sin(pulse*3.5))
		draw_line(pt,marker,Color(SUN,0.75),3,true)
		_diamond(marker,26,INK)
		_diamond(marker,21,SUN)
		_diamond(marker,8,INK)
		pt = marker-Vector2(0,54)
	else:
		var shape := PackedVector2Array([pt+axis*19,pt-axis*12+normal*17,pt-axis*6,pt-axis*12-normal*17,pt+axis*19])
		draw_polyline(shape,INK,8,true)
		draw_colored_polygon(shape,SUN)
		pt -= axis*66
	if d > 3.2:
		_panel(pt.x-43,pt.y-20,86,39)
		_label(pt.x-42,pt.y+7,"%d m" % ceili(d),20,SUN,true,HORIZONTAL_ALIGNMENT_CENTER,84)
	if player.dodgeTicks > 0:
		draw_arc(center,52.0,0,TAU,60,Color(MINT,0.88),4,true)

func _draw():
	if not trial:
		return
	var p: Dictionary = trial.state.player
	if not trial.complete():
		_wayfinding()
	_panel(42,37,414,111)
	draw_rect(Rect2(42,37,5,111),SUN)
	for i in 4:
		draw_rect(Rect2(66+i*7,64-i*4,4,7+i*4),SUN)
	_label(104,72,"C I V I C    R E L A Y",18,SUN,true)
	_label(65,120,area,34,WHITE,true)
	_panel(1460,37,418,111)
	_label(1483,74,"BEACONS",18,BLUE,true)
	for i in 5:
		var pos := Vector2(1615+i*54,67)
		if i:
			draw_line(pos-Vector2(45,0),pos-Vector2(9,0),MINT if i < trial.reached else LINE,2,true)
		_diamond(pos,11,MINT if i < trial.reached else (SUN if i == trial.reached else LINE))
		if i >= trial.reached:
			_diamond(pos,6,INK)
	_label(1483,119,"FINISH" if trial.complete() else "NEXT",18,MINT if trial.complete() else BLUE,true)
	var next := "All five lit" if trial.complete() else trial.title(trial.reached)
	_label(1596,120,"Gold marker" if area == next else next,25,WHITE,true)
	_panel(42,956,330,83)
	var cd: int = p.cooldownTicks
	var ready := cd == 0
	var tint := MINT if ready else SUN
	for i in 2:
		var h := Vector2(74+i*11,990)
		draw_polyline(PackedVector2Array([h+Vector2(-9,-10),h,h+Vector2(-9,10)]),tint,4,true)
	_label(109,998,"DODGE",22,WHITE,true)
	_label(226,998,("A" if pad else "SPACE") if ready else "%.1f s" % (cd/60.0),19,tint,true,HORIZONTAL_ALIGNMENT_RIGHT,116)
	draw_rect(Rect2(65,1014,278,5),LINE)
	draw_rect(Rect2(65,1014,278*clampf(1.0-cd/75.0,0,1),5),tint)
	_panel(1575,956,303,83)
	_label(1596,1009,"TIME",17,BLUE,true)
	_label(1661,1012,_time(trial.clock()),36,WHITE,true,HORIZONTAL_ALIGNMENT_RIGHT,191)
	if not trial.complete() and not stopped:
		if trial.clock() < 54:
			_panel(563,961,794,71)
			var msg := "LEFT STICK    Move       A    Dodge       START    Pause" if pad else "WASD    Move        SPACE    Dodge        ESC    Pause        R    Retry"
			_label(563,1006,msg,21,WHITE,true,HORIZONTAL_ALIGNMENT_CENTER,794)
		elif trial.clock()-flash < 76:
			_panel(769,958,382,72)
			_label(769,1004,"BEACON   %02d   /   05     +   LINKED" % trial.reached,20,MINT,true,HORIZONTAL_ALIGNMENT_CENTER,382)
	if silent:
		_label(49,176,"AUDIO OFF",16,WHITE,true)
	if stopped or trial.complete():
		draw_rect(Rect2(0,0,1920,1080),Color("04152187"))
		_panel(566,315,788,450)
		draw_rect(Rect2(566,315,788,5),MINT if trial.complete() else SUN)
		var done := trial.complete()
		_label(620,388,"C I V I C    R E L A Y     /     0 5" if done else "C I V I C    R E L A Y",19,MINT if done else SUN,true)
		_label(620,475,"Route complete" if done else "Run paused",58,WHITE,true)
		_label(620,541,"Five beacons linked   /   "+_time(trial.clock()) if done else "Release movement, then resume.",27,WHITE)
		var help := "Best this session    "+_time(record) if record else "Reach the gold marker in each district."
		_label(620,589,help,24,BLUE)
		draw_line(Vector2(620,638),Vector2(1290,638),LINE,2)
		var actions := ("Y   Retry      BACK   Sound      B   Quit" if done else "START   Resume     Y   Retry     BACK   Sound     B   Quit") if pad else ("R   Retry        M   Sound        Q   Quit" if done else "ESC   Resume       R   Retry       M   Sound       Q   Quit")
		_label(620,705,actions,22,MINT,true)
