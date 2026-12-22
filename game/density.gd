extends RefCounted
## DENSITY-3 & DENSITY-4: Deterministic integer density scaling, exposure-scaled
## projectile patterns (rings, spirals, walls), and exposure-tied weapon evolutions.
## Active strictly under rulesetVersion == "uss-rules-002". Zero floats, zero new RNG.

const Director := preload("res://director.gd")
const Roles := preload("res://roles.gd")
const Movement := preload("res://movement.gd")
const PLAYER := "124"
const MAX_PATTERN_PROJECTILES := 512
const VERSIONS_DENSITY := {
	"rulesetVersion": "uss-rules-002", "contentVersion": "uss-content-002",
	"arenaVersion": "uss-civic-seam-001", "generatorVersion": "uss-worldgen-001",
	"commandVersion": "uss-command-001", "replayVersion": "uss-replay-001",
	"profileVersion": "uss-save-001",
}


static func identity_for(world: Dictionary, loadout := "civicPulse", difficulty := "normal") -> Dictionary:
	var request: Dictionary = world.recipe.request
	var id := VERSIONS_DENSITY.duplicate()
	id.merge({"mode": request.mode, "seed": request.seed, "recipeDigest": world.recipeDigest,
		"loadout": loadout, "difficulty": difficulty})
	return id


static func is_valid_identity(id: Variant, world: Dictionary) -> bool:
	if world.recipe.request.generatorVersion != VERSIONS_DENSITY.generatorVersion or not Movement._shape(id, 12):
		return false
	for k in id:
		if typeof(id[k]) != TYPE_STRING:
			return false
	if id.get("difficulty") not in ["assist", "normal", "hard"]:
		return false
	if id.get("loadout") not in ["civicPulse", "chorus", "afterimage", "arcLoom"]:
		return false
	if world.recipe.request.mode == "daily" and id.difficulty != "normal":
		return false
	return id == identity_for(world, id.loadout, id.difficulty)

# Exact 16-direction integer unit LUT in Q8 (dx^2 + dz^2 ~= 65536).
const DIR_LUT_16 := [
	[256, 0], [237, 98], [181, 181], [98, 237],
	[0, 256], [-98, 237], [-181, 181], [-237, 98],
	[-256, 0], [-237, -98], [-181, -181], [-98, -237],
	[0, -256], [98, -237], [181, -181], [237, -98],
]

# Contract constants matching contracts/gameplay-v4-density.json.
const BEAM_PIERCE_REACH_Q8 := 2048
const BEAM_PIERCE_WIDTH_Q8 := 192
const LOOM_CHAIN_REACH_Q8 := 1024


static func enemy_cap(detection: String) -> int:
	return Director.DENSITY_CAPS.get(detection, 160)


static func income_multiplier(detection: String) -> int:
	return Director.DENSITY_INCOME_MULT.get(detection, 100)


static func exposure_tier(exposure: int) -> int:
	if exposure >= 700:
		return 2
	if exposure >= 400:
		return 1
	return 0


static func _emit(events: Array, tick: int, phase: int, kind: String, source: String, target: String, data := {}):
	var idx := events.size()
	events.append({
		"tick": tick, "phase": phase, "ordinal": idx, "insertionSeq": idx,
		"eventType": kind, "primaryId": source, "secondaryId": target,
		"payload": data.duplicate(true),
	})


@warning_ignore("integer_division")
static func _pattern_for(enemy: Dictionary, detection: String) -> Dictionary:
	var kind: String = enemy.kind
	if detection in ["hunted", "lockdown"] and kind in ["sutroSignalWitch", "interceptorDrone", "improperSearchDaemon", "algorithmicModerate"]:
		return {
			"pattern": "spiral",
			"count": 10 if detection == "lockdown" else 8,
			"windup": 36, "speed": 116, "radius": 72, "life": 36, "damage": 8,
		}
	if kind in ["cableCarCorrelator", "relayWarden"]:
		return {
			"pattern": "wall",
			"count": 7 if detection == "lockdown" else 5,
			"windup": 42, "speed": 104, "radius": 76, "life": 34, "damage": 9,
		}
	return {
		"pattern": "ring",
		"count": 12 if detection == "lockdown" else (8 if detection == "hunted" else 6),
		"windup": 42, "speed": 108, "radius": 72, "life": 36, "damage": 8,
	}


