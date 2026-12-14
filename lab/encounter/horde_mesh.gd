extends Node3D
## DENSITY-1 & DENSITY-2: Spatial-chunked MultiMeshInstance3D + VAT horde presentation.
## Pure read-only projection of kernel snapshots. Zero physics, zero Skeleton3D,
## zero AnimationPlayer, zero kernel mutation.

const Vat := preload("res://vat.gd")

const MAX_PER_CHUNK := 2048
const STRIDE := 20 # 12 transform (row-major 3x4) + 4 color + 4 INSTANCE_CUSTOM
const BUF_FLOATS := MAX_PER_CHUNK * STRIDE # 40,960 floats per allocated batch
const CHUNK_SIZE := 64.0
const CULL_RANGE := 140.0
const Q := 256.0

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
var _chunks := {} # Vector2i -> Dictionary { "aabb": AABB, "batches": Array[Dictionary] }
var _dirty_uploads := 0
var _visible_total := 0
var _archetype_counts := [0, 0, 0]
var _active_chunks := 0
var _setup_verified := true


static func is_mass_kind(kind: String) -> bool:
	return MASS_KINDS.has(kind)


func reset(recipe: Dictionary = {}):
	for entry in _chunks.values():
		for b in entry.batches:
			if is_instance_valid(b.node):
				b.node.free()
	_chunks.clear()
	_dirty_uploads = 0
	_visible_total = 0
	_archetype_counts = [0, 0, 0]
	_active_chunks = 0
	# Pre-provision deterministic chunk grid covering all admitted Civic Seam surfaces.
	# Merge vertical bounds when multi-elevation surfaces share a 64m chunk.
	var seen := {}
	if recipe.has("surfaces"):
		for s in recipe.surfaces:
			var x0 := int(floor(float(s.x0) / Q / CHUNK_SIZE))
			var x1 := int(floor(float(s.x1) / Q / CHUNK_SIZE))
			var z0 := int(floor(float(s.z0) / Q / CHUNK_SIZE))
			var z1 := int(floor(float(s.z1) / Q / CHUNK_SIZE))
			var lo := float(s.y) / Q - 2.0
			var hi := float(s.y) / Q + 8.0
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
	if _chunks.has(key):
		return _chunks[key]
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

		var buf := PackedFloat32Array()
		buf.resize(BUF_FLOATS)
		batches.append({
			"mm": mm,
			"node": node,
			"buf": buf,
			"initialized": false,
			"visible": 0,
		})
	var chunk := {"key": key, "aabb": aabb, "batches": batches}
	_chunks[key] = chunk
	return chunk


func _chunk_key(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x / CHUNK_SIZE)), int(floor(pos.z / CHUNK_SIZE)))


func _hide_all():
	_visible_total = 0
	_archetype_counts = [0, 0, 0]
	_active_chunks = 0
	for chunk in _chunks.values():
		for b in chunk.batches:
			if b.visible != 0:
				b.mm.visible_instance_count = 0
				b.visible = 0
				b.initialized = false


