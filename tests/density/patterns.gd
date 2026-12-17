extends SceneTree
## DENSITY-3 (#42, A05/A08): MultiMesh projectiles, Exposure-scaled patterns
## (ring, spiral, wall), authority-matched telegraphs (zero silent damage),
## Director density scaling, quiet-path preservation, and 3x replay parity.

const Density := preload("res://density.gd")
const Director := preload("res://director.gd")
const Route := preload("res://route.gd")
const ProjectileMesh := preload("res://projectile_mesh.gd")
const Spatial := preload("res://spatial.gd")
const Large := preload("res://large.gd")
var failed := false

func check(ok: bool, msg: String):
	if not ok:
		print("FAIL ", msg)
		failed = true

func _initialize():
	call_deferred("_run")

func _run():
	# 1. Director cap and income scaling preserve quiet path (hidden == 160 / 100%) and scale up under pressure.
	check(Density.enemy_cap("hidden") == 160 and Density.income_multiplier("hidden") == 100
		and Director.DENSITY_CAPS.hidden == 160 and Director.DENSITY_INCOME_MULT.hidden == 100,
		"hidden keeps quiet baseline cap/income via single Director rule table")
	check(Density.enemy_cap("tracked") == 260 and Density.enemy_cap("hunted") == 360 and Density.enemy_cap("lockdown") == 480,
		"density enemy caps ramp with Detection State")
	check(Density.income_multiplier("hunted") == 200 and Density.income_multiplier("lockdown") == 250,
		"density income ramps with Detection State")
	check(Director.DENSITY_PACK_SIZE.hidden == 1 and Director.DENSITY_PACK_SIZE.tracked == 4 and Director.DENSITY_PACK_SIZE.lockdown == 8,
		"density pack size stays quiet at hidden and ramps to 4..8 squads under tracked/lockdown")

	# Verify lockdown spiral (10 shots) distributes directions across all 4 quadrants (no integer-div bunching).
	var sp_live := {
		"hp": 100, "nextId": 250, "lastDamage": {}, "forecasts": [], "patternProjectiles": [],
		"nextPatternTick": 1,
		"enemies": [{"id": "11", "kind": "sutroSignalWitch", "x": 1024, "y": 0, "z": 0, "surface": "s0", "hp": 40, "aware": true, "disruptedUntil": 0}],
	}
	var sp_evs := []
	Density.step_patterns(10, {"id": "124", "x": 0, "y": 0, "z": 0, "surface": "s0", "invulnerableTicks": 0},
		{"exposure": 950, "detection": "lockdown"}, sp_live, [], 100, sp_evs)
	var quads := [false, false, false, false]
	for ps in sp_live.patternProjectiles:
		if ps.vx > 0 and ps.vz >= 0: quads[0] = true
		if ps.vx <= 0 and ps.vz > 0: quads[1] = true
		if ps.vx < 0 and ps.vz <= 0: quads[2] = true
		if ps.vx >= 0 and ps.vz < 0: quads[3] = true
	check(sp_live.patternProjectiles.size() == 10 and quads == [true, true, true, true],
		"lockdown 10-shot spiral spans all 4 quadrants: " + str(quads))

	# Verify spatial.gd captions and large.gd 200% HUD surface pattern volley warnings cleanly.
	var cues := Spatial.new()
	root.add_child(cues)
	cues.muted = true
	var pstate := {
		"tick": 10,
		"identity": {"loadout": "civicPulse"},
		"player": {"id": "124", "x": 0, "y": 0, "z": 0, "cooldownTicks": 0},
		"contact": {"detection": "lockdown", "exposure": 950, "cameras": [{"id": "c1", "contact": false, "confidence": 0}]},
		"pulse": {"hp": 100, "focus": 0, "sync": false, "targetId": "", "enemies": sp_live.enemies, "forecasts": [], "patternProjectiles": sp_live.patternProjectiles},
		"traceTicks": 0, "terminal": "",
	}
	cues.present(pstate, pstate, sp_evs)
	check("SPIRAL" in cues.caption(), "spatial captions announce pattern volley: got '" + cues.caption() + "'")
	cues.shutdown()
	cues.free()

	var lhud := Large.new()
	root.add_child(lhud)
	lhud.present(pstate, false, false, {}, 0, "", {"target": "Test"}, true)
	var ltxt := ""
	for lbl in lhud.find_children("*", "Label", true, false):
		if lbl.visible:
			ltxt += lbl.text + "\n"
	check("SPIRAL" in ltxt, "200% enlarged HUD displays pattern volley warning")
	lhud.free()

	# 2. Quiet path (exposure < 400): ZERO pattern volleys emitted.
	var player := {"id": "124", "x": 0, "y": 0, "z": 0, "surface": "s0", "invulnerableTicks": 0}
	var live_quiet := {
		"hp": 100, "nextId": 200, "lastDamage": {}, "forecasts": [], "patternProjectiles": [],
		"nextPatternTick": 1,
		"enemies": [{"id": "10", "kind": "fogAnalyticsCloud", "x": 1024, "y": 0, "z": 0, "surface": "s0", "hp": 48, "aware": true, "disruptedUntil": 0}],
	}
	var quiet_events := []
	Density.step_patterns(10, player, {"exposure": 350, "detection": "observed"}, live_quiet, [], 100, quiet_events)
	check(live_quiet.patternProjectiles.is_empty() and quiet_events.is_empty(),
		"zero bullet-hell volleys below exposure 400 (quiet path preserved)")

	# 3. Verify all 3 patterns (ring, spiral, wall) emit authority-matched telegraphs BEFORE hitTick,
	#    zero silent damage, dodge evasion, and disruption interruption.
	for cfg in [
		{"kind": "fogAnalyticsCloud", "det": "tracked", "exp": 500, "expected": "ring", "min_shots": 6},
		{"kind": "sutroSignalWitch", "det": "hunted", "exp": 750, "expected": "spiral", "min_shots": 8},
		{"kind": "cableCarCorrelator", "det": "lockdown", "exp": 920, "expected": "wall", "min_shots": 7},
	]:
		var live := {
			"hp": 100, "nextId": 300, "lastDamage": {}, "forecasts": [], "patternProjectiles": [],
			"nextPatternTick": 1,
			"enemies": [{"id": "20", "kind": cfg.kind, "x": 1024, "y": 0, "z": 0, "surface": "s0", "hp": 60, "aware": true, "disruptedUntil": 0}],
		}
		var evs := []
		Density.step_patterns(10, player, {"exposure": cfg.exp, "detection": cfg.det}, live, [], 100, evs)
		var warned := evs.any(func(e): return e.eventType == "warning" and e.payload.pattern == cfg.expected and e.payload.hitTick > 10)
		var volley := evs.any(func(e): return e.eventType == "patternVolley" and e.payload.pattern == cfg.expected)
		check(warned and volley, cfg.expected + " emits explicit warning + patternVolley before hitTick")
		check(live.patternProjectiles.size() >= cfg.min_shots, cfg.expected + " spawns >= " + str(cfg.min_shots) + " shots")
		# During windup ticks, HP must NEVER drop (zero untelegraphed/silent damage).
		var hit_tick: int = live.patternProjectiles[0].hitTick
		for t in range(11, hit_tick):
			var wevs := []
			Density.step_patterns(t, player, {"exposure": cfg.exp, "detection": cfg.det}, live, [], 100, wevs)
			check(live.hp == 100, cfg.expected + " deals zero damage during windup tick " + str(t))

	# 4. Verify attributable damage, dodge evasion, wall-wins-tie, and disruption interruption.
	var live_hit := {
		"hp": 100, "nextId": 400, "lastDamage": {}, "forecasts": [],
		"nextPatternTick": 9999,
		"enemies": [{"id": "30", "kind": "fogAnalyticsCloud", "x": 512, "y": 0, "z": 0, "surface": "s0", "hp": 48, "aware": true, "disruptedUntil": 0}],
		"patternProjectiles": [
			{"id": "401", "volleyId": "400", "sourceId": "30", "kind": "fogAnalyticsCloud", "pattern": "ring",
				"surface": "s0", "projectile": true, "x": 100, "y": 0, "z": 0, "vx": -120, "vz": 0, "radius": 72, "hitTick": 20, "endTick": 40, "damage": 8},
		],
	}
	# Case A: Player invulnerable -> evaded event, zero HP loss.
	var dodge_player := player.duplicate()
	dodge_player.invulnerableTicks = 5
	var ev_dodge := []
	Density.step_patterns(20, dodge_player, {"exposure": 500, "detection": "tracked"}, live_hit.duplicate(true), [], 100, ev_dodge)
	check(ev_dodge.any(func(e): return e.eventType == "evaded" and e.payload.pattern == "ring" and e.payload.get("projectile", false) == true),
		"invulnerable player evades pattern shot with projectile=true for Afterimage synergy")

	# Case B: Wall blocks shot -> miss event, zero HP loss.
	var wall := [{"surface": "s0", "x0": 40, "z0": -256, "x1": 60, "z1": 256}]
	var ev_wall := []
	Density.step_patterns(20, player, {"exposure": 500, "detection": "tracked"}, live_hit.duplicate(true), wall, 100, ev_wall)
	check(ev_wall.any(func(e): return e.eventType == "miss"), "wall wins tie and blocks pattern shot")

	# Case C: Unprotected hit -> attributable damage with sourceId + pattern + id.
	var ev_dmg := []
	var hit_copy := live_hit.duplicate(true)
	Density.step_patterns(20, player, {"exposure": 500, "detection": "tracked"}, hit_copy, [], 100, ev_dmg)
	check(hit_copy.hp == 92 and hit_copy.lastDamage.pattern == "ring" and hit_copy.lastDamage.sourceId == "30",
		"pattern hit deals attributable damage recorded in lastDamage")
	check(ev_dmg.any(func(e): return e.eventType == "damage" and e.payload.pattern == "ring"), "damage event carries pattern attribution")

	# Case D: Source disrupted during windup -> interrupted event, projectile cancelled.
	var live_int := live_hit.duplicate(true)
	live_int.enemies[0].disruptedUntil = 30
	var ev_int := []
	Density.step_patterns(15, player, {"exposure": 500, "detection": "tracked"}, live_int, [], 100, ev_int)
	check(live_int.patternProjectiles.is_empty() and ev_int.any(func(e): return e.eventType == "interrupted"),
		"disrupting source during windup interrupts pending pattern volley")

	# Case E: Source killed or disrupted on exact launch tick (tick == hitTick) -> interrupted, zero damage.
	var live_exact_kill := live_hit.duplicate(true)
	live_exact_kill.enemies.clear()
	var ev_exact_kill := []
	Density.step_patterns(20, player, {"exposure": 500, "detection": "tracked"}, live_exact_kill, [], 100, ev_exact_kill)
	check(live_exact_kill.hp == 100 and live_exact_kill.patternProjectiles.is_empty()
		and ev_exact_kill.any(func(e): return e.eventType == "interrupted"),
		"killing source on exact hitTick interrupts volley before launch")

	var live_exact_disrupt := live_hit.duplicate(true)
	live_exact_disrupt.enemies[0].disruptedUntil = 25
	var ev_exact_disrupt := []
	Density.step_patterns(20, player, {"exposure": 500, "detection": "tracked"}, live_exact_disrupt, [], 100, ev_exact_disrupt)
	check(live_exact_disrupt.hp == 100 and live_exact_disrupt.patternProjectiles.is_empty()
		and ev_exact_disrupt.any(func(e): return e.eventType == "interrupted"),
		"disrupting source on exact hitTick interrupts volley before launch")

	# Case F: Already-launched projectile (tick > hitTick) survives subsequent source death.
	var live_post_launch := live_hit.duplicate(true)
	live_post_launch.enemies.clear()
	live_post_launch.patternProjectiles[0].x = 600
	var ev_post := []
	Density.step_patterns(21, player, {"exposure": 500, "detection": "tracked"}, live_post_launch, [], 100, ev_post)
	check(live_post_launch.patternProjectiles.size() == 1 and live_post_launch.patternProjectiles[0].x == 480
		and not ev_post.any(func(e): return e.eventType == "interrupted"),
		"already-launched projectile survives source death after hitTick")

	# 5. ProjectileMesh projects player + hostile + pattern projectiles into pre-allocated MultiMesh.
	var pmesh := ProjectileMesh.new()
	root.add_child(pmesh)
	pmesh.present({
		"tick": 25,
		"pulse": {
			"projectiles": [{"x": 0, "y": 256, "z": 0, "vx": 100, "vz": 0, "sync": true}],
			"forecasts": [{"projectile": true, "spent": false, "hitTick": 20, "frontX": 256, "frontZ": 0, "x": 0, "y": 0, "z": 0, "originX": 512, "originZ": 0}],
			"patternProjectiles": [
				{"hitTick": 20, "x": 512, "y": 0, "z": 256, "vx": -100, "vz": 0},
				{"hitTick": 20, "x": 512, "y": 0, "z": -256, "vx": -100, "vz": 0},
			],
		},
	}, true)
	var pst := pmesh.stats()
	check(pst.allocated == 2048 and pst.buffer_floats == 2048 * 20 and pst.visible == 4 and pst.physics_nodes == 0,
		"ProjectileMesh projects 4 mixed projectiles with zero physics nodes")
	var dart_surf := ProjectileMesh._build_dart_mesh().surface_get_arrays(0)
	var dverts: PackedVector3Array = dart_surf[Mesh.ARRAY_VERTEX]
	var dnorms: PackedVector3Array = dart_surf[Mesh.ARRAY_NORMAL]
	var dart_inverted := 0
	for ti in range(0, dverts.size(), 3):
		var fn := (dverts[ti + 2] - dverts[ti]).cross(dverts[ti + 1] - dverts[ti])
		if fn.dot(dnorms[ti]) <= 0.0:
			dart_inverted += 1
	check(dverts.size() == 24 and dart_inverted == 0,
		"ProjectileMesh faceted dart has 8 CW outward triangles: inverted=" + str(dart_inverted))
	pmesh.free()

	# 6. 3x deterministic replay parity under uss-rules-002 (and confirm uss-rules-001 unchanged).
	var v2_digests := []
	for trial in 3:
		var r := Route.new()
		check(r.operation("quick", "20261212", "civicPulse", "normal", true), "uss-rules-002 route init")
		check(r.state.identity.rulesetVersion == "uss-rules-002", "rulesetVersion is uss-rules-002")
		for t in 180:
			r.move({"moveX": 127 if t < 60 else -127, "moveZ": -127 if t < 90 else 127,
				"dodge": t == 40, "interact": false, "targetCycle": t == 1, "choiceId": null})
		v2_digests.append(r.kernel.digest())
	check(v2_digests[0] == v2_digests[1] and v2_digests[1] == v2_digests[2],
		"3x identical uss-rules-002 replay digest")

	var r1 := Route.new()
	check(r1.operation("quick", "20261212", "civicPulse", "normal", false), "uss-rules-001 default preserved")
	check(r1.state.identity.rulesetVersion == "uss-rules-001" and not r1.state.pulse.has("patternProjectiles"),
		"uss-rules-001 stays completely isolated from uss-rules-002 fields")

	if not failed:
		print("PASS density patterns ", v2_digests[0])
	quit(int(failed))