@warning_ignore("integer_division")
static func _spawn_volley(tick: int, enemy: Dictionary, player: Dictionary, spec: Dictionary,
		live: Dictionary, solids: Array, scale: int, events: Array):
	var pshots: Array = live.patternProjectiles
	var volley_id := str(live.nextId)
	live.nextId += 1
	var dmg: int = (int(spec.damage) * scale + 50) / 100
	var hit_tick: int = tick + int(spec.windup)
	var end_tick: int = hit_tick + int(spec.life)
	var count: int = int(spec.count)
	var pattern: String = spec.pattern

	# Mandatory authority-matched telegraph BEFORE hitTick (zero silent damage).
	var warn := {
		"id": volley_id, "sourceId": enemy.id, "kind": enemy.kind, "pattern": pattern,
		"shape": "ring" if pattern != "wall" else "line",
		"x": enemy.x, "y": enemy.y, "z": enemy.z, "surface": enemy.surface,
		"originX": enemy.x, "originZ": enemy.z, "radius": int(spec.radius) * 4,
		"hitTick": hit_tick, "endTick": end_tick, "damage": dmg, "count": count,
		"projectile": true,
	}
	_emit(events, tick, 4, "warning", enemy.id, PLAYER, warn)
	_emit(events, tick, 4, "patternVolley", enemy.id, PLAYER, warn)

	var phase_step: int = (tick / 15) % 16
	var dx_p: int = player.x - enemy.x
	var dz_p: int = player.z - enemy.z
	var aim_idx := 0
	var best_dot := -1000000000
	for k in 16:
		var dot: int = dx_p * int(DIR_LUT_16[k][0]) + dz_p * int(DIR_LUT_16[k][1])
		if dot > best_dot:
			best_dot = dot
			aim_idx = k

	var speed: int = int(spec.speed)
	for i in count:
		if pshots.size() >= MAX_PATTERN_PROJECTILES:
			break
		var pid := str(live.nextId)
		live.nextId += 1
		var sx: int = enemy.x
		var sz: int = enemy.z
		var dir: Array
		if pattern == "wall":
			dir = DIR_LUT_16[aim_idx]
			var perp: Array = DIR_LUT_16[(aim_idx + 4) % 16]
			var offset: int = i - (count / 2)
			var cand_x: int = sx + int(perp[0]) * offset * 2
			var cand_z: int = sz + int(perp[1]) * offset * 2
			if Director.visible(enemy, {"x": cand_x, "z": cand_z, "surface": enemy.surface}, solids):
				sx = cand_x
				sz = cand_z
		elif pattern == "spiral":
			# Multiply before integer division so all 16 directions distribute evenly around 360 deg.
			var idx := (phase_step + i * 16 / maxi(1, count)) % 16
			dir = DIR_LUT_16[idx]
		else:
			var idx := (i * 16 / maxi(1, count)) % 16
			dir = DIR_LUT_16[idx]
		var vx: int = int(dir[0]) * speed / 256
		var vz: int = int(dir[1]) * speed / 256
		pshots.append({
			"id": pid, "volleyId": volley_id, "sourceId": enemy.id, "kind": enemy.kind,
			"pattern": pattern, "surface": enemy.surface, "projectile": true,
			"x": sx, "y": enemy.y, "z": sz, "vx": vx, "vz": vz,
			"radius": int(spec.radius), "hitTick": hit_tick, "endTick": end_tick,
			"damage": dmg,
		})
	live.nextPatternTick = tick + (90 if count >= 10 else 120)


