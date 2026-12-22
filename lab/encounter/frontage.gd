extends RefCounted
## U-15 A04/A14/A15. Encounter frontage architectural variety and presentation-only verticality.
## Worker-side only: obeys docs/frontage-payload.md v1 (returns packed 16-float rows, never scene
## objects, deterministic, <= 45 m piece-origin radius, upright opaque level-0 occluder masses).
## Frozen lab/districts/frontage.gd stays untouched for CivicRelay parity.
var _cell: Vector2i
var _rows := {}
var _surface: int
var _origin: Vector3
var _along: Vector3
var _out: Vector3

# Civic Seam muted district accents (matches lab/encounter/atmosphere.gd:11; zero cyberpunk neon).
const ACCENT := ["b4674a", "c29a48", "4b857e", "c6764c", "4f9fb2", "b55c58", "6fa39a"]
const RES_PAINT := ["a65e48", "7e8e8b", "8f4f42", "6d7d8f", "b88c56", "5f6b6e", "9e6450"]

const IRON := Color("25303f")
const CHARCOAL := Color("222933")
const SLATE := Color("313c4b")
const CONCRETE := Color("767e85")
const GLASS := Color("274356")
const BONE := Color("d8ceb8")
const SAND := Color("ada084")
const LIMESTONE := Color("bfb59e")
const BRICK := Color("8b4c40")
const CEDAR := Color("79523b")
const PLUM := Color("4e3e49")
const OXBLOOD := Color("7c3638")
const RUST := Color("9e5334")
const TEAL := Color("355259")
const PATINA := Color("4c7a72")
const SEA := Color("266c6f")
const LAMP := Color("ffd273")
const AMBER := Color("f2be5c")
const WARM_RED := Color("a84336")

static func bake(token: Dictionary, pads: Array) -> Dictionary:
	var builder := new()
	builder._cell = token.key
	for i in pads.size():
		builder._street(i, pads[i])
	return {"token": token, "rows": builder._rows}

func _street(index: int, pad: Dictionary):
	_surface = index
	var style := posmod(index, 7)
	_origin = Vector3(pad.x, pad.y, pad.z) / 256.0
	var walls := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	var accent := Color(ACCENT[style])
	for wi in walls.size():
		_out = walls[wi]
		_along = _out.cross(Vector3.UP)
		for slot in [-3, -2, -1, 1, 2, 3]:
			var x: float = slot * 7.0
			match style:
				0:
					_residential(x, slot, wi)
				1:
					_transit(x, slot, wi)
				2:
					_civic(x, slot, wi)
				3:
					_service(x, slot, wi)
				4:
					_grid(x, slot, wi)
				5:
					_court(x, slot, wi)
				6:
					if wi in [0, 1]:
						_harbor_pier(x, slot, wi)
					else:
						_coastal_terrace(x, slot, wi)
			if absi(slot) == 1:
				_pylon(x, accent, style)

func _block(x: float, y: float, z: float, w: float, h: float, d: float, col: Color, level: int = 0):
	var p := _origin + _along * x + _out * z + Vector3.UP * y
	if floori(p.x / 128.0) != _cell.x or floori(p.z / 128.0) != _cell.y:
		return
	var k := Vector2i(_surface, level)
	if not _rows.has(k):
		_rows[k] = PackedFloat32Array()
	var tint := col.srgb_to_linear()
	var basis := Basis(_along * w, Vector3.UP * h, -_out * d)
	_rows[k].append_array(PackedFloat32Array([
		basis.x.x, 0.0, basis.z.x, p.x,
		0.0, h, 0.0, p.y,
		basis.x.z, 0.0, basis.z.z, p.z,
		tint.r, tint.g, tint.b, 1.0,
	]))

func _hash(a: int, b: int, c: int) -> int:
	return posmod(a * 31 + b * 17 + c * 13 + 7, 97)

func _pylon(x: float, accent: Color, style: int):
	var dx := x - signf(x) * 4.0
	var mast_h := 5.9 if style in [4, 5] else 5.4
	_block(dx, mast_h * 0.5, 24.30, 0.14, mast_h, 0.16, IRON)
	_block(dx, mast_h + 0.02, 24.62, 0.54, 0.12, 0.84, BONE if style != 4 else SLATE)
	_block(dx, mast_h - 0.14, 24.62, 0.46, 0.16, 0.70, LAMP)
	_block(dx, 3.55, 24.16, 0.96, 1.55, 0.07, accent, 1)
	_block(dx, 3.20, 24.10, 0.68, 0.10, 0.03, BONE, 2)
	_block(dx, 3.48, 24.10, 0.68, 0.10, 0.03, BONE, 2)

