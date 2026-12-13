extends RefCounted
## Worker-side only. Return packed transforms and linear colors, never scene objects.
var _cell: Vector2i
var _rows := {}
var _surface: int
var _origin: Vector3
var _along: Vector3
var _out: Vector3

static func bake(token: Dictionary, pads: Array) -> Dictionary:
	var builder = new()
	builder._cell = token.key
	for i in pads.size():
		builder._street(i,pads[i])
	return {"token":token,"rows":builder._rows}

func _street(index: int, pad: Dictionary):
	_surface = index
	_origin = Vector3(pad.x,pad.y,pad.z) / 256.0
	for wall in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
		_out = wall
		_along = _out.cross(Vector3.UP)
		for slot in [-3,-2,-1,1,2,3]:
			var x: float = slot*7.0
			if index == 6 and wall in [Vector3.FORWARD, Vector3.RIGHT]:
				_pier(x,slot)
			elif index == 1:
				_train(x,slot)
			elif index == 3:
				_works(x,slot)
			elif index in [2,5]:
				_hall(x,slot,index == 5)
			else:
				_home(x,slot,index == 4)
			if absi(slot) == 1:
				_pylon(x,Color(ACCENT[index]))

func _block(x: float,y: float,z: float,w: float,h: float,d: float,col: Color,level: int=0):
	var p := _origin + _along*x + _out*z + Vector3.UP*y
	if floori(p.x/128.0) != _cell.x or floori(p.z/128.0) != _cell.y:
		return
	var k := Vector2i(_surface,level)
	if not _rows.has(k):
		_rows[k] = PackedFloat32Array()
	var tint := col.srgb_to_linear()
	var basis := Basis(_along*w, Vector3.UP*h, -_out*d)
	_rows[k].append_array(PackedFloat32Array([
		basis.x.x,0,basis.z.x,p.x, 0,h,0,p.y, basis.x.z,0,basis.z.z,p.z,
		tint.r,tint.g,tint.b,tint.a]))

const ACCENT := ["e5783a","43bcbc","699686","f49031","32faff","ff543e","28cdda"]
const PAINT := ["ca6f51","91ada9","ac5e4a","869ec2","e6bc74","718081","bc7862"]
const IRON := Color("293446")
const GLASS := Color("2e4d62")
const BONE := Color("e8debf")
const SAND := Color("baad91")
const SEA := Color("247e80")
const LAMP := Color("ffd273")
const RED := Color("d54d3b")

func _pylon(x: float,accent: Color):
	var dx := x-signf(x)*4
	_block(dx,2.7,24.29,0.12,5.4,0.15,IRON)
	_block(dx,5.41,24.6,0.55,0.12,0.84,BONE)
	_block(dx,5.25,24.6,0.48,0.18,0.72,LAMP)
	_block(dx,3.55,24.12,1,1.6,0.06,accent,1)
	_block(dx,3.18,24.07,0.70,0.11,0.02,BONE,2)
	_block(dx,3.46,24.07,0.70,0.11,0.02,BONE,2)

func _home(x: float, slot: int, tower: bool):
	var floors: int = (4 if tower else 2) + posmod(slot*7+int(_out.x),3)
	var height := floors*2.8+2.8
	var plaster := Color(PAINT[posmod(slot+int(_out.x)*3,7)])
	var sign_color := Color(ACCENT[_surface])
	if tower:
		plaster = Color("38415a")
		if absi(slot) == 2:
			sign_color = Color("ff487e")
	_block(x,height*0.5,28.26,6.92,height,6.80,plaster)
	_block(x,height+0.12,28.26,6.98,0.25,7.35,IRON)
	_block(x,height+0.29,24.58,6.94,0.25,0.19,BONE if not tower else sign_color)
	_block(x-0.54,height+0.6,28.3,3.4,1.0,2.5,IRON,1)
	_block(x-0.54,height+1.1,28.3,3.2,0.1,2.44,SAND,2)
	_block(x+2.25,height+0.8,27.0,0.79,2.0,0.92,plaster,1)
	_block(x,1.24,24.8,6.2,2.5,0.19,GLASS)
	_block(x,2.49,24.5,6.4,0.47,0.8,sign_color)
	_block(x,0.23,24.62,6.5,0.45,0.46,IRON,1)
	for n in range(-2,3):
		_block(x+n*1.28,1.34,24.62,0.09,2.22,0.18,BONE,1)
		if not tower:
			_block(x+n*1.24,2.49,24.46,0.62,0.48,0.82,BONE,2)
	for n in floors:
		var sill: float = 3.04+2.8*n
		_block(x,sill,24.58,6.96,0.23,0.86,BONE if not tower else IRON,1)
		if tower:
			_block(x,sill+1.27,24.77,6.76,2.05,0.25,GLASS)
			_block(x,sill+0.18,24.15,6.80,0.066,0.06,sign_color,1)
		for bay in [-1,0,1]:
			var pane := LAMP if posmod(n*2+slot+bay,5)==0 else GLASS
			var dx: float = x+bay*2.04
			if not tower or pane == LAMP:
				_block(dx,sill+1.24,24.67,1.54,1.75,0.41,BONE if not tower else IRON,1)
				_block(dx,sill+1.24,24.42,1.27,1.45,0.12,pane,1)
				_block(dx,sill+1.24,24.34,0.062,1.48,0.05,IRON,2)
				_block(dx,sill+1.47,24.34,1.29,0.075,0.05,IRON,2)
			if tower:
				_block(dx+0.89,sill+1.24,24.35,0.13,2.5,0.19,IRON,1)
		if not tower and n%2 == 0:
			_block(x,sill+0.69,24.15,2.05,0.10,0.10,IRON,1)
			for j in range(-4,5):
				_block(x+j*0.235,sill+0.34,24.15,0.043,0.67,0.055,IRON,2)

