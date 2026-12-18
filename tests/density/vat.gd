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
		# Guard enriched Civic Seam secondary surface detail (vendor goods + awning valance, cloud nozzles, warden viewports).
		if arch == Vat.ARCH_VENDOR:
			check(tri_count >= 450 and tri_count <= 680,
				"victorianVendor includes counter goods, valance, and shutters: tris=" + str(tri_count))
		elif arch == Vat.ARCH_CLOUD:
			check(min_y <= 0.72 and tri_count <= 680,
				"fogAnalyticsCloud includes ventral vapour nozzles below aperture: min_y=" + str(min_y) + " tris=" + str(tri_count))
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

	horde.free()
	if not failed:
		print("PASS density vat digest=", vat_a.vat_digest())
	quit(int(failed))