# Decorative roof-edge surveillance housing (distinct from live gameplay cameras).
func _roof_sensor(x: float, y: float, z: float, accent: Color):
	_block(x, y + 0.45, z, 0.12, 0.90, 0.12, IRON, 1)
	_block(x, y + 0.92, z - 0.18, 0.24, 0.20, 0.54, CHARCOAL, 1)
	_block(x, y + 0.92, z - 0.46, 0.16, 0.12, 0.06, accent, 2)

# District 0: Residential Wedge — SF hillside bay-window rowhouses, corner brownstones, water tanks.
func _residential(x: float, slot: int, wi: int):
	var hkey := _hash(0, wi, slot + 4)
	var floors := 2 + posmod(hkey, 4) # 2..5 floors -> 8.4..16.8 m
	var height := floors * 2.8 + 2.8
	var plaster := Color(RES_PAINT[posmod(slot + wi * 3 + 7, RES_PAINT.size())])
	var accent := Color(ACCENT[0])
	var variant := posmod(absi(slot) + wi, 3) # 0: bay-window rowhouse, 1: corner brick walkup, 2: setback penthouse
	var depth := 6.60 if variant != 1 else 6.84
	var z_mid := 28.20
	# Main opaque masonry mass (level 0 -> solid occluder).
	_block(x, height * 0.5, z_mid, 6.88, height, depth, plaster)
	_block(x, height + 0.14, z_mid, 6.94, 0.28, depth + 0.46, IRON)
	_block(x, height + 0.34, 24.62, 6.90, 0.26, 0.24, BONE)
	# Storefront ground tier.
	_block(x, 1.24, 24.84, 6.16, 2.48, 0.20, GLASS)
	_block(x, 2.52, 24.56, 6.44, 0.44, 0.74, accent)
	_block(x, 0.22, 24.66, 6.48, 0.44, 0.42, IRON, 1)
	for n in range(-2, 3):
		_block(x + n * 1.28, 1.34, 24.66, 0.10, 2.22, 0.18, BONE, 1)
		_block(x + n * 1.24, 2.52, 24.50, 0.58, 0.46, 0.78, BONE, 2)
	# Upper floors + bay projections or fire escapes.
	for n in floors:
		var sill := 3.04 + 2.8 * n
		_block(x, sill, 24.62, 6.92, 0.22, 0.80, BONE, 1)
		if variant == 0:
			# Protruding central SF bay window box (front face at z = 24.36 sits cleanly behind bay==0 frame/pane).
			_block(x, sill + 1.26, 24.66, 2.60, 2.24, 0.60, plaster.darkened(0.08), 1)
			_block(x, sill + 2.42, 24.58, 2.74, 0.16, 0.84, BONE, 1)
		for bay: int in [-1, 0, 1]:
			var lit := posmod(n * 3 + slot + bay + wi, 5) == 0
			var pane := LAMP if lit else GLASS
			var dx: float = x + float(bay) * 2.04
			var is_bay := variant == 0 and bay == 0
			var wz := 24.26 if is_bay else 24.48
			_block(dx, sill + 1.24, 24.36 if is_bay else wz + 0.20, 1.50, 1.72, 0.24 if is_bay else 0.36, BONE, 1)
			_block(dx, sill + 1.24, wz, 1.24, 1.42, 0.12, pane, 1)
			_block(dx, sill + 1.24, 24.18 if is_bay else wz - 0.06, 0.06, 1.46, 0.05, IRON, 2)
			_block(dx, sill + 1.46, 24.18 if is_bay else wz - 0.06, 1.26, 0.07, 0.05, IRON, 2)
		if variant == 1 and n % 2 == 0:
			# Fire escape landing + rail bars (level 1/2).
			_block(x, sill + 0.66, 24.22, 2.16, 0.10, 0.24, IRON, 1)
			for j in range(-4, 5):
				_block(x + j * 0.24, sill + 0.34, 24.20, 0.045, 0.66, 0.055, IRON, 2)
	# Varied roofline verticality (keeps centers inside z in (24.05, 31.95) for folded-lot safety).
	if variant == 0:
		# Mansard-style stepped slate roof cap + brick chimney.
		_block(x, height + 0.86, z_mid, 6.20, 1.20, 5.40, SLATE, 1)
		_block(x, height + 1.54, z_mid, 5.60, 0.18, 4.90, IRON, 2)
		_block(x + 2.10, height + 1.40, 27.20, 0.78, 2.40, 0.86, BRICK, 1)
	elif variant == 1:
		# Stepped brick parapet gable + rooftop cedar water tank on iron stilts.
		_block(x, height + 0.62, 24.90, 4.40, 0.90, 0.56, plaster, 1)
		_block(x, height + 1.12, 24.90, 2.60, 0.50, 0.56, BONE, 1)
		for lx in [-0.7, 0.7]:
			for lz in [-0.7, 0.7]:
				_block(x - 1.1 + lx, height + 0.95, 28.6 + lz, 0.16, 1.70, 0.16, IRON, 1)
		_block(x - 1.1, height + 2.55, 28.6, 1.85, 1.75, 1.85, CEDAR, 1)
		_block(x - 1.1, height + 3.55, 28.6, 2.02, 0.24, 2.02, SLATE, 2)
	else:
		# Setback rooftop penthouse with warm clerestory glow.
		_block(x - 0.4, height + 1.25, 28.6, 4.10, 2.20, 3.80, SLATE, 1)
		_block(x - 0.4, height + 2.42, 28.6, 4.30, 0.18, 4.00, IRON, 1)
		_block(x - 0.4, height + 1.55, 26.68, 2.80, 0.64, 0.12, AMBER, 2)
	if absi(slot) == 3 and wi != 0:
		_roof_sensor(x - signf(x) * 2.1, height + 0.28, 25.0, accent)

