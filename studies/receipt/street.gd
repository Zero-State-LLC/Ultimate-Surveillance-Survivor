extends Control
## Editable receipt printer, projected footprints and one-shot scorecard.
const INK := Color("101b27")
const PAPER := Color("fff1cd")
const BRASS := Color("ffc15a")
const MINT := Color("80f6df")
const RED := Color("ff586b")
const FOG := Color("b1c4cf")
const FACE := Color("101b27ed")
var _s: Dictionary
var _eye: Camera3D
var _waiting: bool
var _paused: bool
var _reduced: bool
var _printer := Node3D.new()
var _strip := Node3D.new()
var _font := ThemeDB.fallback_font

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_printer)
	# Enameled foot, brass wheels, feed roller and accordion-fold paper.
	_part(_printer,Vector3(0,0.09,0),Vector3(0.92,0.18,0.92),INK)
	_part(_printer,Vector3(0,0.22,0),Vector3(0.81,0.19,0.81),Color("ae283d"))
	for sign_x in [-1,1]:
		_part(_printer,Vector3(0.37*sign_x,0.34,0),Vector3(0.105,0.27,0.54),BRASS)
		_part(_printer,Vector3(0.26*sign_x,0.365,-0.15),Vector3(0.08,0.18,0.16),INK)
	_part(_printer,Vector3(0,0.395,-0.15),Vector3(0.57,0.19,0.20),PAPER)
	_printer.add_child(_strip)
	_strip.position = Vector3(0,0.46,-0.12)
	for i in 3:
		var leaf := Node3D.new()
		_strip.add_child(leaf)
		leaf.position = Vector3(0,i*0.15,i*0.23)
		leaf.rotation.x = -0.84 if i != 1 else -0.24
		_part(leaf,Vector3(0,0,0.15),Vector3(0.44,0.025,0.32),PAPER)
		for j in 3:
			_part(leaf,Vector3(0,0.017,0.05+j*0.09),Vector3(0.27-j*0.04,0.014,0.035),INK)

func _part(parent: Node3D, at: Vector3, dims: Vector3, color: Color):
	var model := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	model.mesh = mesh
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.65
	model.material_override = finish
	model.position = at
	parent.add_child(model)

func present(s: Dictionary, camera: Camera3D, waiting: bool, paused: bool, reduced: bool):
	_s = s
	_eye = camera
	_waiting = waiting
	_paused = paused
	_reduced = reduced
	_printer.visible = s.attack == "mine" and not s.hazard.is_empty()
	if _printer.visible:
		_printer.position = _point(s.hazard)
		var opening := 1.0
		if s.phase == "arming" and not reduced:
			opening = clampf(1.0-(s.hazard.armTick-s.tick)/48.0,0.10,1.0)
		_strip.scale = Vector3(1,opening,opening)
	queue_redraw()

func _point(f: Dictionary) -> Vector3:
	return Vector3(f.x,f.y,f.z)/256.0

func _label(x: int, y: int, text: String, height: int, tint := PAPER):
	draw_string(_font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,tint)

func _stamp(at: Vector2, text: String, color: Color):
	var width := _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var pos := Vector2(clampf(at.x,52+width/2,1868-width/2),clampf(at.y,178,914))
	draw_rect(Rect2(pos-Vector2(width/2+12,19),Vector2(width+24,38)),INK)
	_label(roundi(pos.x-width/2),roundi(pos.y)+7,text,21,color)

func _ring(f: Dictionary, color: Color, dashed: bool, fill: bool):
	var center := _point(f)
	if _eye.is_position_behind(center):
		return
	var points := PackedVector2Array()
	for i in 97:
		var a := TAU*i/96
		points.append(_eye.unproject_position(center+Vector3(cos(a),0,sin(a))*f.radius/256.0))
	if fill:
		var disk := points.slice(0,96)
		draw_colored_polygon(disk,Color(color,0.17))
	draw_polyline(points,INK,10.0,true)
	if dashed:
		for i in range(0,96,6):
			draw_polyline(points.slice(i,i+4),color,4.5,true)
	else:
		draw_polyline(points,color,4.5,true)
	for i in range(0,96,24):
		draw_circle(points[i],7.5,INK)
		draw_circle(points[i],4.0,color)

func _seconds(ticks: int) -> String:
	return "%.2f s" % (ticks/60.0)

