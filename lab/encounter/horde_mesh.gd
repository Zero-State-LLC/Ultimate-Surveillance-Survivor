extends Node3D
## DENSITY-1 & DENSITY-2: Spatial-chunked MultiMeshInstance3D + VAT horde presentation.
## Pure read-only projection of kernel snapshots. Zero physics, zero Skeleton3D,
## zero AnimationPlayer, zero kernel mutation.

const Vat := preload("res://vat.gd")

const MAX_PER_CHUNK := 2048
const STRIDE := 20 # 12 transform (row-major 3x4) + 4 color + 4 INSTANCE_CUSTOM
const BUF_FLOATS := MAX_PER_CHUNK * STRIDE # 40,960 floats per allocated batch
const CHUNK_SIZE := 64.0
const CHUNK_SHIFT := 14 # 64 m * 256 Q8 = 16384 = 2^14
const CULL_RANGE := 140.0
const Q := 256.0
const INV_Q := 1.0 / 256.0

# Hybrid rendering split: bosses and heavy close-occluder Cable Car Correlator stay
# individual Node3D actors; mass fodder archetypes render through MultiMesh + VAT.
const MASS_KINDS := {
	"victorianVendor": true,
	"relayWarden": true,
	"interceptorDrone": true,
	"autonomousInformant": true,
	"fogAnalyticsCloud": true,
	"sutroSignalWitch": true,
}

var disabled := false
var vat := Vat.new()
var _chunks := {} # Vector2i -> Dictionary { "aabb": AABB, "batches": Array[Dictionary], "cx": float, "cz": float }
var _dirty_uploads := 0
var _visible_total := 0
var _archetype_counts: Array[int] = []
var _active_chunks := 0
var _setup_verified := true
var _phase_cache := {} # id -> precomputed float phase offset (bounded <= 4096)
var _flags_init := false
var _last_reduced := false
var _last_hc := false
var _last_neon := -1.0
var _last_focus_x := INF
var _last_focus_z := INF


func _init():
	_reset_counts()


func _reset_counts():
	_archetype_counts.resize(Vat.ARCH_COUNT)
	_archetype_counts.fill(0)


static func is_mass_kind(kind: String) -> bool:
	return MASS_KINDS.has(kind)


func reset(recipe: Dictionary = {}):
	for entry in _chunks.values():
		for b in entry.batches:
			if is_instance_valid(b.node):
				b.node.free()
	_chunks.clear()
	_phase_cache.clear()
	_flags_init = false
	_last_focus_x = INF
	_last_focus_z = INF
	_dirty_uploads = 0
	_visible_total = 0
	_reset_counts()
	_active_chunks = 0
	# Pre-provision deterministic chunk grid covering all admitted Civic Seam surfaces.
	# Merge vertical bounds when multi-elevation surfaces share a 64m chunk.
	var seen := {}
	if recipe.has("surfaces"):
		for s in recipe.surfaces:
			var x0 := int(s.x0) >> CHUNK_SHIFT
			var x1 := int(s.x1) >> CHUNK_SHIFT
			var z0 := int(s.z0) >> CHUNK_SHIFT
			var z1 := int(s.z1) >> CHUNK_SHIFT
			var lo := float(s.y) * INV_Q - 2.0
			var hi := float(s.y) * INV_Q + 8.0
			for cx in range(x0, x1 + 1):
				for cz in range(z0, z1 + 1):
					var ck := Vector2i(cx, cz)
					if seen.has(ck):
						seen[ck] = Vector2(minf(seen[ck].x, lo), maxf(seen[ck].y, hi))
					else:
						seen[ck] = Vector2(lo, hi)
	if seen.is_empty():
		seen[Vector2i(0, 0)] = Vector2(-2.0, 8.0)
	for key in seen:
		_ensure_chunk(key, seen[key].x, seen[key].y)


