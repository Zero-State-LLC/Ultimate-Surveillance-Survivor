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
var vat: Vat
var _skin := {}
# The title and the last selected kit alternate on retry. Keep at most two
# baked casts per presenter. Materials and time remain private to this instance.
var _stock_cast: Vat
var _selected_cast: Vat
var _selected_skin := {}
const DETAIL_HIGH := 42.0
const DETAIL_PERFORMANCE := 26.0
const FAR_FACTOR := 1.6 # far tier starts at 67 m (high) or 42 m (performance) from the nearest chunk point
const MASS_LOD_ENTER := 400 # visible instances that floor every chunk at the mid tier
const MASS_LOD_EXIT := 320
const CLIP_RECOVER := 10 # ticks from the strike frame back to rest
const CLIP_FADE_FROM := 6.0
const CLIP_FADE_TO := 18.0
const SETTLE_TICKS := 8.0 # an interrupted windup relaxes without striking
const SETTLE_PEAK := 11.0 / 15.0 # an interrupted windup holds at most the frame before the strike frame
const GAIT_FADE := 8.0 # a stopped walker settles into its idle loop
const GAIT_GAP := 60 # ticks between presents after which a walker restarts its gait
const TURN_RATE := 0.3 # radians per tick toward the walking or facing direction
const CODE_TOP := 0.998 # loop and gait phases stay below the shader's 0.999 and 1.999 track thresholds
# Windup progress is a function of the tick alone, so a seeked timeline (Creator Studio) poses the same
# frame whatever it showed before. The windup is the kernel profile for the forecast's kind when the kernel
# is staged (the game), else the span from its kernel warning event (pattern volleys), else CAST_FALLBACK:
# Studio stages no kernel, and its timeline warns 48 ticks ahead like the Vendor, the longest mass windup.
const CAST_FALLBACK := 48
var _windups := {}
var _starts := {} # warning (or pattern volley) id -> tick of the kernel warning event
var _hit_of := {} # forecast id -> hitTick, so a projectile's later resolution keeps its launch as the strike
var _strike := {} # source -> hit tick of the latest confirmed strike (recovery clip)
var _settle := {} # source -> [tick, progress] of the latest kernel interruption
var _motion := {} # id -> PackedFloat64Array [x, z, gait phase, still ticks, heading, tick, settled]
var _no_motion := PackedFloat64Array()
var _mass_lod := false
var _triangles := 0
var _draw_batches := 0
var _tier_counts: Array[int] = [0, 0, 0]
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
var _shadows: Array[MeshInstance3D] = []
var _shadow_count := 0
const MAX_ROTOR_SHADOWS := 12

# Two feathered footprints give the hovering drone a ground reference when
# directional shadows are off. One shared mesh. Never write a stencil or depth.
func _rotor_shadow(at: Vector3, heading: Vector2):
	if _shadow_count == _shadows.size():
		var node := MeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _shadows.is_empty():
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for side: int in [-1,1]:
				var center := Vector3.RIGHT*side*0.477
				for i in 10:
					tool.set_color(Color(0.024,0.031,0.048,0.78))
					tool.add_vertex(center)
					tool.set_color(Color(0.024,0.031,0.048,0.0))
					for k: int in [i,i+1]:
						var angle := TAU*k/10.0
						tool.add_vertex(center+Vector3(cos(angle)*0.55,0,sin(angle)*0.463))
			var tint := StandardMaterial3D.new()
			tint.vertex_color_use_as_albedo = true
			tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			node.mesh = tool.commit()
			node.mesh.surface_set_material(0,tint)
		else:
			node.mesh = _shadows[0].mesh
		_shadows.append(node)
		add_child(node)
	var mark := _shadows[_shadow_count]
	mark.position = at+Vector3.UP*0.033
	mark.rotation.y = atan2(heading.x,heading.y)
	mark.show()
	_shadow_count += 1

func _clear_shadows():
	for i in _shadow_count:
		_shadows[i].hide()
	_shadow_count = 0


func _init(decl: Dictionary = {}):
	_reset_counts()
	bind_skin(decl)
	if ResourceLoader.exists("res://roles.gd"):
		var roles: Script = load("res://roles.gd")
		var profiles: Dictionary = roles.get_script_constant_map().get("PROFILES", {})
		for kind in profiles:
			_windups[kind] = int(profiles[kind].get("windup", 0))