func _cue() -> Array:
	if _paused:
		return ["Paused","Enter resumes this attempt.",BRASS]
	if _waiting:
		return ["Reach the dashed gate","Enter starts the clock. Hold D to take the direct route.",MINT]
	if _s.terminal == "arrived":
		return ["Gate reached","%d HP left. R retries this route. Tab switches attacks." % _s.pulse.hp,MINT]
	if _s.terminal:
		return ["Drill ended","Stay on Service Seam and reach the gate in 30 seconds. R retries.",BRASS]
	var f: Dictionary = _s.hazard
	match _s.phase:
		"arming":
			return ["Printing   /   "+_seconds(f.armTick-_s.tick),"The broken ring will arm. Leave room for the paper.",BRASS]
		"armed":
			return ["Armed   /   "+_seconds(f.expiresTick-_s.tick),"Touch the rim to start the fuse, or take the south lane.",RED]
		"triggered":
			return ["Impact in   "+_seconds(f.hitTick-_s.tick),"Clear the solid rim or dodge through impact. The edge hits.",RED]
		"spent":
			if _s.outcome == "damage":
				return ["Spent   /   −%d HP" % _s.pulse.lastDamage.amount,"The Vendor hit you inside the ring. Dodge closer to impact.",RED]
			if _s.outcome == "evaded":
				return ["Spent   /   Dodged","Protected at impact. Continue to the dashed gate.",MINT]
			return ["Spent   /   Missed","The ring is clear. Continue to the dashed gate.",MINT]
		"expired":
			return ["Expired","Unused receipt. Cross without spending your dodge.",MINT]
	return ["Go","Reach the dashed gate.",MINT]

func _draw():
	if not _s:
		return
	var cue := _cue()
	var gate := _point(_s.gate)
	_ring(_s.gate,MINT,true,false)
	_stamp(_eye.unproject_position(gate)+Vector2(0,112),"GATE   /   PRACTICE END",MINT)
	if _s.hazard:
		var f: Dictionary = _s.hazard
		var hot: bool = _s.phase == "triggered"
		var warning := BRASS if _s.phase == "arming" else RED
		_ring(f,warning,_s.phase == "arming",hot)
		var caption: String = _s.phase.to_upper()
		if hot:
			caption = "EXIT RING    "+_seconds(f.hitTick-_s.tick)
		_stamp(_eye.unproject_position(_point(f))+Vector2(0,114),caption,warning)
	var vendor: Dictionary = _s.pulse.enemies[0]
	_stamp(_eye.unproject_position(_point(vendor))-Vector2(0,109),"VENDOR",PAPER)
	# A small cross at the actual foot point keeps a boundary graze testable.
	var foot := _eye.unproject_position(_point(_s.player))
	draw_circle(foot,7,INK)
	draw_circle(foot,4,MINT)
	draw_rect(Rect2(34,32,1852,111),FACE)
	draw_rect(Rect2(34,32,8,111),cue[2])
	_label(64,73,"04   /   SERVICE SEAM     •     UNRANKED",22,FOG)
	_label(64,116,"Receipt mine" if _s.attack == "mine" else "Stock disk",35)
	_label(633,79,cue[0],34,cue[2])
	_label(633,116,cue[1],24)
	_label(1650,78,"%d HP" % _s.pulse.hp,35,MINT)
	_label(1650,115,"%.2f s" % ((_s.tick-1705)/60.0),24,FOG)
	var veil := maxi(0,_s.contact.get("ghost",{}).get("concealedUntil",0)-_s.tick)
	var cd: int = _s.player.cooldownTicks
	var clock := _seconds(cd) if cd else "Ready"
	var shield: int = _s.player.invulnerableTicks
	draw_rect(Rect2(34,941,1852,107),FACE)
	_label(64,982,"Ghost Step    "+clock,28,MINT)
	_label(484,982,"Camera concealment    "+_seconds(veil),25,FOG)
	_label(1030,982,"Damage dodge    "+_seconds(shield),25,BRASS if shield else FOG)
	_label(1548,982,"Motion    "+("Reduced" if _reduced else "Full"),24,FOG)
	_label(64,1025,"WASD / Arrows   Move       Space   Dodge       R   Retry       Tab   Switch attack       P   Pause       M   Motion       Esc   Quit",24)
