extends SceneTree
## DENSITY-5 (#44, A14/A15/A18): Full accessibility & quality preset qualification
## with MultiMesh horde, VAT shader, MultiMesh projectiles, and neon spectacle active.
## Proves zero kernel authority mutation across all visual/accessibility presets.

var failed := false

func check(ok: bool, msg: String):
	if not ok:
		print("FAIL ", msg)
		failed = true

func _initialize():
	call_deferred("_run")

func _run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.density_rules = true
	game.contracts = true
	game.network = true
	game.patrol = true
	check(game.reset(), "reset density contracts encounter")
	check(game.course.state.identity.rulesetVersion == "uss-rules-002", "density_rules activates uss-rules-002")

	# Advance 60 ticks and lock reference kernel digest.
	for t in 60:
		game._advance({"moveX": 127 if t < 30 else 0, "moveZ": -127 if t < 45 else 127,
			"dodge": t == 20, "interact": false, "targetCycle": t == 1, "choiceId": null})
	var ref_digest: String = game.course.kernel.digest()
	var ref_state := var_to_bytes(game.course.state)

	# Exercise full accessibility & visual preset matrix on the exact same frozen tick:
	# 1. High quality default -> neon spectacle active (glints visible), VAT neon_boost > 0
	game.quality = "high"
	game.reduced = false
	game.enlarged = false
	game.info.contrast = false
	game.captions = true
	game._show_state()
	check(game.spectacle.stats().visible > 0, "high quality enables ambient neon glints")
	check(float(game.horde.vat.materials[0].get_shader_parameter("neon_boost")) > 0.0, "high quality enables VAT neon_boost")

	# 2. High contrast -> spectacle suppresses decorative glints so critical cues dominate
	game.info.contrast = true
	game._show_state()
	check(game.spectacle.stats().visible == 0, "high contrast suppresses decorative spectacle")
	check(bool(game.horde.vat.materials[0].get_shader_parameter("high_contrast")) == true, "high contrast propagated to VAT shader")

	# 3. Reduced motion + 200% text -> spectacle suppressed, VAT motion frozen, large HUD active
	game.info.contrast = false
	game.reduced = true
	game.enlarged = true
	game._show_state()
	check(game.spectacle.stats().visible == 0, "reduced motion suppresses decorative spectacle")
	check(bool(game.horde.vat.materials[0].get_shader_parameter("reduced_motion")) == true, "reduced motion freezes VAT animation")
	check(game.large.visible, "200% enlarged HUD remains visible and active")

	# 4. Performance preset -> shadow casting disabled on MultiMesh horde, zero authority mutation
	game.quality = "performance"
	game.reduced = false
	game.enlarged = false
	game._show_state()
	var any_shadow := false
	for n: MultiMeshInstance3D in game.horde.find_children("*", "MultiMeshInstance3D", true, false):
		if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			any_shadow = true
	check(not any_shadow, "performance preset disables MultiMesh shadow casting")

	# 5. Kernel authority state & digest must remain 100% untouched across all visual toggles.
	check(game.course.kernel.digest() == ref_digest and var_to_bytes(game.course.state) == ref_state,
		"zero kernel authority mutation across all visual and accessibility presets")

	await game.silence()
	game.queue_free()
	await process_frame
	if not failed:
		print("PASS density qualification ", ref_digest)
	quit(int(failed))