# District 1: Transit Cut — trackside viaduct arches + signal towers + select trams vs cross-street retaining walls.
func _transit(x: float, slot: int, wi: int):
	var accent := Color(ACCENT[1])
	var trackside := wi in [0, 2]
	if trackside:
		# Heavy viaduct retaining back wall + recessed arches.
		var base_h := 6.8 if absi(slot) == 3 else 5.2
		_block(x, base_h * 0.5, 29.8, 6.94, base_h, 3.60, CONCRETE)
		_block(x, base_h + 0.18, 29.8, 6.98, 0.36, 4.10, IRON)
		# Platform curb.
		_block(x, 0.18, 26.4, 6.98, 0.36, 4.60, SAND)
		# Heavy stone piers flanking each bay.
		for sx in [-3.1, 3.1]:
			_block(x + sx, base_h * 0.5, 27.6, 0.76, base_h, 1.20, LIMESTONE, 1)
		if absi(slot) == 2:
			# Parked Civic Seam tram coach sitting in the bay.
			_block(x, 1.72, 26.0, 6.60, 2.60, 2.80, BONE)
			_block(x, 1.90, 26.0, 6.66, 0.94, 2.90, SEA)
			_block(x, 0.86, 26.0, 6.66, 0.22, 2.92, OXBLOOD)
			_block(x, 3.06, 26.0, 6.68, 0.24, 2.94, IRON)
			_block(x, 3.38, 26.0, 3.20, 0.52, 2.10, SLATE, 1)
			for n in range(-2, 3):
				_block(x + n * 1.26, 1.94, 24.54, 1.04, 0.84, 0.12, IRON, 1)
				_block(x + n * 1.26, 1.96, 24.46, 0.92, 0.68, 0.10, LAMP if n == 0 else GLASS, 2)
		elif absi(slot) == 1:
			# Tall Dispatch Signal Tower (mast top 13.30 m) with overhead catenary gantry.
			_block(x, 4.50, 28.4, 4.60, 9.00, 4.40, SLATE)
			_block(x, 9.80, 28.0, 5.10, 1.80, 4.80, CHARCOAL)
			_block(x, 9.80, 25.56, 4.40, 1.05, 0.14, AMBER, 1)
			_block(x, 10.85, 28.0, 5.40, 0.30, 5.10, IRON, 1)
			_block(x, 12.10, 28.0, 0.26, 2.40, 0.26, IRON, 1)
			_block(x, 12.60, 27.82, 1.80, 0.16, 0.22, accent, 2)
			_roof_sensor(x + signf(x) * 1.8, 10.95, 26.0, accent)
		else:
			# Corner viaduct elevated bridge deck + steel balustrade.
			_block(x, 7.60, 27.6, 6.94, 1.20, 5.40, SLATE)
			_block(x, 8.40, 25.1, 6.94, 0.42, 0.26, IRON, 1)
			_block(x, 8.85, 25.1, 6.94, 0.12, 0.16, accent, 2)
			for p in range(-2, 3):
				_block(x + p * 1.4, 8.55, 25.1, 0.10, 0.70, 0.10, IRON, 2)
		# Overhead catenary wire & support stanchion.
		_block(x, 5.70, 25.6, 6.98, 0.10, 0.08, IRON, 1)
		_block(x - 3.38, 3.00, 24.30, 0.14, 6.00, 0.22, IRON, 1)
	else:
		# Cross-street concrete cut retaining walls with stepped buttresses & vent shafts.
		var wall_h := 7.4 if absi(slot) == 2 else (9.6 if absi(slot) == 3 else 6.2)
		_block(x, wall_h * 0.5, 28.6, 6.94, wall_h, 6.20, CONCRETE)
		_block(x, wall_h + 0.18, 28.6, 6.98, 0.36, 6.60, IRON)
		# Deep vertical retaining buttresses.
		for bx in [-2.8, 0.0, 2.8]:
			_block(x + bx, wall_h * 0.48, 25.3, 0.64, wall_h * 0.96, 0.90, SLATE, 1)
		if absi(slot) == 3:
			# Tall tunnel ventilation shaft rising to 13.53 m.
			_block(x, wall_h + 1.90, 28.8, 3.80, 3.60, 3.80, SLATE)
			_block(x, wall_h + 3.80, 28.8, 4.10, 0.26, 4.10, IRON, 1)
			for lv in range(4):
				_block(x, wall_h + 0.70 + lv * 0.72, 26.86, 2.90, 0.22, 0.16, CHARCOAL, 2)
		elif absi(slot) == 1:
			# Ticket hall kiosk recess + illuminated route board.
			_block(x, 1.80, 25.4, 4.20, 3.20, 0.40, CHARCOAL, 1)
			_block(x, 2.40, 25.16, 2.60, 0.90, 0.10, LAMP, 1)
			_block(x, 3.65, 25.16, 4.40, 0.32, 0.52, accent, 1)
		else:
			# Upper service catwalk + louver vents (skip central post colliding with bx == 0 buttress).
			_block(x, 4.60, 25.15, 6.60, 0.18, 0.60, IRON, 1)
			for j in range(-3, 4):
				if j != 0:
					_block(x + j * 0.95, 5.05, 24.90, 0.08, 0.80, 0.08, IRON, 2)