func _hall(x: float, slot: int, court: bool):
	var tone := Color("66535d") if court else SAND
	var plaque := RED if court else SEA
	var level := 9.8 if court else 6.7
	_block(x,level*0.5,28,6.98,level,6.46,tone)
	_block(x,level*0.5,24.7,6.74,level*0.83,0.24,IRON)
	_block(x,level,28,6.98,0.57,7.4,BONE)
	_block(x,level+0.57,28,6.81,0.69,6.64,tone)
	_block(x,level+1.52,28,6,1.23,5.4,IRON,1)
	_block(x,level*0.5,24.53,2.16,level-2.8,0.2,plaque,1)
	for m in [-1,1]:
		var dx: float = x+m*2.25
		_block(dx,level*0.5,24.43,0.74,level,0.76,BONE)
		for h in [0.5,level-0.72]:
			_block(dx,h,24.46,1.0,0.62,0.9,SAND,1)
		_block(dx,level*0.5,24.04,0.08,level-2.55,0.04,SAND,2)
	for n in range(3):
		_block(x,level*0.52+n*0.33,24.41,1.47-n*0.36,0.12,0.041,BONE,2)
	if absi(slot)==1:
		_block(x,level+3,28,3,4,3,tone)
		_block(x,level+5,28,3.65,0.36,3.65,BONE)

func _works(x: float,slot: int):
	var orange := Color("f18236")
	var h := 4.0+posmod(slot,3)*1.4
	_block(x,h*0.5,28,6.93,h,6.85,Color("345158"))
	_block(x,h+0.2,28,6.94,0.4,7.4,IRON)
	_block(x,1.72,24.53,4.67,3.54,0.21,IRON)
	for j in range(14):
		_block(x,0.22+j*0.234,24.39,4.38,0.187,0.18,Color("6f7981"),1)
	_block(x,3.23,24.20,4.42,0.22,0.12,orange)
	_block(x,3.72,24.27,6.82,0.31,0.34,orange)
	_block(x,3.41,24.2,1.3,0.15,0.19,LAMP,1)
	for dx in [-2.6,2.6]:
		_block(x+dx,1.79,24.26,0.22,3.8,0.34,orange,1)
		_block(x+dx,h+1.28,28,0.4,2.3,0.43,IRON,1)
	for n in range(9):
		_block(x-2.3+n*0.55,3.23,24.12,0.25,0.213,0.04,IRON,2)

func _train(x: float,slot: int):
	_block(x,0.15,27.4,6.99,0.30,6.69,SAND)
	_block(x,1.72,26.04,6.9,2.65,2.9,BONE)
	_block(x,1.90,26.04,6.94,0.98,3.01,SEA)
	_block(x,0.84,26.04,6.94,0.22,3.02,RED)
	_block(x,3.06,26.04,6.96,0.23,3.03,IRON)
	_block(x,3.37,26.04,3.3,0.55,2.2,Color("687980"),1)
	for n in range(-2,3):
		_block(x+n*1.31,1.94,24.53,1.10,0.87,0.12,IRON,1)
		_block(x+n*1.31,1.97,24.44,1,0.71,0.11,LAMP if n==slot else GLASS,2)
	_block(x,1.68,24.42,1.24,2.45,0.21,SEA)
	_block(x,1.82,24.30,0.084,2.16,0.05,IRON,1)
	_block(x,5.6,25.7,6.99,0.12,0.08,IRON)
	_block(x-3.40,3.0,24.22,0.13,6.0,0.22,IRON)

func _pier(x: float,slot: int):
	var beam := Color("a45637")
	var water := preload("res://atmosphere.gd").WATER_LEVEL - _origin.y
	var bottom := water - 0.82
	var tip := 1.63
	_block(x,-0.64,25.33,6.95,1.23,2.44,beam)
	_block(x,0.13,24.34,6.96,0.23,0.54,BONE)
	for dx in [-2,0,2]:
		_block(x+dx,(bottom+tip)*0.5,25.36,0.57,tip-bottom,0.57,beam,1)
		_block(x+dx,1.65,25.36,0.61,0.22,0.61,BONE,1)
	if absi(slot)==2:
		_block(x,water+0.24,29,5.7,1.70,2.47,RED)
		_block(x,water+1.09,29,5.72,0.53,2.53,BONE)
		_block(x-0.8,water+1.80,29,1.8,1.35,1.97,BONE)
		_block(x-0.8,water+1.90,29,1.85,0.50,2,GLASS)
		_block(x-0.8,water+3.55,29,0.14,3.21,0.14,IRON)