## DENSITY-3 step: emit exposure-scaled patterned volleys and resolve integer sweeps.
@warning_ignore("integer_division")
static func step_patterns(tick: int, player: Dictionary, contact: Dictionary, live: Dictionary,
		solids: Array, scale: int, events: Array):
	if not live.has("patternProjectiles"):
		live.patternProjectiles = []
	if not live.has("nextPatternTick"):
		live.nextPatternTick = 120
	if int(live.get("hp", 0)) <= 0:
		live.patternProjectiles.clear()
		return

	var live_by_id := {}
	for e in live.enemies:
		live_by_id[e.id] = e

	var exposure: int = int(contact.get("exposure", 0))
	var detection: String = contact.get("detection", "hidden")
	# Quiet paths (hidden/observed, exposure < 400) NEVER spawn bullet-hell patterns.
	if exposure >= 400 and tick >= int(live.nextPatternTick) and live.patternProjectiles.size() < MAX_PATTERN_PROJECTILES - 12:
		var candidates := []
		for e in live.enemies:
			if not e.get("aware", false) or tick < int(e.get("disruptedUntil", 0)):
				continue
			if e.surface != player.surface:
				continue
			if Roles._dist(e, player) <= 4096 * 4096 and Director.visible(e, player, solids):
				candidates.append(e)
		candidates.sort_custom(func(a, b): return int(a.id) < int(b.id))
		if not candidates.is_empty():
			var emitter: Dictionary = candidates[0]
			var spec := _pattern_for(emitter, detection)
			_spawn_volley(tick, emitter, player, spec, live, solids, scale, events)

	# Sweep active pattern projectiles with exact integer segment + wall-wins-tie collision.
	var remaining := []
	for pshot in live.patternProjectiles:
		var src: Dictionary = live_by_id.get(pshot.sourceId, {})
		var hit_tick: int = int(pshot.hitTick)
		if tick < hit_tick:
			if src.is_empty() or tick < int(src.get("disruptedUntil", 0)):
				_emit(events, tick, 5, "interrupted", pshot.sourceId, PLAYER, pshot)
				continue
			remaining.append(pshot)
			continue
		# Exact launch tick honors last-tick kill/disruption before the volley launches;
		# already-launched projectiles (tick > hitTick) continue flying cleanly.
		if tick == hit_tick and (src.is_empty() or tick < int(src.get("disruptedUntil", 0))):
			_emit(events, tick, 5, "interrupted", pshot.sourceId, PLAYER, pshot)
			continue
		var a := {"x": int(pshot.x), "z": int(pshot.z), "surface": pshot.surface}
		var b := {"x": int(pshot.x) + int(pshot.vx), "z": int(pshot.z) + int(pshot.vz), "surface": pshot.surface}
		pshot.x = b.x
		pshot.z = b.z
		# Wall wins exact tie: if travel segment crosses a solid wall, projectile expires cleanly.
		if not Director.visible(a, b, solids):
			_emit(events, tick, 5, "miss", pshot.sourceId, PLAYER, pshot)
			continue
		var hit: bool = pshot.surface == player.surface and Roles.in_segment(a, b, player, int(pshot.radius)) and Director.visible(a, player, solids)
		if hit:
			if int(player.get("invulnerableTicks", 0)) > 0:
				_emit(events, tick, 5, "evaded", pshot.sourceId, PLAYER, pshot)
				continue
			if tick < int(live.get("protectedUntil", 0)):
				_emit(events, tick, 5, "guarded", pshot.sourceId, PLAYER, pshot)
				continue
			if tick < int(live.get("guardedUntil", 0)):
				live.guardedUntil = 0
				_emit(events, tick, 5, "guarded", pshot.sourceId, PLAYER, pshot)
				continue
			var amount := mini(int(live.hp), int(pshot.damage))
			live.hp -= amount
			live.lastDamage = {
				"sourceId": pshot.sourceId, "tick": tick, "amount": amount,
				"kind": pshot.kind, "pattern": pshot.pattern, "attempted": int(pshot.damage), "id": pshot.id,
			}
			_emit(events, tick, 5, "damage", pshot.sourceId, PLAYER, live.lastDamage)
			if live.hp <= 0:
				live.patternProjectiles.clear()
				live.forecasts.clear()
				_emit(events, tick, 7, "death", pshot.sourceId, PLAYER, live.lastDamage)
				return
			continue
		if tick >= int(pshot.endTick):
			continue
		remaining.append(pshot)
	live.patternProjectiles = remaining