# District 2: Civic Plaza — Beaux-Arts limestone colonnades, stepped pediments, corner clock-bell rotundas.
func _civic(x: float, slot: int, wi: int):
	var accent := Color(ACCENT[2])
	var level := 8.8 if absi(slot) == 1 else (7.6 if absi(slot) == 2 else 10.2)
	_block(x, level * 0.5, 28.2, 6.96, level, 6.40, LIMESTONE)
	_block(x, level * 0.5, 24.90, 6.60, level * 0.80, 0.26, IRON)
	_block(x, level, 28.2, 6.98, 0.58, 7.20, BONE)
	_block(x, level + 0.58, 28.2, 6.70, 0.68, 6.50, SAND)
	_block(x, level + 1.38, 28.2, 5.80, 0.96, 5.40, IRON, 1)
	# Fluted colonnade pilasters + capitals + plinths.
	for m: int in [-1, 1]:
		var dx: float = x + float(m) * 2.25
		_block(dx, level * 0.5, 24.55, 0.78, level, 0.82, BONE)
		for hy in [0.52, level - 0.68]:
			_block(dx, hy, 24.58, 1.04, 0.62, 0.96, SAND, 1)
		_block(dx, level * 0.5, 24.14, 0.10, level - 2.40, 0.05, SAND, 2)
	# Recessed tall civic arch-rhythm window + bronze plaque.
	_block(x, level * 0.50, 24.66, 2.20, level - 2.60, 0.22, PATINA, 1)
	_block(x, level * 0.62, 24.54, 1.44, 1.90, 0.10, LAMP if posmod(slot + wi, 2) == 0 else GLASS, 1)
	for n in range(3):
		_block(x, level * 0.28 + n * 0.34, 24.52, 1.56 - n * 0.34, 0.12, 0.05, BONE, 2)
	if absi(slot) == 3 and wi in [0, 2]:
		# Corner Civic Rotunda / Clock-Bell Tower (verticality 19.40 m; 6.0 m shaft joins far HLOD).
		_block(x, level + 2.80, 28.2, 4.60, 6.00, 4.60, LIMESTONE)
		_block(x, level + 5.95, 28.2, 4.90, 0.34, 4.90, BONE, 1)
		_block(x, level + 6.95, 28.2, 3.40, 1.70, 3.40, PATINA, 1)
		_block(x, level + 8.05, 28.2, 2.10, 0.60, 2.10, PATINA, 2)
		_block(x, level + 8.60, 28.2, 0.22, 1.20, 0.22, Color("c29a48"), 2)
		# Glowing civic clockface on street-facing drum face.
		_block(x, level + 3.40, 25.86, 1.50, 1.50, 0.12, AMBER, 1)
	elif absi(slot) == 1:
		# Stepped civic pediment & surveillance plinth framing the ramp.
		_block(x, level + 1.65, 25.4, 5.20, 1.10, 1.10, LIMESTONE, 1)
		_block(x, level + 2.40, 25.4, 3.20, 0.70, 1.10, BONE, 1)
		_roof_sensor(x + signf(x) * 2.4, level + 0.90, 25.2, accent)