func bind_skin(decl: Dictionary):
	if vat and decl == _skin:
		return
	_skin = decl.duplicate(true)
	if not _skin:
		if not _stock_cast:
			_stock_cast = Vat.new()
		vat = _stock_cast
	else:
		if not _selected_cast or _selected_skin != _skin:
			_selected_skin = _skin
			_selected_cast = Vat.new(_skin)
		vat = _selected_cast

# Kernel events drive every clip that outlives its forecast. A resolution (or a launched projectile still in
# flight) confirms the strike; an interruption relaxes the windup from the pose reached at that tick; a
# warning dates the windup start. A forecast that only disappears poses nothing.
func consume(events: Array):
	for e in events:
		var type: String = e.eventType
		var data: Dictionary = e.get("payload", {})
		if type == "warning" or type == "patternVolley":
			if data.has("hitTick") and data.has("id"):
				_starts[str(data.id)] = int(e.tick)
			continue
		if not MASS_KINDS.has(data.get("kind", "")):
			continue
		var src := str(e.primaryId)
		if type in ["damage", "guarded", "miss", "evaded"]:
			# Damage reports carry the forecast id instead of its hit tick.
			var hit := int(data.get("hitTick", _hit_of.get(data.get("id", ""), e.tick)))
			if hit > int(_strike.get(src, -1)):
				_strike[src] = hit
		elif type == "interrupted":
			var hit := int(data.get("hitTick", e.tick))
			_settle[src] = [int(e.tick), minf(_progress(hit, int(e.tick), _windup(data, hit)), SETTLE_PEAK)]


func _reset_counts():
	_archetype_counts.resize(Vat.ARCH_COUNT)
	_archetype_counts.fill(0)


static func is_mass_kind(kind: String) -> bool:
	return MASS_KINDS.has(kind)