func _ensure_chunk(key: Vector2i, y_min := -4.0, y_max := 16.0) -> Dictionary:
	var existing: Variant = _chunks.get(key)
	if existing != null:
		return existing
	var origin := Vector3(float(key.x) * CHUNK_SIZE, y_min, float(key.y) * CHUNK_SIZE)
	var aabb := AABB(origin, Vector3(CHUNK_SIZE, maxf(12.0, y_max - y_min), CHUNK_SIZE))
	var batches: Array[Dictionary] = []
	for arch in Vat.ARCH_COUNT:
		# Mandatory Godot 4.7.2 setup order: format/flags BEFORE instance_count.
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = vat.meshes[arch]
		mm.instance_count = MAX_PER_CHUNK
		mm.visible_instance_count = 0

		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = vat.materials[arch]
		node.custom_aabb = aabb
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

		# Pre-initialize constant identity/neutral-white slots once so hot loop only writes dynamic fields.
		var buf := PackedFloat32Array()
		buf.resize(BUF_FLOATS)
		for slot in MAX_PER_CHUNK:
			var off := slot * STRIDE
			buf[off + 5] = 1.0
			buf[off + 12] = 1.0
			buf[off + 13] = 1.0
			buf[off + 14] = 1.0
			buf[off + 15] = 1.0
		batches.append({
			"mm": mm,
			"node": node,
			"buf": buf,
			"initialized": false,
			"visible": 0,
			"cursor": 0,
			"dirty": false,
			"shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
	var chunk := {
		"key": key,
		"aabb": aabb,
		"batches": batches,
		"cx": (float(key.x) + 0.5) * CHUNK_SIZE,
		"cz": (float(key.y) + 0.5) * CHUNK_SIZE,
	}
	_chunks[key] = chunk
	return chunk


func _hide_all():
	_visible_total = 0
	_reset_counts()
	_active_chunks = 0
	for chunk in _chunks.values():
		for b in chunk.batches:
			if b.visible != 0:
				b.mm.visible_instance_count = 0
				b.visible = 0
				b.initialized = false


func _begin_pass():
	for chunk in _chunks.values():
		var batches: Array = chunk.batches
		for arch in Vat.ARCH_COUNT:
			var b: Dictionary = batches[arch]
			b.cursor = 0
			b.dirty = false


func _commit_pass(use_shadows: bool, sh_x: float, sh_z: float):
	_visible_total = 0
	_reset_counts()
	_active_chunks = 0
	var uploads_this_tick := 0
	var sh_rad_sq := 58.0 * 58.0

	for chunk in _chunks.values():
		var batches: Array = chunk.batches
		var chunk_has_any := false
		var dx_sh: float = chunk.cx - sh_x
		var dz_sh: float = chunk.cz - sh_z
		var chunk_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (use_shadows and (dx_sh * dx_sh + dz_sh * dz_sh) <= sh_rad_sq) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for arch in Vat.ARCH_COUNT:
			var batch: Dictionary = batches[arch]
			if batch.shadow != chunk_shadow:
				batch.node.cast_shadow = chunk_shadow
				batch.shadow = chunk_shadow
			var count: int = batch.cursor
			if count == 0:
				if batch.visible != 0:
					batch.mm.visible_instance_count = 0
					batch.visible = 0
					batch.initialized = false
				continue
			chunk_has_any = true
			if batch.dirty or not batch.initialized or batch.visible != count:
				batch.mm.buffer = batch.buf
				batch.mm.visible_instance_count = count
				batch.initialized = true
				batch.visible = count
				uploads_this_tick += 1
			_visible_total += count
			_archetype_counts[arch] += count
		if chunk_has_any:
			_active_chunks += 1
	_dirty_uploads = uploads_this_tick


func _sync_flags(reduced: bool, high_contrast: bool, neon: float):
	if not _flags_init or reduced != _last_reduced or high_contrast != _last_hc or neon != _last_neon:
		vat.set_flags(reduced, high_contrast, neon)
		_flags_init = true
		_last_reduced = reduced
		_last_hc = high_contrast
		_last_neon = neon


func present(state: Dictionary, hits: Dictionary, reduced: bool, high_contrast: bool,
		quality: String, camera_pos := Vector3.ZERO):
	_sync_flags(reduced, high_contrast, 0.35 if quality == "high" and not reduced else 0.0)
	if disabled:
		_hide_all()
		return
	var pulse_dict: Dictionary = state.get("pulse", {})
	var enemies: Array = pulse_dict.get("enemies", [])
	var player: Dictionary = state.get("player", {})
	var px: float = float(player.get("x", 0)) * INV_Q
	var pz: float = float(player.get("z", 0)) * INV_Q
	var same_focus: bool = absf(px - _last_focus_x) <= 1e-5 and absf(pz - _last_focus_z) <= 1e-5
	if not same_focus:
		_last_focus_x = px
		_last_focus_z = pz
	var tick: int = int(state.get("tick", 0))
	vat.set_time(0.0 if reduced else float(tick) * 0.025)
	var use_shadows: bool = (quality == "high")

	# Index active warning sources (forecasts AND uss-rules-002 pattern volleys) so casters enter track 2.
	var winding := {}
	for f in pulse_dict.get("forecasts", []):
		if not f.get("spent", false) and tick < int(f.get("hitTick", 0)):
			winding[f.get("sourceId", "")] = true
	for ps in pulse_dict.get("patternProjectiles", []):
		if tick < int(ps.get("hitTick", 0)):
			winding[ps.get("sourceId", "")] = true

	var use_cull := camera_pos != Vector3.ZERO
	var cull_sq := CULL_RANGE * CULL_RANGE
	var cam_x := camera_pos.x
	var cam_z := camera_pos.z
	var has_hits := not hits.is_empty()
	var has_winding := not winding.is_empty()
	var kind_map := Vat.KIND_TO_ARCH

	_begin_pass()
	var last_cx := 2147483647
	var last_cz := 2147483647
	var last_chunk: Dictionary = {}

	for enemy in enemies:
		if int(enemy.get("hp", 0)) <= 0:
			continue
		var arch: int = kind_map.get(enemy.get("kind", ""), -1)
		if arch < 0:
			continue
		var ix: int = enemy.x
		var iz: int = enemy.z
		var ex := float(ix) * INV_Q
		var ez := float(iz) * INV_Q
		if use_cull:
			var cdx := ex - cam_x
			var cdz := ez - cam_z
			if cdx * cdx + cdz * cdz > cull_sq:
				continue
		var cx := ix >> CHUNK_SHIFT
		var cz := iz >> CHUNK_SHIFT
		if cx != last_cx or cz != last_cz:
			last_cx = cx
			last_cz = cz
			var key := Vector2i(cx, cz)
			var found: Variant = _chunks.get(key)
			last_chunk = found if found != null else _ensure_chunk(key)
		var batch: Dictionary = last_chunk.batches[arch]
		var slot: int = batch.cursor
		if slot >= MAX_PER_CHUNK:
			continue
		batch.cursor = slot + 1

		var ey := float(enemy.get("y", 0)) * INV_Q
		var hit_intensity := 0.0
		var id_str := ""
		if has_hits or has_winding:
			id_str = str(enemy.get("id", ""))
		if has_hits and hits.has(id_str):
			var age := tick - int(hits[id_str].tick)
			if age >= 0 and age < 16:
				hit_intensity = 1.0 - float(age) / 16.0
		else:
			var h_raw: float = float(enemy.get("hit", 0.0))
			if h_raw > 0.0:
				hit_intensity = minf(h_raw, 1.0)

		var track := 0.0
		var blend := 0.0
		if (has_winding and winding.has(id_str)) or enemy.get("casting", false):
			track = 2.0
			blend = 1.0
		elif enemy.get("aware", false):
			track = 1.0
			blend = 1.0

		var phase := 0.0
		if not reduced:
			var eid: Variant = enemy.get("id", slot)
			var cached: Variant = _phase_cache.get(eid)
			if cached != null:
				phase = cached
			else:
				phase = fposmod(float(int(eid) % 97) * 0.037, 1.0)
				if _phase_cache.size() < 4096:
					_phase_cache[eid] = phase

		var buf: PackedFloat32Array = batch.buf
		var off := slot * STRIDE
		if slot < batch.visible and batch.initialized and not batch.dirty:
			if (same_focus
					and absf(buf[off + 3] - ex) <= 1e-5 and absf(buf[off + 7] - ey) <= 1e-5 and absf(buf[off + 11] - ez) <= 1e-5
					and absf(buf[off + 16] - phase) <= 1e-5 and absf(buf[off + 17] - track) <= 1e-5
					and absf(buf[off + 18] - blend) <= 1e-5 and absf(buf[off + 19] - hit_intensity) <= 1e-5):
				continue

		var c := 1.0
		var s := 0.0
		var ddx := px - ex
		var ddz := pz - ez
		var len_sq := ddx * ddx + ddz * ddz
		if len_sq > 1e-8:
			var inv_len := 1.0 / sqrt(len_sq)
			c = ddz * inv_len
			s = ddx * inv_len

		if slot < batch.visible and batch.initialized and not batch.dirty:
			if (absf(buf[off + 0] - c) <= 1e-5 and absf(buf[off + 2] - s) <= 1e-5
					and absf(buf[off + 3] - ex) <= 1e-5 and absf(buf[off + 7] - ey) <= 1e-5 and absf(buf[off + 11] - ez) <= 1e-5
					and absf(buf[off + 16] - phase) <= 1e-5 and absf(buf[off + 17] - track) <= 1e-5
					and absf(buf[off + 18] - blend) <= 1e-5 and absf(buf[off + 19] - hit_intensity) <= 1e-5):
				continue
			batch.dirty = true
		buf[off + 0] = c
		buf[off + 2] = s
		buf[off + 3] = ex
		buf[off + 7] = ey
		buf[off + 8] = -s
		buf[off + 10] = c
		buf[off + 11] = ez
		buf[off + 16] = phase
		buf[off + 17] = track
		buf[off + 18] = blend
		buf[off + 19] = hit_intensity

	_commit_pass(use_shadows, cam_x if use_cull else px, cam_z if use_cull else pz)


## Synthetic projection entry point for DENSITY-1/DENSITY-2/DENSITY-5 1,000+ instance
## hardware benchmarks. Uses the exact same single-pass chunked MultiMesh + VAT pipeline
## without mutating kernel authority.
func present_synthetic(entities: Array, tick: int, reduced: bool, high_contrast: bool,
		quality: String, focus_pos := Vector3.ZERO):
	_sync_flags(reduced, high_contrast, 0.35 if quality == "high" and not reduced else 0.0)
	if disabled:
		_hide_all()
		return
	vat.set_time(0.0 if reduced else float(tick) * 0.025)
	var use_shadows: bool = (quality == "high")
	var px := focus_pos.x
	var pz := focus_pos.z
	var same_focus: bool = absf(px - _last_focus_x) <= 1e-5 and absf(pz - _last_focus_z) <= 1e-5
	if not same_focus:
		_last_focus_x = px
		_last_focus_z = pz
	var kind_map := Vat.KIND_TO_ARCH

	_begin_pass()
	var last_cx := 2147483647
	var last_cz := 2147483647
	var last_chunk: Dictionary = {}

	for enemy in entities:
		var arch: int = kind_map.get(enemy.get("kind", "victorianVendor"), 0)
		var ix: int = enemy.x
		var iz: int = enemy.z
		var cx := ix >> CHUNK_SHIFT
		var cz := iz >> CHUNK_SHIFT
		if cx != last_cx or cz != last_cz:
			last_cx = cx
			last_cz = cz
			var key := Vector2i(cx, cz)
			var found: Variant = _chunks.get(key)
			last_chunk = found if found != null else _ensure_chunk(key)
		var batch: Dictionary = last_chunk.batches[arch]
		var slot: int = batch.cursor
		if slot >= MAX_PER_CHUNK:
			continue
		batch.cursor = slot + 1

		var ex := float(ix) * INV_Q
		var ey := float(enemy["y"]) * INV_Q
		var ez := float(iz) * INV_Q

		var hit_intensity: float = enemy.get("hit", 0.0)
		var track := 0.0
		var blend := 0.0
		if enemy.get("casting", false):
			track = 2.0
			blend = 1.0
		elif enemy.get("aware", false):
			track = 1.0
			blend = 1.0

		var phase := 0.0
		if not reduced:
			var eid: Variant = enemy["id"]
			var cached: Variant = _phase_cache.get(eid)
			if cached != null:
				phase = cached
			else:
				phase = fposmod(float(int(eid) % 97) * 0.037, 1.0)
				if _phase_cache.size() < 4096:
					_phase_cache[eid] = phase

		var buf: PackedFloat32Array = batch.buf
		var off := slot * STRIDE
		if slot < batch.visible and batch.initialized and not batch.dirty:
			if (same_focus
					and absf(buf[off + 3] - ex) <= 1e-5 and absf(buf[off + 7] - ey) <= 1e-5 and absf(buf[off + 11] - ez) <= 1e-5
					and absf(buf[off + 16] - phase) <= 1e-5 and absf(buf[off + 17] - track) <= 1e-5
					and absf(buf[off + 18] - blend) <= 1e-5 and absf(buf[off + 19] - hit_intensity) <= 1e-5):
				continue

		var c := 1.0
		var s := 0.0
		var ddx := px - ex
		var ddz := pz - ez
		var len_sq := ddx * ddx + ddz * ddz
		if len_sq > 1e-8:
			var inv_len := 1.0 / sqrt(len_sq)
			c = ddz * inv_len
			s = ddx * inv_len

		if slot < batch.visible and batch.initialized and not batch.dirty:
			if (absf(buf[off + 0] - c) <= 1e-5 and absf(buf[off + 2] - s) <= 1e-5
					and absf(buf[off + 3] - ex) <= 1e-5 and absf(buf[off + 7] - ey) <= 1e-5 and absf(buf[off + 11] - ez) <= 1e-5
					and absf(buf[off + 16] - phase) <= 1e-5 and absf(buf[off + 17] - track) <= 1e-5
					and absf(buf[off + 18] - blend) <= 1e-5 and absf(buf[off + 19] - hit_intensity) <= 1e-5):
				continue
			batch.dirty = true
		buf[off + 0] = c
		buf[off + 2] = s
		buf[off + 3] = ex
		buf[off + 7] = ey
		buf[off + 8] = -s
		buf[off + 10] = c
		buf[off + 11] = ez
		buf[off + 16] = phase
		buf[off + 17] = track
		buf[off + 18] = blend
		buf[off + 19] = hit_intensity

	_commit_pass(use_shadows, px, pz)


func stats() -> Dictionary:
	var total_slots := _chunks.size() * Vat.ARCH_COUNT * MAX_PER_CHUNK
	return {
		"chunks": _chunks.size(),
		"active_chunks": _active_chunks,
		"max_per_chunk": MAX_PER_CHUNK,
		"buffer_floats": BUF_FLOATS,
		"allocated_slots": total_slots,
		"visible_instances": _visible_total,
		"archetype_counts": _archetype_counts.duplicate(),
		"dirty_uploads": _dirty_uploads,
		"setup_verified": _setup_verified,
		"physics_nodes": find_children("*", "CollisionObject3D", true, false).size(),
		"skeleton_nodes": find_children("*", "Skeleton3D", true, false).size(),
		"animation_player_nodes": find_children("*", "AnimationPlayer", true, false).size(),
		"vat": vat.vat_summary(),
	}