# District 3: Service Seam — sawtooth machine halls, twin industrial silos, tall brick smokestacks.
func _service(x: float, slot: int, wi: int):
	var accent := Color(ACCENT[3])
	var folded := wi == 0 and absi(slot) == 1
	var h := 4.8 + posmod(absi(slot) + wi, 3) * 1.4 # 4.8..7.6 m
	_block(x, h * 0.5, 28.1, 6.88, h, 6.76, TEAL)
	_block(x, h + 0.20, 28.1, 6.92, 0.40, 7.26, IRON)
	# Roll-up bay shutter & hazard header.
	_block(x, 1.72, 24.62, 4.64, 3.48, 0.22, IRON)
	for j in range(12):
		_block(x, 0.26 + j * 0.27, 24.48, 4.34, 0.20, 0.16, CONCRETE, 1)
	_block(x, 3.24, 24.28, 4.44, 0.22, 0.12, RUST)
	_block(x, 3.74, 24.34, 6.76, 0.30, 0.32, accent)
	_block(x, 3.42, 24.26, 1.32, 0.15, 0.18, LAMP, 1)
	for dx in [-2.6, 2.6]:
		_block(x + dx, 1.82, 24.34, 0.22, 3.74, 0.32, accent, 1)
	for n in range(8):
		_block(x - 2.1 + n * 0.60, 3.24, 24.20, 0.24, 0.20, 0.04, IRON, 2)
	if folded:
		# Keep north folded lots minimal and strictly inside z in (24.05, 31.95).
		_block(x, h + 1.00, 28.1, 4.40, 1.20, 3.20, SLATE, 1)
		return
	if absi(slot) == 3:
		# Twin stepped industrial storage silos + overhead steel pipe bridge (14.2 m; >= 6 m joins far HLOD).
		for sx: float in [-1.55, 1.55]:
			_block(x + sx, h + 3.20, 28.4, 2.50, 6.20, 2.50, SLATE)
			_block(x + sx, h + 6.45, 28.4, 2.74, 0.30, 2.74, RUST, 1)
			_block(x + sx, h + 2.20, 27.10, 2.64, 0.24, 0.18, IRON, 2)
			_block(x + sx, h + 4.20, 27.10, 2.64, 0.24, 0.18, IRON, 2)
		_block(x, h + 5.60, 28.4, 4.40, 0.44, 0.56, IRON, 1)
	elif absi(slot) == 2:
		# Tall brick boiler smokestack (verticality 16.47 m; level-0 slim shaft joins far HLOD, < 2 m -> non-occluding).
		_block(x - 1.4, h + 1.15, 28.4, 3.40, 1.90, 4.60, SLATE, 1)
		_block(x - 1.4, h + 1.40, 26.06, 2.80, 0.62, 0.12, AMBER, 2)
		_block(x + 1.8, h + 4.40, 28.8, 1.56, 8.40, 1.56, BRICK, 0)
		_block(x + 1.8, h + 8.70, 28.8, 1.82, 0.34, 1.82, IRON, 1)
		_block(x + 1.8, h + 6.40, 28.8, 1.70, 0.22, 1.70, RUST, 2)
	else:
		# Sawtooth clerestory roof monitor + pipe gantry.
		_block(x, h + 1.20, 28.2, 6.20, 2.00, 4.20, SLATE, 1)
		_block(x, h + 1.45, 26.06, 5.40, 0.65, 0.12, LAMP if wi % 2 == 0 else GLASS, 2)
		_block(x, h + 2.30, 28.2, 6.40, 0.20, 4.40, IRON, 1)
		_roof_sensor(x - signf(x) * 2.2, h + 0.40, 25.0, accent)

