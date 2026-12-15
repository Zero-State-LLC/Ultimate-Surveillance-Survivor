extends SceneTree
## DENSITY-4 (#43, A06/A08): Exposure-tied weapon and countermeasure evolutions
## for all 4 loadouts (Civic Pulse, Chorus, Afterimage, Arc Loom), exact contract
## geometry, causal phase ordering, Workshop kill credit, quiet-path viability,
## receipt recording, cross-version replay isolation, and determinism.

const Density := preload("res://density.gd")
const Arsenal := preload("res://arsenal.gd")
const Route := preload("res://route.gd")
const Receipt := preload("res://receipt.gd")
const Playback := preload("res://playback.gd")

var failed := false

func check(ok: bool, msg: String):
	if not ok:
		print("FAIL ", msg)
		failed = true

func _initialize():
	call_deferred("_run")

func _make_arsenal(loadout: String, branch := "") -> Arsenal:
	var a := Arsenal.new()
	var recipe := {"slots": [{"x": 0, "y": 0, "z": 0, "surface": "s0"}], "solids": []}
	a.reset(recipe)
	a.configure(loadout)
	a.apply_build({"branch": branch, "specialization": "", "perks": []})
	var live := a.live()
	live.enemies = [
		# Primary target at (+512, 0)
		{"id": "1", "kind": "victorianVendor", "x": 512, "y": 0, "z": 0, "surface": "s0", "hp": 46, "maxHp": 46, "aware": true, "disruptedUntil": 0, "markedUntil": 0, "guardedUntil": 0},
		# Collinear behind target within pierce_reach_q8 (2048) AND within arcLoom chain_reach_q8 (1024) of target 1
		{"id": "2", "kind": "interceptorDrone", "x": 1024, "y": 0, "z": 64, "surface": "s0", "hp": 34, "maxHp": 34, "aware": true, "disruptedUntil": 0, "markedUntil": 0, "guardedUntil": 0},
		# Collinear behind target within pierce_reach_q8 (2048) AND within arcLoom chain_reach_q8 (1024) of target 1
		{"id": "3", "kind": "sutroSignalWitch", "x": 1400, "y": 0, "z": -64, "surface": "s0", "hp": 40, "maxHp": 40, "aware": true, "disruptedUntil": 0, "markedUntil": 0, "guardedUntil": 0},
		# Behind player (180 deg opposite at -1280, 0) — MUST NOT be hit by Civic Pulse beam or Arc Loom 1024-Q8 chain!
		{"id": "4", "kind": "autonomousInformant", "x": -1280, "y": 0, "z": 0, "surface": "s0", "hp": 32, "maxHp": 32, "aware": true, "disruptedUntil": 0, "markedUntil": 0, "guardedUntil": 0},
		# Near target 1 (offset lateral at +512, +512) — within Chorus echo & Arc Loom 1024 chain, outside Civic Pulse 192-Q8 beam corridor
		{"id": "5", "kind": "autonomousInformant", "x": 512, "y": 0, "z": 512, "surface": "s0", "hp": 32, "maxHp": 32, "aware": true, "disruptedUntil": 0, "markedUntil": 0, "guardedUntil": 0},
	]
	return a