func reset(recipe: Dictionary = {}):
	_clear_shadows()
	for entry in _chunks.values():
		for b in entry.batches:
			if is_instance_valid(b.node):
				b.node.free()
	_chunks.clear()
	_starts.clear()
	_hit_of.clear()
	_strike.clear()
	_settle.clear()
	_motion.clear()
	_mass_lod = false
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
		# Per slot: 1 while the walker written there is settled (idle, turned to its facing).
		var settled := PackedByteArray()
		settled.resize(MAX_PER_CHUNK)
		batches.append({
			"mm": mm,
			"node": node,
			"buf": buf,
			"settled": settled,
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
	var detail := DETAIL_HIGH if use_shadows else DETAIL_PERFORMANCE
	_triangles = 0
	_draw_batches = 0
	_tier_counts = [0, 0, 0]

	for chunk in _chunks.values():
		var batches: Array = chunk.batches
		var chunk_has_any := false
		var dx_sh: float = chunk.cx - sh_x
		var dz_sh: float = chunk.cz - sh_z
		var chunk_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (use_shadows and (dx_sh * dx_sh + dz_sh * dz_sh) <= sh_rad_sq) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var distance_sq := Vector2(maxf(absf(dx_sh) - CHUNK_SIZE/2, 0.0), maxf(absf(dz_sh) - CHUNK_SIZE/2, 0.0)).length_squared()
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
			# Select one level per chunk from its nearest point, so detail is kept if any member could be near.
			# A mass horde floors every chunk at the mid level, which keeps all silhouette masses.
			var tier := 0
			if distance_sq > detail * detail:
				tier = 1 if distance_sq <= detail * detail * FAR_FACTOR * FAR_FACTOR else 2
			if _mass_lod:
				tier = maxi(tier, 1)
			var selected := vat.tier_mesh(arch, tier)
			if batch.mm.mesh != selected:
				batch.mm.mesh = selected
			_triangles += count * vat.tier_triangles(arch, tier)
			_tier_counts[tier] += count
			_draw_batches += 1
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
	_mass_lod = _visible_total > (MASS_LOD_EXIT if _mass_lod else MASS_LOD_ENTER)


func _sync_flags(reduced: bool, high_contrast: bool, neon: float):
	if not _flags_init or reduced != _last_reduced or high_contrast != _last_hc or neon != _last_neon:
		vat.set_flags(reduced, high_contrast, neon)
		_flags_init = true
		_last_reduced = reduced
		_last_hc = high_contrast
		_last_neon = neon


func present(state: Dictionary, hits: Dictionary, reduced: bool, high_contrast: bool,
		quality: String, camera_pos := Vector3.ZERO):
	_clear_shadows()
	var civic: bool = state.get("identity",{}).get("rulesetVersion","")=="uss-rules-003"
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
	_last_focus_x = px
	_last_focus_z = pz
	var tick: int = int(state.get("tick", 0))
	vat.set_time(0.0 if reduced else float(tick) * 0.025)
	var use_shadows: bool = (quality == "high")

	# Index active warning sources (forecasts AND uss-rules-002 pattern volleys) so casters enter track 2.
	# Each windup plays the attack clip so its strike frame lands on the kernel hitTick.
	var winding := {}
	for f in pulse_dict.get("forecasts", []):
		if not f.get("spent", false):
			_cast(f, tick, winding)
	for ps in pulse_dict.get("patternProjectiles", []):
		_cast(ps, tick, winding)
	var poses := _poses(tick, winding)

	var use_cull := camera_pos != Vector3.ZERO
	var cull_sq := CULL_RANGE * CULL_RANGE
	var cam_x := camera_pos.x
	var cam_z := camera_pos.z
	var has_hits := not hits.is_empty()
	var has_clips := not poses.is_empty()
	var kind_map := Vat.KIND_TO_ARCH
	var strides: Array = Vat.GAIT_STRIDE
	var pruning := tick % 60 == 0
	var live := {}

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
		var eid: Variant = enemy.get("id", -1)
		if pruning:
			live[eid if eid is String else str(eid)] = true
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
		if civic and arch==Vat.ARCH_DRONE and _shadow_count<MAX_ROTOR_SHADOWS:
			_rotor_shadow(Vector3(ex,ey,ez),Vector2(px-ex,pz-ez))
		var hit_intensity := 0.0
		if typeof(eid) == TYPE_INT and eid == -1:
			eid = slot
		var id_str := ""
		if has_hits or has_clips:
			id_str = eid if eid is String else str(eid)
		if has_hits and hits.has(id_str):
			var age := tick - int(hits[id_str].tick)
			if age >= 0 and age < 16:
				hit_intensity = 1.0 - float(age) / 16.0
		else:
			var h_raw: float = float(enemy.get("hit", 0.0))
			if h_raw > 0.0:
				hit_intensity = minf(h_raw, 1.0)

		# A slot that already holds this enemy at this spot, seen from an unchanged focus, keeps its facing:
		# skip the facing solve and the walker step unless its gait is still settling.
		var buf: PackedFloat32Array = batch.buf
		var off := slot * STRIDE
		var known: bool = slot < batch.visible and batch.initialized
		var placed: bool = (known and same_focus and absf(buf[off + 3] - ex) <= 1e-5
				and absf(buf[off + 7] - ey) <= 1e-5 and absf(buf[off + 11] - ez) <= 1e-5)
		var turned := not placed
		var yaw := 0.0
		# Facing the player is the default. Walkers face where they step and turn at a bounded rate.
		var stride: float = strides[arch]
		var gait := stride > 0.0
		var stride_phase := 0.0
		var still_ticks := 0.0
		if gait:
			var settled: PackedByteArray = batch.settled
			if placed and settled[slot] == 1:
				# Settled and standing where it stood: the step would change nothing.
				still_ticks = GAIT_FADE
			else:
				if id_str == "":
					id_str = eid if eid is String else str(eid)
				var m := _walk(_motion.get(id_str, _no_motion), id_str, ex, ez, tick, px - ex, pz - ez, stride)
				settled[slot] = 1 if m[6] > 0.0 else 0
				turned = true
				stride_phase = m[2]
				still_ticks = m[3]
				yaw = m[4]

		var track := 0.0
		var blend := 0.0
		var code := -1.0
		var wound := false
		if has_clips:
			var pose: Variant = poses.get(id_str)
			if pose != null:
				track = 2.0
				code = pose.x
				blend = pose.y
				wound = pose.z > 0.5
		if code < 2.0:
			if enemy.get("casting", false):
				track = 2.0
				blend = 1.0
			elif gait and (still_ticks < GAIT_FADE or enemy.get("aware", false)):
				track = 1.0
				if still_ticks < GAIT_FADE:
					blend = 1.0 - smoothstep(0.0, GAIT_FADE, still_ticks)
					code = 1.0 + minf(stride_phase, CODE_TOP)
			elif enemy.get("aware", false):
				track = 1.0
				blend = 1.0

		var phase := 0.0
		if reduced:
			# Reduced motion shows one static anticipation pose while a windup is live, and rest otherwise.
			phase = 2.5 if wound else 0.0
		elif code >= 0.0:
			phase = code
		else:
			var cached: Variant = _phase_cache.get(eid)
			if cached != null:
				phase = cached
			else:
				phase = minf(fposmod(float(int(eid) % 97) * 0.037, 1.0), CODE_TOP)
				if _phase_cache.size() < 4096:
					_phase_cache[eid] = phase

		if not turned:
			# Transform unchanged: only the animation floats can differ.
			if (absf(buf[off + 16] - phase) <= 1e-5 and absf(buf[off + 17] - track) <= 1e-5
					and absf(buf[off + 18] - blend) <= 1e-5 and absf(buf[off + 19] - hit_intensity) <= 1e-5):
				continue
			batch.dirty = true
			buf[off + 16] = phase
			buf[off + 17] = track
			buf[off + 18] = blend
			buf[off + 19] = hit_intensity
			continue
		var c := 1.0
		var s := 0.0
		if gait:
			c = cos(yaw)
			s = sin(yaw)
		else:
			var ddx := px - ex
			var ddz := pz - ez
			var len_sq := ddx * ddx + ddz * ddz
			if len_sq > 1e-8:
				var inv_len := 1.0 / sqrt(len_sq)
				c = ddz * inv_len
				s = ddx * inv_len
		# A batch already marked for upload takes the write without the comparison.
		if (known and not batch.dirty and absf(buf[off + 0] - c) <= 1e-5 and absf(buf[off + 2] - s) <= 1e-5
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

	if pruning:
		_prune(tick, live)
	_commit_pass(use_shadows, cam_x if use_cull else px, cam_z if use_cull else pz)


# The windup a forecast plays: the kernel profile of its kind, else (pattern volleys, or Studio without a
# kernel) the span from its warning event, else CAST_FALLBACK.
func _windup(f: Dictionary, hit: int) -> int:
	if not f.has("pattern"):
		var profile: int = int(_windups.get(f.get("kind", ""), 0))
		if profile > 0:
			return profile
	var start: Variant = _starts.get(str(f.get("volleyId", f.get("id", ""))))
	if start != null and int(start) < hit:
		return hit - int(start)
	return CAST_FALLBACK


# Windup progress at a tick: rest at the windup start, the strike frame on the hit tick.
static func _progress(hit: int, tick: int, windup: int) -> float:
	return Vat.CLIP_HIT_PROGRESS * clampf(1.0 - float(hit - tick) / float(maxi(windup, 1)), 0.0, 1.0)


# A live forecast winds its source up; one still present at its hit tick is a launched projectile in
# flight, which confirms its strike.
func _cast(f: Dictionary, tick: int, winding: Dictionary):
	var src := str(f.get("sourceId", ""))
	var hit := int(f.get("hitTick", 0))
	if tick < hit:
		var reached := _progress(hit, tick, _windup(f, hit))
		if reached > float(winding.get(src, -1.0)):
			winding[src] = reached
		return
	if f.has("id"):
		_hit_of[f.id] = hit
	if hit > int(_strike.get(src, -1)) or int(_strike[src]) > tick:
		_strike[src] = hit


# Each source's clip this tick as (code, blend, winding): a live windup, else the more recent of a confirmed
# strike's recovery and an interruption's relaxation. Clips past their window are dropped, which keeps
# quiet frames on the fast path.
func _poses(tick: int, winding: Dictionary) -> Dictionary:
	var poses := {}
	var relaxing := {}
	if not _settle.is_empty():
		for src in _settle.keys():
			var age: int = tick - int(_settle[src][0])
			if age >= SETTLE_TICKS:
				_settle.erase(src)
			elif age >= 0:
				relaxing[src] = age
				poses[src] = Vector3(2.0 + float(_settle[src][1]), 1.0 - smoothstep(0.0, SETTLE_TICKS, age), 0.0)
	if not _strike.is_empty():
		for src in _strike.keys():
			var age: int = tick - int(_strike[src])
			if age >= CLIP_FADE_TO:
				_strike.erase(src)
			elif age >= 0 and age <= int(relaxing.get(src, age)):
				poses[src] = Vector3(2.0 + lerpf(Vat.CLIP_HIT_PROGRESS, 1.0, minf(float(age) / CLIP_RECOVER, 1.0)),
					1.0 - smoothstep(CLIP_FADE_FROM, CLIP_FADE_TO, age), 0.0)
	for src in winding:
		poses[src] = Vector3(2.0 + float(winding[src]), 1.0, 1.0)
	return poses


# Walker motion from snapshots: the gait phase advances by distance / stride and the heading follows the
# step direction, or turns back to the facing (fdx, fdz) once stopped. Repeating a tick changes nothing.
# Presents may be sparse (fast-forward, scripted captures): a walker restarts only after a gap of GAIT_GAP
# ticks or a step longer than it could walk in the gap.
func _walk(m: PackedFloat64Array, id: String, x: float, z: float, tick: int, fdx: float, fdz: float, stride: float) -> PackedFloat64Array:
	if not m.is_empty():
		var dt: int = tick - int(m[5])
		if dt == 0:
			return m
		# A settled walker is skipped while it stands (its record is not touched): resume it one tick on.
		if m[6] > 0.0 and dt > 0:
			dt = 1
		var dx := x - m[0]
		var dz := z - m[1]
		var d2 := dx * dx + dz * dz
		var reach := 1.0 + 0.08 * dt
		if dt > 0 and dt <= GAIT_GAP and d2 <= reach * reach:
			var moved := d2 > 1e-8
			var target := 0.0
			if moved:
				m[2] = fposmod(m[2] + sqrt(d2) / stride, 1.0)
				m[3] = 0.0
				target = atan2(dx, dz)
			else:
				m[3] = minf(m[3] + dt, 99.0)
				if fdx * fdx + fdz * fdz > 1e-8:
					target = atan2(fdx, fdz)
			var heading := m[4]
			var turn := wrapf(target - heading, -PI, PI)
			var limit := TURN_RATE * dt
			var arrived := absf(turn) <= limit
			m[4] = target if arrived else wrapf(heading + signf(turn) * limit, -PI, PI)
			m[0] = x
			m[1] = z
			m[5] = tick
			# Settled: standing in its idle loop and turned all the way to the facing.
			m[6] = 1.0 if not moved and arrived and m[3] >= GAIT_FADE else 0.0
			return m
	var facing := atan2(fdx, fdz) if fdx * fdx + fdz * fdz > 1e-8 else 0.0
	m = PackedFloat64Array([x, z, fposmod(float(id.hash() % 97) * 0.037, 1.0), GAIT_FADE, facing, tick, 1.0])
	_motion[id] = m
	return m


func _prune(tick: int, live: Dictionary):
	for id in _motion.keys():
		if not live.has(id):
			_motion.erase(id)
	for key in _starts.keys():
		if tick - int(_starts[key]) > 240:
			_starts.erase(key)
	for id in _hit_of.keys():
		if tick - int(_hit_of[id]) > 240:
			_hit_of.erase(id)


## Synthetic projection entry point for DENSITY-1/DENSITY-2/DENSITY-5 1,000+ instance
## hardware benchmarks. Uses the exact same single-pass chunked MultiMesh + VAT pipeline
## without mutating kernel authority.
func present_synthetic(entities: Array, tick: int, reduced: bool, high_contrast: bool,
		quality: String, focus_pos := Vector3.ZERO):
	_clear_shadows()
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
				phase = minf(fposmod(float(int(eid) % 97) * 0.037, 1.0), CODE_TOP)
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
		"triangles": _triangles,
		"draw_batches": _draw_batches,
		"tier_instances": _tier_counts.duplicate(),
		"mass_lod": _mass_lod,
		"setup_verified": _setup_verified,
		"physics_nodes": find_children("*", "CollisionObject3D", true, false).size(),
		"skeleton_nodes": find_children("*", "Skeleton3D", true, false).size(),
		"animation_player_nodes": find_children("*", "AnimationPlayer", true, false).size(),
		"vat": vat.vat_summary(),
	}