# District 4: Grid Junction — Oppressive dark brutalist server-exchange monoliths & relay bunkers (ZERO neon).
func _grid(x: float, slot: int, wi: int):
	var accent := Color(ACCENT[4])
	var is_bunker := absi(slot) == 2
	if is_bunker:
		# Low armored concrete relay bunker (8.2 m) creating skyline rhythm + thin surveillance mast (14.6 m).
		var bh := 7.6 + float(wi % 2) * 1.0
		_block(x, bh * 0.5, 28.3, 6.88, bh, 6.50, CHARCOAL)
		_block(x, bh + 0.22, 28.3, 6.96, 0.44, 6.90, IRON)
		_block(x, 2.20, 24.95, 5.80, 2.80, 0.30, SLATE, 1)
		for lv in range(5):
			_block(x, 1.15 + lv * 0.52, 24.76, 5.10, 0.16, 0.14, IRON, 2)
		_block(x, bh - 1.20, 24.92, 5.60, 0.34, 0.24, accent, 1)
		# Tall slim microwave relay mast (thin -> non-occluding; dish seated cleanly onto mast front).
		_block(x + 1.4, bh + 3.20, 28.4, 0.28, 6.00, 0.28, IRON, 1)
		_block(x + 1.4, bh + 5.60, 28.18, 1.30, 0.90, 0.26, CONCRETE, 2)
		_block(x - 1.6, bh + 1.10, 28.4, 2.40, 1.80, 2.60, SLATE, 1)
	else:
		# Towering stepped brutalist server-exchange monolith (17.0..22.55 m).
		var podium_h := 10.6
		var upper_h := 6.0 if absi(slot) == 1 else (9.6 if wi in [0, 2] else 7.8)
		var total_h := podium_h + upper_h
		_block(x, podium_h * 0.5, 28.4, 6.92, podium_h, 6.70, SLATE)
		_block(x, podium_h + 0.20, 28.4, 6.98, 0.40, 7.10, IRON)
		# Setback upper exchange tower mass (level 0 -> solid occluder).
		_block(x, podium_h + upper_h * 0.5, 28.9, 5.40, upper_h, 5.30, CHARCOAL)
		_block(x, total_h + 0.22, 28.9, 5.70, 0.44, 5.60, IRON)
		# Deep vertical brutalist concrete blade fins across the facade.
		for fx in [-2.6, -1.3, 0.0, 1.3, 2.6]:
			_block(x + fx, podium_h * 0.52, 24.92, 0.30, podium_h - 0.80, 0.48, CONCRETE, 1)
		for fx in [-2.0, 0.0, 2.0]:
			_block(x + fx, podium_h + upper_h * 0.5, 26.15, 0.28, upper_h - 0.60, 0.40, SLATE, 1)
		# Muted teal architectural band + recessed warm/pale-amber technical slit windows (NO neon).
		_block(x, 2.60, 24.84, 6.50, 0.34, 0.36, accent, 1)
		for row in range(3):
			var sy := 4.4 + row * 2.1
			var lit := posmod(row + slot + wi, 3) == 0
			_block(x, sy, 24.98, 5.60, 0.54, 0.16, AMBER if lit else GLASS, 1)
		for urow in range(2):
			var uy := podium_h + 2.2 + urow * 2.4
			var ulit := posmod(urow + slot + wi, 2) == 0
			_block(x, uy, 26.20, 4.10, 0.46, 0.14, LAMP if ulit else GLASS, 2)
		# Rooftop HVAC cooling stack + telemetry dish mast.
		_block(x - 0.8, total_h + 0.90, 29.0, 2.60, 1.40, 2.40, SLATE, 1)
		_block(x + 1.5, total_h + 1.25, 28.4, 0.18, 2.20, 0.18, IRON, 2)
		_roof_sensor(x - signf(x) * 2.1, podium_h + 0.40, 25.3, accent)