## Integer floor square root (deterministic across platforms, zero floats).
static func _isqrt(n: int) -> int:
	if n <= 0:
		return 0
	var x := n
	var y := (x + 1) >> 1
	while y < x:
		x = y
		y = (x + n / x) >> 1
	return x


## DENSITY-4 Phase 5: Resolve queued Afterimage decoy pulse and primary-hit evolutions
## BEFORE _boss.flush(), _contact.step(), _progress(), and _checkpoint().
## Cause events are emitted at Phase 5 strictly before their Phase 5 damage/defeated effects.
@warning_ignore("integer_division")
static func apply_hit_evolutions(tick: int, player: Dictionary, contact: Dictionary, nodes_state: Dictionary,
		build: Dictionary, arsenal, events: Array, before_enemies: Array = []):
	var live: Dictionary = arsenal.live()
	if int(live.get("hp", 0)) <= 0:
		return

	# 1. Discharge any Afterimage decoy field queued by "primed" on the previous tick.
	if live.has("pendingDecoy") and not live.pendingDecoy.is_empty():
		var dec: Dictionary = live.pendingDecoy
		live.pendingDecoy = {}
		var radius: int = int(dec.radius)
		var dmg: int = int(dec.damage)
		var origin := {"x": int(dec.x), "z": int(dec.z), "surface": String(dec.surface)}
		var affected := []
		for e in live.enemies.duplicate():
			if e.surface == origin.surface and Roles._dist(origin, e) <= radius * radius and Director.visible(origin, e, arsenal._solids):
				affected.append(e)
		affected.sort_custom(func(a, b): return int(a.id) < int(b.id))
		_emit(events, tick, 5, "decoyField", PLAYER, PLAYER, {
			"x": origin.x, "z": origin.z, "radius": radius, "tier": int(dec.tier),
			"synergy": bool(dec.synergy), "targets": affected.size(),
		})
		var fake_shot := {"id": "evo-decoy-" + str(tick), "targetId": "", "sync": false}
		for e in affected:
			if arsenal._hit_enemy(fake_shot, e, dmg, events):
				if e.hp > 0:
					e.disruptedUntil = maxi(int(e.get("disruptedUntil", 0)), tick + 90)
					_emit(events, tick, 5, "disrupted", PLAYER, e.id, {"id": fake_shot.id, "until": e.disruptedUntil})

	var exposure: int = int(contact.get("exposure", 0))
	var tier := exposure_tier(exposure)
	var disrupted_nodes := 0
	if not nodes_state.is_empty():
		disrupted_nodes = int(nodes_state.get("destroyedCameras", 0)) + maxi(0, int(nodes_state.get("totalCameras", 0)) - int(nodes_state.get("activeCameras", 0)) - int(nodes_state.get("destroyedCameras", 0)))
	var loadout: String = live.get("loadout", "civicPulse")
	var branch: String = build.get("branch", "")

	# Scan Phase-5 primary damage impacts from this tick.
	var primary_hits := []
	for ev in events:
		if ev.eventType == "damage" and ev.primaryId == PLAYER and not ev.payload.get("secondary", false):
			primary_hits.append(ev)
	if primary_hits.is_empty():
		return

	var hit_ev: Dictionary = primary_hits[0]
	var hit_target_id: String = hit_ev.secondaryId

	# Locate the hit target's integer coordinates (from live enemies or pre-impact snapshot if defeated).
	var hit_anchor := {}
	for e in live.enemies:
		if e.id == hit_target_id:
			hit_anchor = {"x": int(e.x), "z": int(e.z), "surface": String(e.surface)}
			break
	if hit_anchor.is_empty():
		for e in before_enemies:
			if e.id == hit_target_id:
				hit_anchor = {"x": int(e.x), "z": int(e.z), "surface": String(e.surface)}
				break
	if hit_anchor.is_empty():
		hit_anchor = {"x": int(player.x), "z": int(player.z), "surface": String(player.surface)}

	# 2. Civic Pulse: True collinear piercing beam along player -> hit_anchor extended by
	#    BEAM_PIERCE_REACH_Q8 (2048) with half-width BEAM_PIERCE_WIDTH_Q8 (192).
	if loadout == "civicPulse" and (hit_ev.payload.get("focus", false) or hit_ev.payload.get("sync", false)) and (tier >= 1 or disrupted_nodes >= 2):
		var eff_tier := maxi(1, tier)
		var max_pierce := 1 + eff_tier
		var beam_dmg := 6 + 2 * eff_tier
		var dx: int = hit_anchor.x - int(player.x)
		var dz: int = hit_anchor.z - int(player.z)
		var d2: int = dx * dx + dz * dz
		if d2 > 0:
			var dist: int = maxi(1, _isqrt(d2))
			var beam_end := {
				"x": hit_anchor.x + dx * BEAM_PIERCE_REACH_Q8 / dist,
				"z": hit_anchor.z + dz * BEAM_PIERCE_REACH_Q8 / dist,
				"surface": hit_anchor.surface,
			}
			var extra := []
			for e in live.enemies:
				if e.id == hit_target_id or e.surface != hit_anchor.surface or not e.get("aware", false):
					continue
				# Must lie forward along the collinear beam corridor past hit_anchor and have clear LoS.
				if Roles.in_segment(hit_anchor, beam_end, e, BEAM_PIERCE_WIDTH_Q8) and Director.visible(hit_anchor, e, arsenal._solids):
					extra.append(e)
			extra.sort_custom(func(a, b):
				var da := Roles._dist(hit_anchor, a)
				var db := Roles._dist(hit_anchor, b)
				return da < db if da != db else int(a.id) < int(b.id))
			var sliced := extra.slice(0, max_pierce)
			if not sliced.is_empty():
				_emit(events, tick, 5, "evolutionBeam", PLAYER, hit_target_id, {
					"x": hit_anchor.x, "z": hit_anchor.z, "endX": beam_end.x, "endZ": beam_end.z,
					"tier": eff_tier, "pierced": sliced.size(),
				})
				var beam_shot := {"id": str(hit_ev.payload.get("id", "beam")), "targetId": hit_target_id, "sync": false}
				for e in sliced:
					arsenal._hit_enemy(beam_shot, e, beam_dmg, events)

	# 3. Chorus: Echo Multiplication from hit_anchor when tier >= 1 or signalJammer equipped.
	elif loadout == "chorus" and (tier >= 1 or branch == "signalJammer"):
		var extra_echoes := tier + (1 if branch == "signalJammer" else 0)
		var extra := []
		for e in live.enemies:
			if e.id == hit_target_id or e.surface != hit_anchor.surface or not e.get("aware", false):
				continue
			if Roles._dist(hit_anchor, e) <= 2048 * 2048 and Director.visible(hit_anchor, e, arsenal._solids):
				extra.append(e)
		extra.sort_custom(func(a, b):
			var da := Roles._dist(hit_anchor, a)
			var db := Roles._dist(hit_anchor, b)
			return da < db if da != db else int(a.id) < int(b.id))
		var sliced := extra.slice(0, extra_echoes)
		if not sliced.is_empty():
			_emit(events, tick, 5, "evolutionEcho", PLAYER, hit_target_id, {
				"x": hit_anchor.x, "z": hit_anchor.z, "tier": tier, "synergy": branch == "signalJammer",
				"targets": sliced.size(),
			})
			var echo_shot := {"id": str(hit_ev.payload.get("id", "echo")), "targetId": hit_target_id, "sync": false}
			for e in sliced:
				arsenal._hit_enemy(echo_shot, e, 4 + tier, events)

	# 4. Arc Loom: Subgraph Disable within LOOM_CHAIN_REACH_Q8 (1024) of hit_anchor when tier >= 1 or ricochetPulse equipped.
	elif loadout == "arcLoom" and (tier >= 1 or branch == "ricochetPulse"):
		var extra_hops := tier + (1 if branch == "ricochetPulse" else 0)
		var extra := []
		for e in live.enemies:
			if e.id == hit_target_id or e.surface != hit_anchor.surface or not e.get("aware", false):
				continue
			if Roles._dist(hit_anchor, e) <= LOOM_CHAIN_REACH_Q8 * LOOM_CHAIN_REACH_Q8 and Director.visible(hit_anchor, e, arsenal._solids):
				extra.append(e)
		extra.sort_custom(func(a, b):
			var da := Roles._dist(hit_anchor, a)
			var db := Roles._dist(hit_anchor, b)
			return da < db if da != db else int(a.id) < int(b.id))
		var sliced := extra.slice(0, extra_hops)
		if not sliced.is_empty():
			_emit(events, tick, 5, "subgraphDisable", PLAYER, hit_target_id, {
				"x": hit_anchor.x, "z": hit_anchor.z, "tier": tier, "synergy": branch == "ricochetPulse",
				"hops": sliced.size(),
			})
			var loom_shot := {"id": str(hit_ev.payload.get("id", "loom")), "targetId": hit_target_id, "sync": false}
			for e in sliced:
				# arsenal._hit_enemy() already emits "disrupted" (+60) for arcLoom hits;
				# extend duration to +90 cleanly without emitting a duplicate "disrupted" event.
				if arsenal._hit_enemy(loom_shot, e, 3 + tier, events) and e.hp > 0:
					e.disruptedUntil = maxi(int(e.get("disruptedUntil", 0)), tick + 90)
					e.markedUntil = maxi(int(e.get("markedUntil", 0)), tick + 180)
					_emit(events, tick, 5, "marked", PLAYER, e.id, {"id": loom_shot.id, "until": e.markedUntil})


## DENSITY-4 Phase 10: Queue Afterimage decoy pulse cleanly after "primed" so it discharges
## in Phase 5 on the next tick (preserving primed -> decoyField -> damage/defeated causality).
static func queue_prime_evolutions(_tick: int, player: Dictionary, contact: Dictionary,
		build: Dictionary, live: Dictionary, events: Array):
	if int(live.get("hp", 0)) <= 0 or live.get("loadout", "") != "afterimage":
		return
	var tier := exposure_tier(int(contact.get("exposure", 0)))
	var branch: String = build.get("branch", "")
	if tier < 1 and branch != "ghostStep":
		return
	for ev in events:
		if ev.eventType == "primed":
			var is_dodge: bool = ev.payload.get("kind", "") == "dodge"
			var cx: int = int(player.get("originX", player.x)) if is_dodge else int(player.x)
			var cz: int = int(player.get("originZ", player.z)) if is_dodge else int(player.z)
			live.pendingDecoy = {
				"x": cx, "z": cz, "surface": String(player.surface),
				"radius": 768 + tier * 256 + (256 if branch == "ghostStep" else 0),
				"damage": 8 + 3 * tier, "tier": tier, "synergy": branch == "ghostStep",
			}
			return