func _run():
	var player := {"id": "124", "x": 0, "y": 0, "z": 0, "originX": -2560, "originZ": 0, "surface": "s0"}
	var high_contact := {"exposure": 750, "detection": "hunted"}
	var quiet_contact := {"exposure": 0, "detection": "hidden"}

	# 1. Civic Pulse: True collinear beam corridor (pierce_reach=2048, width=192) — hits collinear 2 & 3, NEVER hits behind-player 4 or lateral 5!
	var a_cp := _make_arsenal("civicPulse")
	var ev_cp := [{"phase": 5, "eventType": "damage", "primaryId": "124", "secondaryId": "1", "payload": {"id": "s1", "focus": true, "sync": false, "secondary": false, "amount": 15}}]
	Density.apply_hit_evolutions(50, player, high_contact, {}, {"branch": ""}, a_cp, ev_cp)
	var beam_idx := -1
	var first_beam_dmg_idx := -1
	for i in ev_cp.size():
		if ev_cp[i].eventType == "evolutionBeam":
			beam_idx = i
		elif beam_idx >= 0 and first_beam_dmg_idx < 0 and ev_cp[i].eventType == "damage":
			first_beam_dmg_idx = i
	check(beam_idx >= 0 and ev_cp[beam_idx].phase == 5 and ev_cp[beam_idx].payload.pierced == 2 and first_beam_dmg_idx > beam_idx,
		"civicPulse evolutionBeam emits phase-5 cause before damage and pierces exact 2 collinear targets")
	check(a_cp.live().enemies[1].hp < 34 and a_cp.live().enemies[2].hp < 40, "collinear enemies 2 and 3 damaged by beam")
	check(a_cp.live().enemies[3].hp == 32 and a_cp.live().enemies[4].hp == 32,
		"behind-player enemy 4 and off-axis lateral enemy 5 untouched by collinear beam")

	# Quiet-path check: Civic Pulse with exposure 0 and 0 disrupted nodes does NOT trigger evolution.
	var a_cp_q := _make_arsenal("civicPulse")
	var ev_cp_q := [{"phase": 5, "eventType": "damage", "primaryId": "124", "secondaryId": "1", "payload": {"id": "s1", "focus": true, "sync": false, "secondary": false, "amount": 15}}]
	Density.apply_hit_evolutions(50, player, quiet_contact, {}, {"branch": ""}, a_cp_q, ev_cp_q)
	check(not ev_cp_q.any(func(e): return e.eventType == "evolutionBeam"), "quiet civicPulse preserves baseline behavior")

	# 2. Chorus: Echo Multiplication + signalJammer synergy (phase 5 cause before effect).
	var a_ch := _make_arsenal("chorus", "signalJammer")
	var ev_ch := [{"phase": 5, "eventType": "damage", "primaryId": "124", "secondaryId": "1", "payload": {"id": "s2", "focus": false, "sync": false, "secondary": false, "amount": 8}}]
	Density.apply_hit_evolutions(50, player, high_contact, {}, {"branch": "signalJammer"}, a_ch, ev_ch)
	check(ev_ch.any(func(e): return e.eventType == "evolutionEcho" and e.phase == 5 and e.payload.synergy == true and e.payload.targets == 3),
		"chorus tier-2 + signalJammer synergy echoes to 3 extra targets at phase 5")

	# 3. Afterimage: contactBreak centers decoyField at player.x/z (NOT stale originX=-2560), queues at phase 10 and discharges at phase 5.
	var a_ai := _make_arsenal("afterimage", "ghostStep")
	var ev_prime := [{"phase": 10, "eventType": "primed", "primaryId": "124", "secondaryId": "124", "payload": {"kind": "contactBreak"}}]
	Density.queue_prime_evolutions(50, player, high_contact, {"branch": "ghostStep"}, a_ai.live(), ev_prime)
	check(a_ai.live().pendingDecoy.x == 0 and a_ai.live().pendingDecoy.z == 0,
		"afterimage contactBreak centers decoy at current player position, not stale dodge origin")
	var ev_dec := []
	Density.apply_hit_evolutions(51, player, high_contact, {}, {"branch": "ghostStep"}, a_ai, ev_dec)
	check(ev_dec.size() >= 2 and ev_dec[0].eventType == "decoyField" and ev_dec[0].phase == 5 and ev_dec[0].payload.targets >= 3,
		"decoyField discharges at phase 5 before damage/disrupted events")
	check(a_ai.live().enemies[0].disruptedUntil == 141, "decoyField disrupts enemies in radius")

	# 4. Arc Loom: Subgraph Disable respects chain_reach_q8=1024 from hit target (never hits enemy 4 at -1280) and emits ZERO duplicate disrupted events.
	var a_al := _make_arsenal("arcLoom", "ricochetPulse")
	var ev_al := [{"phase": 5, "eventType": "damage", "primaryId": "124", "secondaryId": "1", "payload": {"id": "s4", "focus": false, "sync": false, "secondary": false, "amount": 7}}]
	Density.apply_hit_evolutions(50, player, high_contact, {}, {"branch": "ricochetPulse"}, a_al, ev_al)
	check(ev_al.any(func(e): return e.eventType == "subgraphDisable" and e.phase == 5 and e.payload.synergy == true and e.payload.hops == 3),
		"arcLoom tier-2 + ricochetPulse chains 3 targets within 1024 Q8 of hit target")
	check(a_al.live().enemies[3].hp == 32, "arcLoom never chains past 1024 Q8 to distant behind-player enemy 4")
	var dis_for_2 := ev_al.filter(func(e): return e.eventType == "disrupted" and e.secondaryId == "2").size()
	check(dis_for_2 == 1 and a_al.live().enemies[1].disruptedUntil == 140 and a_al.live().enemies[1].markedUntil == 230,
		"arcLoom emits single disrupted event (no duplicate) with extended +90 duration and +180 mark: count=" + str(dis_for_2))

	# 5. Live Workshop kill-credit causality regression: evolution kill MUST increment state.checkpoint.progress!
	var wr := Route.new()
	check(wr.workshop("20261212", "chorus", "normal", true), "uss-rules-002 workshop init")
	# Put player in exposure >= 400 with low-HP secondary enemy so evolutionEcho secures a kill inside step().
	wr.kernel._contact._state.exposure = 500
	wr.kernel._contact._state.detection = "tracked"
	wr.kernel._state.contact.exposure = 500
	wr.kernel._state.contact.detection = "tracked"
	var wlive := wr.kernel._arsenal.live()
	wlive.enemies[0].x = wr.state.player.x + 512
	wlive.enemies[0].z = wr.state.player.z
	wlive.enemies[0].hp = 46
	wlive.enemies[0].aware = true
	wlive.enemies[1].x = wr.state.player.x + 768
	wlive.enemies[1].z = wr.state.player.z
	wlive.enemies[1].hp = 7 # Base Chorus echo deals 4 (leaves 3 HP), then evolutionEcho deals 5 to secure the kill!
	wlive.enemies[1].aware = true
	var got_evo_kill := false
	for wt in 30:
		wr.move({"moveX": 0, "moveZ": 0, "dodge": false, "interact": false, "targetCycle": wt == 0, "choiceId": null})
		if wr.events.any(func(e): return e.eventType == "evolutionEcho") and wr.events.any(func(e): return e.eventType == "defeated"):
			got_evo_kill = true
			break
	check(got_evo_kill and (wr.state.checkpoint.progress > 0 or wr.state.checkpoint.clears > 0),
		"Workshop evolution kill properly credited to checkpoint progress/clears: " + str(wr.state.checkpoint))

	# 6. Receipt recording under uss-rules-002 + cross-version isolation + 2x determinism across all 4 loadouts.
	for kit in Arsenal.LOADOUTS:
		var digests := []
		var last_receipt := {}
		for trial in 2:
			var r := Route.new()
			check(r.operation("quick", "20261212", kit, "normal", true), "uss-rules-002 init " + kit)
			var obs := Receipt.new()
			check(obs.begin(r.state, "2026-12-14"), "receipt begin " + kit)
			for t in 120:
				var cmd := {"moveX": 127 if t < 40 else 0, "moveZ": -127 if t < 80 else 127,
					"dodge": t == 25, "interact": false, "targetCycle": t == 1, "choiceId": null}
				if r.move(cmd):
					check(obs.observe(r.state, r.events), "receipt observe " + kit)
			digests.append(r.kernel.digest())
			last_receipt = obs.finish(r.kernel.digest(), r.state.terminal == "")
		check(digests[0] == digests[1], kit + " deterministic across repeat uss-rules-002 runs")
		check(last_receipt.has("density") and last_receipt.identity.rulesetVersion == "uss-rules-002",
			kit + " receipt records density telemetry block under uss-rules-002")

	# 7. Verify uss-rules-001 receipt omits "density" block and cross-version tampering is rejected fail-closed.
	var r1 := Route.new()
	check(r1.operation("quick", "20261212", "civicPulse", "normal", false), "uss-rules-001 init")
	var obs1 := Receipt.new()
	check(obs1.begin(r1.state, "2026-12-14"), "uss-rules-001 receipt begin")
	r1.move({"moveX": 127, "moveZ": 0, "dodge": false, "interact": false, "targetCycle": false, "choiceId": null})
	obs1.observe(r1.state, r1.events)
	var rec1 := obs1.finish(r1.kernel.digest(), true)
	check(not rec1.has("density") and rec1.identity.rulesetVersion == "uss-rules-001",
		"uss-rules-001 receipt schema stays 100% untouched")

	var tampered: Dictionary = rec1.identity.duplicate(true)
	tampered.rulesetVersion = "uss-rules-002"
	check(Playback._start(tampered) == null, "cross-version tampered identity rejected fail-closed")

	if not failed:
		print("PASS density evolutions 4_loadouts")
	quit(int(failed))