# District 5: Authority Court — Monumental plum-granite judicial monoliths & twin 19 m watch-obelisks.
func _court(x: float, slot: int, wi: int):
	var accent := Color(ACCENT[5])
	var base_h := 11.4 if absi(slot) == 1 else (9.6 if absi(slot) == 2 else 10.8)
	_block(x, base_h * 0.5, 28.2, 6.96, base_h, 6.50, PLUM)
	_block(x, base_h * 0.5, 24.85, 6.56, base_h * 0.84, 0.28, CHARCOAL)
	_block(x, base_h, 28.2, 6.98, 0.64, 7.20, LIMESTONE)
	_block(x, base_h + 0.68, 28.2, 6.60, 0.72, 6.40, PLUM)
	# Towering vertical stone colonnade blades & deep oxblood tribunal banners.
	for m: int in [-1, 1]:
		var dx: float = x + float(m) * 2.30
		_block(dx, base_h * 0.5, 24.48, 0.86, base_h, 0.90, LIMESTONE)
		_block(dx, 0.65, 24.55, 1.12, 1.30, 1.06, CHARCOAL, 1)
		_block(dx, base_h - 0.70, 24.55, 1.12, 0.74, 1.06, SAND, 1)
	_block(x, base_h * 0.54, 24.64, 1.90, base_h - 3.20, 0.22, OXBLOOD, 1)
	_block(x, base_h * 0.72, 24.50, 1.20, 0.55, 0.10, AMBER, 2)
	# Cantilevered judicial balcony at mid-height.
	_block(x, 5.20, 24.42, 3.60, 0.36, 0.76, LIMESTONE, 1)
	_block(x, 5.75, 24.16, 3.60, 0.70, 0.14, IRON, 2)
	if absi(slot) == 1 or (absi(slot) == 3 and wi in [0, 2]):
		# Watch-Obelisk Surveillance Tower (verticality 19.94..21.74 m).
		var tower_h := 6.4 if absi(slot) == 1 else 5.2
		_block(x, base_h + 1.04 + tower_h * 0.5, 28.4, 3.90, tower_h, 3.90, PLUM)
		_block(x, base_h + 1.04 + tower_h + 0.24, 28.4, 4.30, 0.48, 4.30, LIMESTONE, 1)
		# Recessed amber observation gallery slit.
		_block(x, base_h + 1.04 + tower_h - 0.85, 26.40, 2.80, 0.56, 0.14, LAMP, 1)
		_block(x, base_h + 1.04 + tower_h + 1.15, 28.4, 2.20, 1.40, 2.20, CHARCOAL, 1)
		_block(x, base_h + 1.04 + tower_h + 2.30, 28.4, 0.22, 1.20, 0.22, IRON, 2)
		_roof_sensor(x + signf(x) * 1.9, base_h + 1.04, 25.4, accent)
	else:
		# Stepped parapet crown.
		_block(x, base_h + 1.55, 28.2, 5.60, 1.10, 5.10, IRON, 1)

