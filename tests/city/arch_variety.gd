extends SceneTree
## U-15 A04/A14/A15. Encounter frontage architectural variety, verticality and
## docs/frontage-payload.md v1 contract compliance.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const Kit := preload("res://frontage.gd")
const MAX_PIECE_RADIUS := 45.0
const MIN_VERTICALITY_M := 16.0
const PAVEMENT_CLEAR := 23.999
const FAR_MIN := 6.0
const MASS_MIN := 2.0
var failed := false

func _initialize():
	_run.call_deferred()

func check(ok: bool, msg: String):
	if not ok:
		failed = true
		print("FAIL ", msg)

static func _upright(basis: Basis) -> bool:
	for v: Vector3 in [basis.x, basis.y, basis.z]:
		var a := v.abs()
		if a.x + a.y + a.z - maxf(a.x, maxf(a.y, a.z)) > 0.0001 * v.length():
			return false
	return true

static func _is_folded(pad_i: int, local: Vector3) -> bool:
	if local.z >= -24.0 or local.z <= -32.0:
		return false
	if pad_i == 0 and absf(absf(local.x) - 14.0) < 3.5:
		return true
	if pad_i == 3 and absf(absf(local.x) - 7.0) < 3.5:
		return true
	return false

func _run():
	var world := World.compile({"seed":"0","mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,"generatorVersion":Source.TUNING.generatorVersion})
	check(world.ok, "compile standard Civic Seam recipe")
	if failed:
		quit(1)
		return
	var pads: Array = world.recipe.surfaces
	var cells := {}
	for pad in pads:
		var origin := Vector3(pad.x, pad.y, pad.z) / 256.0
		for ox in [-34.0, 0.0, 34.0]:
			for oz in [-34.0, 0.0, 34.0]:
				cells[Vector2i(floori((origin.x + ox) / 128.0), floori((origin.z + oz) / 128.0))] = true

	var stats := []
	for i in pads.size():
		stats.append({
			"rows": [0, 0, 0],
			"far": 0,
			"occluders": 0,
			"min_y": INF,
			"max_y": -INF,
			"lot_tops": {},
			"wall_sigs": {},
			"neon": 0,
			"bad_emit": 0,
			"intrusion": 0,
			"ramp_block": 0,
			"nonfinite": 0,
			"bad_basis": 0,
			"bad_alpha": 0,
			"bad_cell": 0,
			"fold_leak": 0,
			"max_piece_r": 0.0,
		})

	var cell_keys: Array = cells.keys()
	cell_keys.sort()
	for cell in cell_keys:
		var token := {"key": cell, "run": 1, "digest": "arch-variety", "serial": 1}
		var first := Kit.bake(token, pads)
		var again := Kit.bake(token, pads)
		check(first.token == token, "token preserved verbatim for cell %s" % [cell])
		check(first.rows.keys() == again.rows.keys(), "deterministic row keys for cell %s" % [cell])
		var cell_centres := {}
		var cell_corners := {}
		for k in first.rows.keys():
			check(first.rows[k] == again.rows[k], "deterministic packed rows for %s %s" % [cell, k])
			var pad_i: int = k.x
			var lvl: int = k.y
			check(pad_i >= 0 and pad_i < pads.size(), "valid pad index %d" % pad_i)
			check(lvl >= 0 and lvl <= 2, "valid LOD level %d" % lvl)
			var arr: PackedFloat32Array = first.rows[k]
			check(arr.size() % 16 == 0, "16-float stride for %s" % [k])
			var pad: Dictionary = pads[pad_i]
			var origin := Vector3(pad.x, pad.y, pad.z) / 256.0
			var st: Dictionary = stats[pad_i]
			if not cell_centres.has(pad_i):
				cell_centres[pad_i] = []
				cell_corners[pad_i] = []
			var n := arr.size() / 16
			st.rows[lvl] += n
			for r in n:
				var o := r * 16
				var finite := true
				for j in 16:
					if not is_finite(arr[o + j]):
						finite = false
				if not finite:
					st.nonfinite += 1
					continue
				var bx := Vector3(arr[o + 0], arr[o + 4], arr[o + 8])
				var by := Vector3(arr[o + 1], arr[o + 5], arr[o + 9])
				var bz := Vector3(arr[o + 2], arr[o + 6], arr[o + 10])
				var basis := Basis(bx, by, bz)
				var size := basis.get_scale().abs()
				if size.x <= 0.001 or size.y <= 0.001 or size.z <= 0.001 or basis.determinant() <= 0.0 or not _upright(basis):
					st.bad_basis += 1
				var center := Vector3(arr[o + 3], arr[o + 7], arr[o + 11])
				var cr := arr[o + 12]
				var cg := arr[o + 13]
				var cb := arr[o + 14]
				var ca := arr[o + 15]
				if absf(ca - 1.0) > 0.001:
					st.bad_alpha += 1
				if floori(center.x / 128.0) != cell.x or floori(center.z / 128.0) != cell.y:
					st.bad_cell += 1
				# Reject legacy cyberpunk neon colors (#32faff cyan, #28cdda teal-neon, #ff487e magenta s=0.7176, #ff543e red).
				var col := Color(cr, cg, cb, 1.0).linear_to_srgb()
				if col.s > 0.70 and col.v > 0.85 and (col.b > 0.45 or (col.r > 0.9 and col.g < 0.45)):
					st.neon += 1
				# Match lab/encounter/atmosphere.gd FRONTAGE window emission rule: only intentional warm window panes/lamps.
				if cr >= 0.71 and cg >= 0.47 and cb < 0.26:
					var is_lamp := col.is_equal_approx(Color("ffd273")) or col.is_equal_approx(Color("f2be5c"))
					if not is_lamp:
						st.bad_emit += 1
				var local := center - origin
				var half_x := 0.5 * (absf(bx.x) + absf(by.x) + absf(bz.x))
				var half_y := 0.5 * (absf(bx.y) + absf(by.y) + absf(bz.y))
				var half_z := 0.5 * (absf(bx.z) + absf(by.z) + absf(bz.z))
				var top_y := local.y + half_y
				var bot_y := local.y - half_y
				st.min_y = minf(st.min_y, bot_y)
				st.max_y = maxf(st.max_y, top_y)
				cell_centres[pad_i].append(center)
				cell_corners[pad_i].append([center, Vector3(half_x, half_y, half_z)])
				# Far stand-in and solid occluder contract (docs/frontage-payload.md v1).
				if lvl == 0 and maxf(size.x, maxf(size.y, size.z)) >= FAR_MIN:
					st.far += 1
					if minf(size.x, minf(size.y, size.z)) >= MASS_MIN and not _is_folded(pad_i, local):
						st.occluders += 1
				# Navigable 48x48 m pad clear zone above ground: facades must stay outside +/-24.0 m.
				if top_y > 0.05 and (absf(local.x) - half_x) < PAVEMENT_CLEAR and (absf(local.z) - half_z) < PAVEMENT_CLEAR:
					st.intrusion += 1
				# Classify perimeter wall strictly by dominant axis so corner trim never pollutes perpendicular walls.
				var wall_id := ("N" if local.z < 0.0 else "S") if absf(local.z) > absf(local.x) else ("W" if local.x < 0.0 else "E")
				var along_coord := local.x if wall_id in ["N", "S"] else local.z
				var along_half := half_x if wall_id in ["N", "S"] else half_z
				# Central ramp gap (slot 0, |along| < 2.5 m) must remain completely unobstructed.
				if absf(along_coord) - along_half < 2.45:
					st.ramp_block += 1
				# Track true building-lot heights strictly for slots [-3,-2,-1,1,2,3] (excluding street-edge pylons at |along| < 3.5).
				var slot_q := roundi(along_coord / 7.0)
				if absf(along_coord) >= 3.5 and slot_q in [-3, -2, -1, 1, 2, 3]:
					var lot_key := "%s:%d" % [wall_id, slot_q]
					st.lot_tops[lot_key] = maxf(st.lot_tops.get(lot_key, 0.0), top_y)
				if lvl == 0:
					st.wall_sigs[wall_id] = st.wall_sigs.get(wall_id, 0) + 1
				# Folded-lot safety (atmosphere.gd FRONTAGE vertex fold + residency.gd _collapsed):
				# Residential N slots +/-2 (|abs(x)-14| < 3.5) and Service N slots +/-1 (|abs(x)-7| < 3.5)
				# must keep folded boxes inside z in (-32, -24) and prevent non-folded neighbor boxes from overlapping them.
				if pad_i == 0 and wall_id == "N":
					if absf(absf(local.x) - 14.0) < 3.5:
						if local.z <= -32.0 or local.z >= -24.0:
							st.fold_leak += 1
					elif local.z - half_z < -24.0 and local.z + half_z > -32.0:
						if (local.x + half_x > 10.5 and local.x - half_x < 17.5) or (local.x + half_x > -17.5 and local.x - half_x < -10.5):
							st.fold_leak += 1
				if pad_i == 3 and wall_id == "N":
					if absf(absf(local.x) - 7.0) < 3.5:
						if local.z <= -32.0 or local.z >= -24.0:
							st.fold_leak += 1
					elif local.z - half_z < -24.0 and local.z + half_z > -32.0:
						if (local.x + half_x > 3.5 and local.x - half_x < 10.5) or (local.x + half_x > -10.5 and local.x - half_x < -3.5):
							st.fold_leak += 1
		# Per-(cell, pad) 45 m piece-origin contract radius matching residency.gd:97-103.
		for pad_i in cell_centres.keys():
			var lo := Vector3(INF, INF, INF)
			var hi := Vector3(-INF, -INF, -INF)
			for c in cell_centres[pad_i]:
				lo = lo.min(c)
				hi = hi.max(c)
			var piece_origin := (lo + hi) * 0.5
			var piece_r := 0.0
			for pair in cell_corners[pad_i]:
				var d: Vector3 = (pair[0] - piece_origin).abs() + pair[1]
				piece_r = maxf(piece_r, d.length())
			stats[pad_i].max_piece_r = maxf(stats[pad_i].max_piece_r, piece_r)

	var signatures := {}
	var max_city_height := 0.0
	var max_piece_dist := 0.0
	for i in pads.size():
		var st: Dictionary = stats[i]
		check(st.nonfinite == 0, "pad %d has no non-finite floats (%d)" % [i, st.nonfinite])
		check(st.bad_basis == 0, "pad %d has upright positive-scale right-handed bases (%d)" % [i, st.bad_basis])
		check(st.bad_alpha == 0, "pad %d has alpha=1.0 on every box (%d)" % [i, st.bad_alpha])
		check(st.bad_cell == 0, "pad %d respects 128 m cell ownership (%d)" % [i, st.bad_cell])
		check(st.intrusion == 0, "pad %d has zero navigable pavement intrusion past 24.0 m (%d)" % [i, st.intrusion])
		check(st.ramp_block == 0, "pad %d leaves central ramp gap clear (%d)" % [i, st.ramp_block])
		check(st.neon == 0, "pad %d has zero legacy cyberpunk neon colors (%d)" % [i, st.neon])
		check(st.bad_emit == 0, "pad %d emits window shader glow only on LAMP/AMBER (%d)" % [i, st.bad_emit])
		check(st.fold_leak == 0, "pad %d keeps folded lots cleanly bounded with zero neighbor overlap (%d)" % [i, st.fold_leak])
		check(st.rows[0] > 0 and st.rows[1] > 0 and st.rows[2] > 0, "pad %d populates all 3 LOD levels %s" % [i, st.rows])
		check(st.far > 0 and st.occluders > 0, "pad %d emits far stand-ins (%d) and solid occluders (%d)" % [i, st.far, st.occluders])
		max_piece_dist = maxf(max_piece_dist, st.max_piece_r)
		check(st.max_piece_r <= MAX_PIECE_RADIUS, "pad %d per-cell corners stay within %.1f m of piece origin (got %.2f m)" % [i, MAX_PIECE_RADIUS, st.max_piece_r])
		# Check per-district real building-lot height variety (at least 3 distinct quantized heights, >= 3.0 m spread).
		var distinct_h := {}
		var h_min := INF
		var h_max := -INF
		for h in st.lot_tops.values():
			distinct_h[roundi(h)] = true
			h_min = minf(h_min, h)
			h_max = maxf(h_max, h)
		var spread := h_max - h_min
		max_city_height = maxf(max_city_height, st.max_y)
		check(distinct_h.size() >= 3 and spread >= 3.0,
			"pad %d has vertical variety (>=3 heights, >=3m spread; got %d heights, %.2fm spread, max=%.2fm)" % [i, distinct_h.size(), spread, st.max_y])
		# District architectural silhouette signature must be unique across all 7 districts.
		var sig := "%d:%d:%d:%d:%d" % [st.rows[0], st.rows[1], st.rows[2], roundi(st.max_y * 10.0), distinct_h.size()]
		check(not signatures.has(sig), "pad %d architectural signature distinct from %s (%s)" % [i, signatures.get(sig, ""), sig])
		var pad_label: String = str(pads[i].get("name", pads[i].get("id", str(i))))
		signatures[sig] = pad_label
		print("District %d %-18s | rows=%s | far=%d occ=%d | max_h=%.2fm | spread=%.2fm (%d steps) | piece_r=%.2fm" % [
			i, pad_label, st.rows, st.far, st.occluders, st.max_y, spread, distinct_h.size(), st.max_piece_r])

	# Transit Cut (pad 1) must not repeat identical walls on all 4 sides (trackside vs cross-street differentiation).
	var t_walls: Dictionary = stats[1].wall_sigs
	check(t_walls.get("N", 0) != t_walls.get("E", 0),
		"Transit Cut differentiates trackside vs cross-street walls (N=%d E=%d)" % [t_walls.get("N", 0), t_walls.get("E", 0)])
	# Civic Plaza (pad 2) and Authority Court (pad 5) must not share identical row-count structure.
	check(stats[2].rows != stats[5].rows,
		"Civic Plaza and Authority Court have distinct architectural structure (%s vs %s)" % [stats[2].rows, stats[5].rows])
	# District verticality milestones (presentation-only skyline variety).
	check(stats[1].max_y >= 11.0, "Transit Cut signal towers/vents reach >= 11 m (got %.2f m)" % stats[1].max_y)
	check(stats[2].max_y >= 15.0, "Civic Plaza rotunda towers reach >= 15 m (got %.2f m)" % stats[2].max_y)
	check(stats[3].max_y >= 14.0, "Service Seam stacks/silos reach >= 14 m (got %.2f m)" % stats[3].max_y)
	check(stats[5].max_y >= 18.0, "Authority Court watch-obelisks reach >= 18 m (got %.2f m)" % stats[5].max_y)
	check(max_city_height >= MIN_VERTICALITY_M,
		"Presentation verticality reaches >= %.1f m skyline (got %.2f m)" % [MIN_VERTICALITY_M, max_city_height])

	# Creator SDK / custom city safety: 0, 1, 3, and 9-pad cities including deep negative elevations (-8 m)
	# must bake every pad's own cell cleanly with positive-scale upright bases and finite floats.
	for count: int in [0, 1, 3, 9]:
		var custom_pads := []
		for i in count:
			var elev: int = -2048 if i == 6 else (i % 3) * 512
			custom_pads.append({"id": "c%d" % i, "name": "Custom %d" % i, "x": i * 80 * 256, "y": elev, "z": 0})
		if count == 0:
			var tok0 := {"key": Vector2i(0, 0), "run": 1, "digest": "custom-0", "serial": 1}
			var res0 := Kit.bake(tok0, custom_pads)
			check(res0.token == tok0 and res0.rows.is_empty(), "custom 0-pad city returns empty rows cleanly")
			continue
		for i in count:
			var cx := floori(float(i * 80) / 128.0)
			var tok := {"key": Vector2i(cx, 0), "run": 1, "digest": "custom-%d-%d" % [count, i], "serial": 1}
			var res := Kit.bake(tok, custom_pads)
			var k0 := Vector2i(i, 0)
			check(res.token == tok and res.rows.has(k0) and not res.rows[k0].is_empty(),
				"custom %d-pad city pad %d bakes cleanly in cell (%d,0)" % [count, i, cx])
			var bad_custom := 0
			for rk in res.rows.keys():
				var a: PackedFloat32Array = res.rows[rk]
				for r in a.size() / 16:
					var o := r * 16
					var b := Basis(Vector3(a[o], a[o + 4], a[o + 8]), Vector3(a[o + 1], a[o + 5], a[o + 9]), Vector3(a[o + 2], a[o + 6], a[o + 10]))
					var s := b.get_scale().abs()
					if s.x <= 0.001 or s.y <= 0.001 or s.z <= 0.001 or b.determinant() <= 0.0 or not _upright(b):
						bad_custom += 1
			check(bad_custom == 0, "custom %d-pad city pad %d has upright positive bases (%d)" % [count, i, bad_custom])

	print("Arch variety summary | districts=%d | max_h=%.2fm | max_piece_r=%.2fm" % [signatures.size(), max_city_height, max_piece_dist])
	if not failed:
		print("PASS arch variety")
	quit(int(failed))
