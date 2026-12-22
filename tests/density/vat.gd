extends SceneTree
## DENSITY-2 (#41, A05/A14): Procedural VAT animated hordes, INSTANCE_CUSTOM playback
## and hit feedback, zero Skeleton3D/AnimationPlayer, deterministic VAT textures.

const Vat := preload("res://vat.gd")
const HordeMesh := preload("res://horde_mesh.gd")
var failed := false

func check(ok: bool, msg: String):
	if not ok:
		print("FAIL ", msg)
		failed = true

func _initialize():
	call_deferred("_run")

func _run():
	var vat_a := Vat.new()
	var vat_b := Vat.new()
	check(vat_a.vat_digest().length() == 64, "VAT digest is valid SHA-256")
	check(vat_a.vat_digest() == vat_b.vat_digest(), "procedural VAT baking is byte-for-byte deterministic")
	var sum := vat_a.vat_summary()
	check(sum.archetypes == 6 and sum.frames == 16 and sum.tracks == 3, "6 distinct archetypes x 16 frames x 3 tracks baked")
	for arch in Vat.ARCH_COUNT:
		var pos_img := vat_a.pos_textures[arch].get_image()
		var norm_img := vat_a.norm_textures[arch].get_image()
		check(pos_img.get_width() == sum.vertex_counts[arch] and pos_img.get_height() == 48,
			"VAT pos texture dims match vertex_count x (frames*tracks)")
		check(norm_img.get_width() == sum.vertex_counts[arch] and norm_img.get_height() == 48,
			"VAT norm texture dims match")
		# Verify Godot 4.7.2 CW outward front-face winding on EVERY triangle of all 6 archetypes.
		var surf := vat_a.meshes[arch].surface_get_arrays(0)
		var verts: PackedVector3Array = surf[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = surf[Mesh.ARRAY_NORMAL]
		var inverted_tris := 0
		for ti in range(0, verts.size(), 3):
			var face_n := (verts[ti + 2] - verts[ti]).cross(verts[ti + 1] - verts[ti])
			if face_n.dot(norms[ti]) <= 0.0:
				inverted_tris += 1
		check(inverted_tris == 0, "archetype " + str(arch) + " all triangles CW outward-facing: inverted=" + str(inverted_tris))
		var tri_count := verts.size() / 3
		check(tri_count >= 120 and tri_count <= 700,
			"archetype " + str(arch) + " triangle count within MultiMesh VAT budget: " + str(tri_count))
		# Guard Civic Seam palette discipline (docs/art/ART_DIRECTION.md): no off-palette purple/magenta hulls or emissives.
		var colors: PackedColorArray = surf[Mesh.ARRAY_COLOR]
		var min_y := INF
		var max_y := -INF
		var purple_verts := 0
		for vi in verts.size():
			min_y = minf(min_y, verts[vi].y)
			max_y = maxf(max_y, verts[vi].y)
			var c := colors[vi].linear_to_srgb()
			if c.b > c.g + 0.14 and c.r > c.g + 0.08:
				purple_verts += 1
		check(purple_verts == 0, "archetype " + str(arch) + " stays on Civic Seam palette (no purple/magenta): " + str(purple_verts))
		# Guard enriched Civic Seam secondary surface detail (Vendor press and paper reel, Cloud weight, Warden viewport).
		if arch == Vat.ARCH_VENDOR:
			check(tri_count >= 450 and tri_count <= 680,
				"victorianVendor includes the uniform, reel and ticket press: tris=" + str(tri_count))
		elif arch == Vat.ARCH_CLOUD:
			check(min_y <= 0.72 and tri_count <= 680,
				"fogAnalyticsCloud includes a hanging brass weight: min_y=" + str(min_y) + " tris=" + str(tri_count))
		elif arch == Vat.ARCH_WARDEN:
			check(tri_count >= 350 and tri_count <= 680,
				"relayWarden includes shield viewports and dorsal ribs: tris=" + str(tri_count))
		if arch == Vat.ARCH_WITCH:
			check(max_y >= 2.35 and max_y <= 2.75, "Sutro Signal Witch tallest silhouette (2.35..2.75 m): " + str(max_y))
		elif arch in [Vat.ARCH_VENDOR, Vat.ARCH_WARDEN, Vat.ARCH_INFORMANT]:
			check(min_y >= -0.05 and min_y <= 0.06, "walker archetype " + str(arch) + " stands on ground: min_y=" + str(min_y))
		# Verify track 1 and track 2 produce non-zero animated vertex deltas vs static rest pose.
		var max_delta := 0.0
		for y in range(16, 48):
			for x in mini(pos_img.get_width(), 24):
				var p := pos_img.get_pixel(x, y)
				max_delta = maxf(max_delta, absf(p.r) + absf(p.g) + absf(p.b))
		check(max_delta > 0.02, "archetype " + str(arch) + " has non-trivial VAT animation displacement")

	# Verify HordeMesh INSTANCE_CUSTOM encoding for idle, aware/pursuit, windup, and hit flash.
	var horde := HordeMesh.new()
	root.add_child(horde)
	horde.reset({})
	var state := {
		"tick": 40,
		"player": {"id": "124", "x": 0, "y": 0, "z": 0},
		"pulse": {
			"enemies": [
				{"id": "1", "kind": "victorianVendor", "x": 512, "y": 0, "z": 512, "hp": 40, "aware": false},
				{"id": "2", "kind": "interceptorDrone", "x": 768, "y": 0, "z": 512, "hp": 30, "aware": true},
				{"id": "3", "kind": "sutroSignalWitch", "x": 1024, "y": 0, "z": 512, "hp": 35, "aware": true},
			],
			"forecasts": [
				{"id": "90", "sourceId": "3", "hitTick": 60, "spent": false},
			],
		},
	}
	var hits := {"2": {"tick": 36}}
	horde.present(state, hits, false, false, "high")
	var st := horde.stats()
	check(st.visible_instances == 3, "3 distinct archetype enemies projected")
	check(st.archetype_counts == [1, 1, 0, 0, 0, 1], "3 distinct VAT archetypes populated: " + str(st.archetype_counts))
	check(st.skeleton_nodes == 0 and st.animation_player_nodes == 0, "zero CPU skeleton or AnimationPlayer nodes")

	# Inspect packed INSTANCE_CUSTOM slots directly in chunk(0,0) CPU staging buffers.
	var chunk0: Dictionary = horde._chunks[Vector2i(0, 0)]
	var buf_kiosk: PackedFloat32Array = chunk0.batches[Vat.ARCH_KIOSK].buf
	var buf_drone: PackedFloat32Array = chunk0.batches[Vat.ARCH_DRONE].buf
	var buf_caster: PackedFloat32Array = chunk0.batches[Vat.ARCH_CASTER].buf
	# Kiosk (idle): track=0, blend=0, hit=0
	check(is_equal_approx(buf_kiosk[17], 0.0) and is_equal_approx(buf_kiosk[18], 0.0) and is_equal_approx(buf_kiosk[19], 0.0),
		"idle kiosk encodes track 0 and zero hit")
	# Drone (aware + hit 4 ticks ago): track=1, blend=1, hit=0.75
	check(is_equal_approx(buf_drone[17], 1.0) and is_equal_approx(buf_drone[18], 1.0) and is_equal_approx(buf_drone[19], 0.75),
		"pursuit drone encodes track 1 and hit flash 0.75")
	# Caster (winding up forecast): track=2, blend=1
	check(is_equal_approx(buf_caster[17], 2.0) and is_equal_approx(buf_caster[18], 1.0),
		"casting witch encodes track 2")

	# Reduced motion freezes phase to 0.0 and propagates shader uniform.
	horde.present(state, hits, true, true, "performance")
	check(is_equal_approx(buf_drone[16], 0.0), "reduced motion freezes animation phase")
	check(bool(horde.vat.materials[0].get_shader_parameter("reduced_motion")) == true, "reduced_motion shader uniform set")
	check(bool(horde.vat.materials[0].get_shader_parameter("high_contrast")) == true, "high_contrast shader uniform set")

	# Sustained 1,000 animated VAT instances across 10 ticks.
	var synth := []
	var kinds := ["victorianVendor", "interceptorDrone", "fogAnalyticsCloud", "relayWarden", "autonomousInformant", "sutroSignalWitch"]
	for i in 1000:
		synth.append({
			"id": str(1000 + i),
			"kind": kinds[i % kinds.size()],
			"x": ((i % 32) - 16) * 768,
			"y": 0,
			"z": (int(i / 32) - 16) * 768,
			"hp": 40,
			"aware": (i % 2) == 0,
			"casting": (i % 7) == 0,
			"hit": 0.5 if (i % 11) == 0 else 0.0,
		})
	# Guard against monochrome tint washout and archetype collapse regressions.
	var seen_archs := {}
	for k in ["victorianVendor", "interceptorDrone", "fogAnalyticsCloud", "relayWarden", "autonomousInformant", "sutroSignalWitch"]:
		var a := Vat.archetype_for(k)
		check(a >= 0 and not seen_archs.has(a), "distinct VAT silhouette for " + k)
		seen_archs[a] = true
		check(Vat.tint_for(k) == Color.WHITE, "neutral instance tint preserves baked per-part palette for " + k)

	# Verify GPU vat_time uniform advances smoothly without dirtying stationary MultiMesh buffers.
	var s1000_first: Dictionary
	for t in range(1, 11):
		horde.present_synthetic(synth, t, false, false, "high")
		if t == 1:
			s1000_first = horde.stats()
	var s1000 := horde.stats()
	check(s1000_first.dirty_uploads > 0 and s1000.dirty_uploads == 0,
		"GPU vat_time animates stationary horde with zero per-frame buffer re-uploads: got " + str(s1000.dirty_uploads))
	check(float(horde.vat.materials[0].get_shader_parameter("vat_time")) > 0.2,
		"GPU vat_time shader uniform advances with tick")
	check(s1000.visible_instances == 1000, "1000 animated VAT instances sustained")
	var populated := 0
	for c in s1000.archetype_counts:
		if c > 150:
			populated += 1
	check(populated == 6, "all 6 distinct VAT archetypes populated at 1000 density: " + str(s1000.archetype_counts))

	var mass := horde.stats()
	check(mass.mass_lod and mass.tier_instances[0] == 0 and mass.triangles > 0,
		"a 1000-instance horde floors every chunk at the mid level: " + str(mass.tier_instances))
	var full_tris := 0
	for synth_enemy in synth:
		full_tris += vat_a.tier_triangles(Vat.archetype_for(synth_enemy.kind), 0)
	print("DENSITY LOD | levels ", vat_a.vat_summary().lod_triangles, " | 1000-horde triangles ", mass.triangles,
		" of ", full_tris, " at full detail | draw batches ", mass.draw_batches)
	# Budgets: every level of every role within the 1,800-triangle opponent budget. The 1,000-instance figures
	# are instance counts times per-level triangles; batches are non-empty chunk x role MultiMeshes, not draw calls.
	for arch in Vat.ARCH_COUNT:
		for tier in Vat.LOD_TIERS:
			check(vat_a.tier_triangles(arch, tier) > 0 and vat_a.tier_triangles(arch, tier) <= 1800,
				"level %d of role %d within 1,800 triangles: %d" % [tier, arch, vat_a.tier_triangles(arch, tier)])
	check(mass.triangles <= 366156 and full_tris <= 424780, "R3 keeps the prior R2 mass and full-detail workload ceiling")
	check(mass.triangles == 359750 and full_tris == 423754, "R3 1,000-horde level triangles are 359,750 of 423,754: " + str([mass.triangles, full_tris]))
	check(mass.draw_batches == 24, "1,000-horde fills 24 chunk x role batches: " + str(mass.draw_batches))
	horde.free()
	_check_clips(vat_a)
	_check_gait(vat_a)
	_check_levels(vat_a)
	_check_timing()
	if not failed:
		print("PASS density vat digest=", vat_a.vat_digest())
	quit(int(failed))


func _row_delta(img: Image, vid: int, row: int) -> Vector3:
	var c := img.get_pixel(vid, row)
	return Vector3(c.r, c.g, c.b)


# Track 2 is a one-shot clip: it starts and ends at rest, and its strike frame is a distinct contact pose.
func _check_clips(vat: Vat):
	for arch in Vat.ARCH_COUNT:
		var img := vat.pos_textures[arch].get_image()
		var rest := 0.0
		var strike := 0.0
		var snap := 0.0
		for vid in img.get_width():
			rest = maxf(rest, maxf(_row_delta(img, vid, 32).length(), _row_delta(img, vid, 47).length()))
			strike = maxf(strike, _row_delta(img, vid, 32 + Vat.CLIP_HIT_FRAME).length())
			snap = maxf(snap, (_row_delta(img, vid, 32 + Vat.CLIP_HIT_FRAME) - _row_delta(img, vid, 31 + Vat.CLIP_HIT_FRAME)).length())
		check(rest < 1e-4, "archetype %d attack clip starts and ends at rest: %f" % [arch, rest])
		check(strike > 0.12 and snap > 0.08, "archetype %d strike frame is a distinct contact pose: %f %f" % [arch, strike, snap])


# Walkers advance their gait phase by distance / stride. Planted soles must hold still in the world.
func _check_gait(vat: Vat):
	for arch in Vat.GAIT_ARCHES:
		var stride: float = Vat.GAIT_STRIDE[arch]
		var img := vat.pos_textures[arch].get_image()
		var verts: PackedVector3Array = vat.meshes[arch].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var worst := 0.0
		var lifted := 0.0
		for vid in verts.size():
			if verts[vid].y > 0.072:
				continue
			var frames := range(0, 9) if verts[vid].x < 0.0 else range(8, 17)
			var lo := INF
			var hi := -INF
			for f in frames:
				var d := _row_delta(img, vid, 16 + f % 16)
				var world := verts[vid].z + d.z + float(f) / 16.0 * stride
				lo = minf(lo, world)
				hi = maxf(hi, world)
				check(absf(d.y) < 0.005, "archetype %d planted sole stays on the ground" % arch)
			worst = maxf(worst, hi - lo)
			for f in 16:
				lifted = maxf(lifted, _row_delta(img, vid, 16 + f).y)
		check(worst <= 0.02, "archetype %d planted foot slip %f m within 2 cm" % [arch, worst])
		check(lifted > 0.05, "archetype %d swing foot clears the ground: %f" % [arch, lifted])


# Levels are prefixes of the baked mesh, share its VAT indices and keep the silhouette extents.
func _check_levels(vat: Vat):
	for arch in Vat.ARCH_COUNT:
		var full := vat.meshes[arch].surface_get_arrays(0)
		var aabb := vat.meshes[arch].get_aabb()
		var last: int = full[Mesh.ARRAY_VERTEX].size()
		for level: ArrayMesh in [vat.lod_mid[arch], vat.lod_far[arch]]:
			var arrays := level.surface_get_arrays(0)
			var n: int = arrays[Mesh.ARRAY_VERTEX].size()
			check(n < last and n >= 300 and n % 3 == 0, "archetype %d level is a smaller whole-triangle prefix: %d" % [arch, n])
			check(arrays[Mesh.ARRAY_VERTEX] == full[Mesh.ARRAY_VERTEX].slice(0, n)
				and arrays[Mesh.ARRAY_TEX_UV2] == full[Mesh.ARRAY_TEX_UV2].slice(0, n), "archetype %d level shares VAT indices" % arch)
			var box := level.get_aabb()
			check((box.size - aabb.size).length() < 0.12,
				"archetype %d level keeps the silhouette extents: %s vs %s" % [arch, box.size, aabb.size])
			last = n


func _custom(horde: HordeMesh, arch: int) -> Array:
	var buf: PackedFloat32Array = horde._chunks[Vector2i(0, 0)].batches[arch].buf
	return [buf[16], buf[17], buf[18], buf[0], buf[2]]


# The clip reaches its strike frame on the kernel hitTick, even when first seen mid-windup, and only a
# confirmed resolution strikes. Walkers step by distance and face where they walk.
func _check_timing():
	var horde := HordeMesh.new()
	root.add_child(horde)
	horde.reset({})
	var warden := {"id": "7", "kind": "relayWarden", "x": 1024, "y": 0, "z": 1024, "hp": 70, "aware": true}
	var state := {"tick": 124, "player": {"x": 1024, "y": 0, "z": 2048},
		"pulse": {"enemies": [warden], "forecasts": [{"id": "f1", "sourceId": "7", "kind": "relayWarden", "hitTick": 148}]}}
	var before := var_to_bytes(state)
	horde.present(state, {}, false, false, "high")
	var c := _custom(horde, Vat.ARCH_WARDEN)
	check(var_to_bytes(state) == before, "clip timing is read-only")
	check(c[1] == 2.0 and absf(c[0] - (2.0 + Vat.CLIP_HIT_PROGRESS * 0.5)) < 1e-4,
		"a windup first seen halfway is halfway to the strike frame: " + str(c))
	state.tick = 147
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_WARDEN)
	check(c[0] < 2.0 + Vat.CLIP_HIT_PROGRESS and c[0] > 2.0 + Vat.CLIP_HIT_PROGRESS * 0.97, "the last windup tick precedes the strike: " + str(c))
	state.tick = 148
	state.pulse.forecasts.clear()
	horde.consume([{"tick": 148, "eventType": "damage", "primaryId": "7", "payload": {"kind": "relayWarden"}}])
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_WARDEN)
	check(c[1] == 2.0 and absf(c[0] - (2.0 + Vat.CLIP_HIT_PROGRESS)) < 1e-4 and c[2] > 0.99, "a confirmed hit lands on the strike frame: " + str(c))
	state.tick = 158
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_WARDEN)
	check(absf(c[0] - 3.0) < 1e-4 and c[2] > 0.0 and c[2] < 1.0, "the strike recovers to rest and blends out: " + str(c))
	# A kernel interruption relaxes the windup from the pose it had reached at that tick and never strikes.
	state.tick = 200
	var f2 := {"id": "f2", "sourceId": "7", "kind": "relayWarden", "hitTick": 230}
	state.pulse.forecasts = [f2]
	horde.present(state, {}, false, false, "high")
	state.tick = 210
	state.pulse.forecasts.clear()
	horde.consume([{"tick": 210, "eventType": "interrupted", "primaryId": "7", "payload": f2}])
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_WARDEN)
	var reached: float = c[0]
	check(c[1] == 2.0 and c[2] > 0.99 and absf(reached - (2.0 + Vat.CLIP_HIT_PROGRESS * 28.0 / 48.0)) < 1e-4,
		"an interrupted windup holds the pose reached at the interruption: " + str(c))
	state.tick = 214
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_WARDEN)
	check(c[1] == 2.0 and absf(c[0] - reached) < 1e-4 and c[2] > 0.0 and c[2] < 1.0, "an interrupted windup relaxes without a strike: " + str(c))
	state.tick = 230
	horde.present(state, {}, false, false, "high")
	check(_custom(horde, Vat.ARCH_WARDEN)[1] != 2.0, "no strike pose after an interruption")
	# A forecast that disappears with no kernel event poses nothing: only confirmed outcomes animate.
	state.tick = 300
	state.pulse.forecasts = [{"id": "f3", "sourceId": "7", "kind": "relayWarden", "hitTick": 330}]
	horde.present(state, {}, false, false, "high")
	state.tick = 310
	state.pulse.forecasts.clear()
	horde.present(state, {}, false, false, "high")
	check(_custom(horde, Vat.ARCH_WARDEN)[1] != 2.0, "an unconfirmed vanished windup neither relaxes nor strikes: " + str(_custom(horde, Vat.ARCH_WARDEN)))
	# Interrupted on its hit tick (roles.gd checks the interruption before the hit): no strike frame.
	var f4 := {"id": "f4", "sourceId": "7", "kind": "relayWarden", "hitTick": 430}
	state.tick = 429
	state.pulse.forecasts = [f4]
	horde.present(state, {}, false, false, "high")
	state.tick = 430
	state.pulse.forecasts.clear()
	horde.consume([{"tick": 430, "eventType": "interrupted", "primaryId": "7", "payload": f4}])
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_WARDEN)
	check(c[1] == 2.0 and c[0] <= 2.0 + 11.0 / 15.0 + 1e-4, "an interruption on the hit tick holds the anticipation peak, not the strike: " + str(c))
	state.tick = 436
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_WARDEN)
	check(c[0] <= 2.0 + 11.0 / 15.0 + 1e-4 and c[2] < 1.0, "and relaxes without striking: " + str(c))
	# A drone's line projectile strikes at its hit tick while in flight; its later resolution does not restart it.
	var drone := {"id": "9", "kind": "interceptorDrone", "x": 1536, "y": 0, "z": 1024, "hp": 34, "aware": true}
	var shot := {"id": "f5", "sourceId": "9", "kind": "interceptorDrone", "hitTick": 520, "endTick": 560, "projectile": true, "shape": "line"}
	state.pulse.enemies = [warden, drone]
	state.pulse.forecasts = [shot]
	state.tick = 505
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_DRONE)
	check(c[1] == 2.0 and absf(c[0] - (2.0 + Vat.CLIP_HIT_PROGRESS * 15.0 / 30.0)) < 1e-4, "a drone winds up over its 30-tick windup: " + str(c))
	state.tick = 520
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_DRONE)
	check(c[1] == 2.0 and absf(c[0] - (2.0 + Vat.CLIP_HIT_PROGRESS)) < 1e-4 and c[2] > 0.99, "a launched projectile strikes on its hit tick: " + str(c))
	state.tick = 530
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_DRONE)
	check(absf(c[0] - 3.0) < 1e-4, "the shot recovers while the projectile flies: " + str(c))
	state.tick = 545
	state.pulse.forecasts.clear()
	horde.consume([{"tick": 545, "eventType": "miss", "primaryId": "9", "payload": shot}])
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_DRONE)
	check(c[1] != 2.0 or c[2] == 0.0, "a projectile's late resolution does not replay the strike: " + str(c))
	# Idle loops keep a looping phase for every id: none may encode as a walk cycle (code >= 0.999).
	var still := {"id": "27", "kind": "interceptorDrone", "x": 1536, "y": 0, "z": 1024, "hp": 34, "aware": false}
	state.pulse.enemies = [still]
	state.tick = 600
	horde.present(state, {}, false, false, "high")
	c = _custom(horde, Vat.ARCH_DRONE)
	check(c[0] >= 0.0 and c[0] < 0.999, "id 27 keeps a looping idle phase: " + str(c))
	# Identical frames on the game path upload nothing.
	horde.present(state, {}, false, false, "high")
	check(horde.stats().dirty_uploads == 0, "an identical present() frame uploads nothing: " + str(horde.stats().dirty_uploads))
	# Walkers advance their gait by distance and face their steps, not the player beside them.
	var vendor := {"id": "50", "kind": "victorianVendor", "x": 2048, "y": 0, "z": 1024, "hp": 46, "aware": false}
	state.pulse.enemies = [vendor]
	state.player = {"x": 6000, "y": 0, "z": 1024}
	var codes := []
	for step in 24:
		state.tick = 300 + step
		vendor.z = 1024 + step * 8
		horde.present(state, {}, false, false, "high")
		codes.append(_custom(horde, Vat.ARCH_VENDOR))
	var last: Array = codes[-1]
	var advance := fposmod(float(last[0]) - float(codes[-2][0]), 1.0)
	check(last[1] == 1.0 and last[2] == 1.0 and last[0] >= 1.0 and last[0] < 2.0, "a walking vendor plays its gait: " + str(last))
	check(absf(advance - 8.0 / 256.0 / Vat.GAIT_STRIDE[Vat.ARCH_VENDOR]) < 1e-4, "gait phase advances by distance over stride: " + str(advance))
	check(last[3] > 0.99 and absf(last[4]) < 0.05, "a walker faces where it walks: " + str(last))
	for step in 12:
		state.tick = 324 + step
		horde.present(state, {}, false, false, "high")
	last = _custom(horde, Vat.ARCH_VENDOR)
	check(last[1] == 0.0 and last[2] == 0.0 and last[0] < 1.0, "a stopped unaware walker settles into its idle loop: " + str(last))
	# Sparse presentation (fast-forward, scripted captures) keeps the gait: phase still follows distance.
	var sparse := HordeMesh.new()
	root.add_child(sparse)
	sparse.reset({})
	var prev := -1.0
	for step in range(0, 60, 6):
		state.tick = 400 + step
		vendor.z = 1024 + step * 8
		sparse.present(state, {}, false, false, "high")
		last = _custom(sparse, Vat.ARCH_VENDOR)
		if step > 0:
			check(last[1] == 1.0 and last[2] == 1.0 and last[0] >= 1.0 and last[0] < 2.0, "a walker presented every 6 ticks keeps its gait: " + str(last))
		if step > 6:
			check(absf(fposmod(float(last[0]) - prev, 1.0) - 48.0 / 256.0 / Vat.GAIT_STRIDE[Vat.ARCH_VENDOR]) < 1e-4, "its phase advances by the distance covered")
		prev = float(last[0])
	sparse.free()
	horde.free()