# District 6 (Harbor sides): Phoenix Steps — weathered timber quay, moored ferries, 15 m dockside cargo cranes.
func _harbor_pier(x: float, slot: int, wi: int):
	var accent := Color(ACCENT[6])
	var water := preload("res://atmosphere.gd").WATER_LEVEL - _origin.y
	var bottom := water - 0.82
	var tip := 1.63
	_block(x, -0.64, 25.33, 6.95, 1.23, 2.44, CEDAR)
	_block(x, 0.13, 24.34, 6.96, 0.23, 0.54, BONE)
	if tip > bottom + 0.1:
		for dx in [-2.0, 0.0, 2.0]:
			_block(x + dx, (bottom + tip) * 0.5, 25.36, 0.57, tip - bottom, 0.57, CEDAR, 1)
			_block(x + dx, 1.65, 25.36, 0.61, 0.22, 0.61, BONE, 1)
	if absi(slot) == 3:
		# Extended timber crane apron reaching z = 28.45 with pilings to water bed, seating all 4 legs cleanly.
		_block(x, -0.64, 27.50, 6.20, 1.23, 1.90, CEDAR)
		if -0.02 > bottom + 0.1:
			for px: float in [-2.2, 2.2]:
				_block(x + px, (bottom - 0.02) * 0.5, 28.05, 0.57, -0.02 - bottom, 0.57, CEDAR, 1)
		# 15.04 m Dockside Gantry Cargo Crane (slim level-0 spine >= 6 m anchors jib boom in far HLOD too).
		for lx: float in [-1.8, 1.8]:
			for lz: float in [-1.1, 1.1]:
				_block(x + lx, 4.82, 26.8 + lz, 0.36, 9.74, 0.36, IRON, 0)
		_block(x, 6.20, 26.8, 3.80, 0.32, 2.40, IRON, 1)
		# Slim level-0 central gantry spine (h=13.70 >= FAR, w=0.56 < MASS) connecting deck up into 13.40 m jib boom.
		_block(x, 6.80, 26.8, 0.56, 13.70, 0.56, IRON, 0)
		# Crane operator machinery house & rust counterweight.
		_block(x, 10.60, 26.9, 3.20, 2.10, 2.80, RUST, 1)
		_block(x, 10.60, 25.46, 1.90, 0.86, 0.12, LAMP, 2)
		_block(x, 12.20, 27.2, 2.20, 1.20, 2.20, SLATE, 1)
		# Tall A-frame mast + horizontal cargo jib boom + clear masthead beacon above y = 14.80 m.
		_block(x, 13.60, 26.8, 0.42, 2.40, 0.42, IRON, 1)
		_block(x, 13.40, 28.4, 0.54, 0.62, 6.60, RUST, 0)
		_block(x, 14.92, 26.8, 0.24, 0.24, 0.24, AMBER, 2)
		_block(x - signf(x) * 2.0, 1.90, 24.9, 0.42, 0.54, 0.42, accent, 2)
	elif absi(slot) == 2:
		# Moored harbor patrol/ferry boat sitting on water level.
		var hull := WARM_RED if wi == 0 else SEA
		_block(x, water + 0.26, 29.0, 5.70, 1.72, 2.48, hull)
		_block(x, water + 1.12, 29.0, 5.74, 0.52, 2.54, BONE)
		_block(x - 0.8, water + 1.84, 29.0, 1.86, 1.38, 1.98, BONE)
		_block(x - 0.8, water + 1.94, 29.0, 1.90, 0.48, 2.02, LAMP if slot > 0 else GLASS, 1)
		_block(x - 0.8, water + 3.60, 29.0, 0.14, 3.20, 0.14, IRON, 1)
		_block(x + 1.4, water + 1.75, 29.0, 0.72, 0.86, 1.10, RUST, 2)
	elif absi(slot) == 1:
		# Harbor beacon bollard & life-ring kiosk.
		_block(x, 2.30, 25.4, 0.44, 4.40, 0.44, IRON, 1)
		_block(x, 4.65, 25.4, 0.62, 0.42, 0.62, AMBER, 2)

# District 6 (Landward sides): Phoenix Steps — coastal cedar/slate terraced warehouses & harbor signal tower.
func _coastal_terrace(x: float, slot: int, wi: int):
	var accent := Color(ACCENT[6])
	var tiers := 2 + posmod(absi(slot) + wi, 3) # 2..4 tiers -> 7.4..13.0 m
	var height := tiers * 2.6 + 2.2
	var siding := CEDAR if posmod(slot + wi, 2) == 0 else SLATE
	_block(x, height * 0.5, 28.2, 6.86, height, 6.50, siding)
	_block(x, height + 0.16, 28.2, 6.96, 0.32, 7.10, IRON)
	# Timber dockside eaves & stone seawall base.
	_block(x, 1.10, 24.86, 6.88, 2.20, 0.34, LIMESTONE, 1)
	_block(x, 2.35, 24.56, 6.86, 0.28, 0.82, accent, 1)
	for n in tiers:
		var sy := 2.90 + n * 2.60
		_block(x, sy, 24.66, 6.90, 0.18, 0.64, BONE, 1)
		for bay in [-1, 0, 1]:
			var lit := posmod(n + slot + bay + wi, 4) == 0
			_block(x + bay * 2.0, sy + 1.10, 24.54, 1.24, 1.32, 0.14, LAMP if lit else GLASS, 1)
			_block(x + bay * 2.0, sy + 1.10, 24.46, 0.06, 1.34, 0.05, BONE, 2)
	if absi(slot) == 1:
		# Harbor Master's coastal watch-lantern house (14.6 m).
		_block(x, height + 1.60, 28.0, 3.80, 2.90, 3.80, BONE)
		_block(x, height + 1.85, 26.06, 2.80, 1.05, 0.14, AMBER, 1)
		_block(x, height + 3.20, 28.0, 4.20, 0.32, 4.20, PATINA, 1)
		_block(x, height + 4.30, 28.0, 0.18, 2.00, 0.18, IRON, 2)
	else:
		# Stepped pitched-warehouse gable ridge.
		_block(x, height + 0.72, 28.2, 5.20, 1.10, 5.40, SLATE, 1)
		_block(x, height + 1.40, 28.2, 3.10, 0.60, 5.00, IRON, 2)