func present(state: Dictionary, hits: Dictionary, reduced: bool, high_contrast: bool,
		quality: String, camera_pos := Vector3.ZERO):
	vat.set_flags(reduced, high_contrast, 0.35 if quality == "high" and not reduced else 0.0)
	if disabled:
		_hide_all()
		return
	var enemies: Array = state.get("pulse", {}).get("enemies", [])
	var player: Dictionary = state.get("player", {})
	var px: float = float(player.get("x", 0)) / Q
	var pz: float = float(player.get("z", 0)) / Q
	var tick: int = int(state.get("tick", 0))
	var cast_shadows: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality == "high" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Index active warning sources (forecasts AND uss-rules-002 pattern volleys) so casters enter track 2.
	var winding := {}
	for f in state.get("pulse", {}).get("forecasts", []):
		if not f.get("spent", false) and tick < int(f.get("hitTick", 0)):
			winding[f.get("sourceId", "")] = true
	for ps in state.get("pulse", {}).get("patternProjectiles", []):
		if tick < int(ps.get("hitTick", 0)):
			winding[ps.get("sourceId", "")] = true

	var buckets := {} # Vector2i -> Array[Array] (per archetype)
	var use_cull := camera_pos != Vector3.ZERO
	var cull_sq := CULL_RANGE * CULL_RANGE

	for enemy in enemies:
		if int(enemy.get("hp", 0)) <= 0:
			continue
		var kind: String = enemy.get("kind", "")
		if not MASS_KINDS.has(kind):
			continue
		var arch := Vat.archetype_for(kind)
		if arch < 0:
			continue
		var pos := Vector3(float(enemy.x), float(enemy.get("y", 0)), float(enemy.z)) / Q
		if use_cull:
			var dx := pos.x - camera_pos.x
			var dz := pos.z - camera_pos.z
			if dx * dx + dz * dz > cull_sq:
				continue
		var key := _chunk_key(pos)
		if not buckets.has(key):
			buckets[key] = [[], [], []]
		buckets[key][arch].append(enemy)

	_project_buckets(buckets, px, pz, tick, hits, winding, reduced, cast_shadows)


## Synthetic projection entry point for DENSITY-1/DENSITY-2/DENSITY-5 1,000+ instance
## hardware benchmarks. Uses the exact same chunked MultiMesh + VAT pipeline without
## mutating kernel authority.
func present_synthetic(entities: Array, tick: int, reduced: bool, high_contrast: bool,
		quality: String, focus_pos := Vector3.ZERO):
	vat.set_flags(reduced, high_contrast, 0.35 if quality == "high" and not reduced else 0.0)
	if disabled:
		_hide_all()
		return
	var cast_shadows: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality == "high" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var buckets := {}
	for enemy in entities:
		var arch := Vat.archetype_for(enemy.get("kind", "victorianVendor"))
		if arch < 0:
			arch = 0
		var pos := Vector3(float(enemy.x), float(enemy.get("y", 0)), float(enemy.z)) / Q
		var key := _chunk_key(pos)
		if not buckets.has(key):
			buckets[key] = [[], [], []]
		buckets[key][arch].append(enemy)
	_project_buckets(buckets, focus_pos.x, focus_pos.z, tick, {}, {}, reduced, cast_shadows)


func _project_buckets(buckets: Dictionary, px: float, pz: float, tick: int,
		hits: Dictionary, winding: Dictionary, reduced: bool, cast_shadows: int):
	_visible_total = 0
	_archetype_counts = [0, 0, 0]
	_active_chunks = 0
	var uploads_this_tick := 0

	# Ensure every bucket has a pre-allocated chunk.
	for key in buckets:
		if not _chunks.has(key):
			_ensure_chunk(key)

	for key in _chunks:
		var chunk: Dictionary = _chunks[key]
		var lists: Array = buckets.get(key, [[], [], []])
		var chunk_has_any := false
		for arch in Vat.ARCH_COUNT:
			var batch: Dictionary = chunk.batches[arch]
			batch.node.cast_shadow = cast_shadows
			var items: Array = lists[arch]
			var count := mini(items.size(), MAX_PER_CHUNK)
			if count == 0:
				if batch.visible != 0:
					batch.mm.visible_instance_count = 0
					batch.visible = 0
					batch.initialized = false
				continue
			chunk_has_any = true
			var buf: PackedFloat32Array = batch.buf
			var dirty: bool = (not batch.initialized) or (batch.visible != count)
			for i in count:
				var enemy: Dictionary = items[i]
				var ex := float(enemy.x) / Q
				var ey := float(enemy.get("y", 0)) / Q
				var ez := float(enemy.z) / Q
				var kind: String = enemy.get("kind", "victorianVendor")
				var id_int := int(enemy.get("id", i))
				var yaw := 0.0
				if kind == "victorianVendor":
					yaw = 0.0 if reduced else float(tick) * 0.012
				else:
					yaw = atan2(px - ex, pz - ez)
				var c := cos(yaw)
				var s := sin(yaw)

				var base_tint := Vat.tint_for(kind).srgb_to_linear()
				var hit_intensity := 0.0
				var id_str := str(enemy.get("id", ""))
				if hits.has(id_str):
					var age := tick - int(hits[id_str].tick)
					if age >= 0 and age < 16:
						hit_intensity = 1.0 - float(age) / 16.0
				elif enemy.has("hit"):
					hit_intensity = clampf(float(enemy.hit), 0.0, 1.0)

				var track := 0.0
				var blend := 0.0
				if winding.has(id_str) or enemy.get("casting", false):
					track = 2.0
					blend = 1.0
				elif enemy.get("aware", false):
					track = 1.0
					blend = 1.0
				var phase := 0.0 if reduced else fposmod(float(tick) * 0.025 + float(id_int % 97) * 0.037, 1.0)

				var off := i * STRIDE
				# Zero-allocation exact dirty detection across all written transform/color/custom floats
				# (epsilon handles float64 -> PackedFloat32Array float32 rounding cleanly).
				if not dirty:
					if (absf(buf[off + 0] - c) > 1e-5 or absf(buf[off + 2] - s) > 1e-5
							or absf(buf[off + 3] - ex) > 1e-5 or absf(buf[off + 7] - ey) > 1e-5 or absf(buf[off + 11] - ez) > 1e-5
							or absf(buf[off + 12] - base_tint.r) > 1e-5 or absf(buf[off + 13] - base_tint.g) > 1e-5 or absf(buf[off + 14] - base_tint.b) > 1e-5
							or absf(buf[off + 16] - phase) > 1e-5 or absf(buf[off + 17] - track) > 1e-5
							or absf(buf[off + 18] - blend) > 1e-5 or absf(buf[off + 19] - hit_intensity) > 1e-5):
						dirty = true
				# Row-major 3x4 transform (Y rotation + translation)
				buf[off + 0] = c
				buf[off + 1] = 0.0
				buf[off + 2] = s
				buf[off + 3] = ex
				buf[off + 4] = 0.0
				buf[off + 5] = 1.0
				buf[off + 6] = 0.0
				buf[off + 7] = ey
				buf[off + 8] = -s
				buf[off + 9] = 0.0
				buf[off + 10] = c
				buf[off + 11] = ez
				# Linear RGBA color
				buf[off + 12] = base_tint.r
				buf[off + 13] = base_tint.g
				buf[off + 14] = base_tint.b
				buf[off + 15] = 1.0
				# INSTANCE_CUSTOM: (phase, track, blend, hit_intensity)
				buf[off + 16] = phase
				buf[off + 17] = track
				buf[off + 18] = blend
				buf[off + 19] = hit_intensity

			if dirty:
				# Upload full allocated buffer (MAX_PER_CHUNK * 20), draw count via visible_instance_count.
				batch.mm.buffer = buf
				batch.mm.visible_instance_count = count
				batch.initialized = true
				batch.visible = count
				uploads_this_tick += 1
			_visible_total += count
			_archetype_counts[arch] += count
		if chunk_has_any:
			_active_chunks += 1
	_dirty_uploads = uploads_this_tick


func stats() -> Dictionary:
	var skeletons := find_children("*", "Skeleton3D", true, false).size()
	var anim_players := find_children("*", "AnimationPlayer", true, false).size()
	var physics := find_children("*", "CollisionObject3D", true, false).size()
	var total_slots := _chunks.size() * Vat.ARCH_COUNT * MAX_PER_CHUNK
	return {
		"chunks": _chunks.size(),
		"active_chunks": _active_chunks,
		"max_per_chunk": MAX_PER_CHUNK,
		"buffer_floats": BUF_FLOATS,
		"allocated_slots": total_slots,
		"visible_instances": _visible_total,
		"dirty_uploads": _dirty_uploads,
		"archetype_counts": _archetype_counts.duplicate(),
		"skeleton_nodes": skeletons,
		"animation_player_nodes": anim_players,
		"physics_nodes": physics,
		"vat": vat.vat_summary(),
	}
