extends SceneTree
## DENSITY-2 CPU cost of the game path: HordeMesh.present() on 1,000 kernel-shaped enemies, the call the
## encounter makes every frame. Prints timings only: they depend on the host, and the GPU here is shared,
## so treat them as indicative and compare runs made the same way on the same host.
## Scenarios (200 ticks each, the first 20 discarded):
##   still           - nobody moves: every frame should take the unchanged-enemy fast path
##   half moving     - every other enemy steps 8 Q8 per tick, the player stands still
##   moving focus    - the same, and the player walks, so every facing changes
##   fight           - half moving, with 60 live windups and 20 projectiles in flight
const HordeMesh := preload("res://horde_mesh.gd")
const KINDS := ["victorianVendor", "interceptorDrone", "fogAnalyticsCloud", "relayWarden", "autonomousInformant", "sutroSignalWitch"]

func _initialize():
	_run.call_deferred()

func _enemies() -> Array:
	var enemies := []
	for i in 1000:
		enemies.append({"id": str(1000 + i), "kind": KINDS[i % 6], "x": 2048 + (i % 40) * 384, "y": 0,
			"z": 2048 + (i / 40) * 384, "hp": 40, "aware": i % 3 != 0})
	return enemies

func _scenario(label: String, moving: bool, moving_focus: bool, fight: bool):
	var horde := HordeMesh.new()
	root.add_child(horde)
	horde.reset()
	var enemies := _enemies()
	var samples: Array[int] = []
	for t in 200:
		var tick := 1000 + t
		for i in enemies.size():
			if moving and i % 2 == 0:
				enemies[i].z += 8
		var forecasts := []
		if fight:
			for k in 80:
				var source: Dictionary = enemies[(k * 12) % enemies.size()]
				# 60 windups due over the next 48 ticks, 20 shots already launched.
				var hit := tick + 1 + (k * 7 + t) % 48 if k < 60 else tick - 1 - k % 10
				forecasts.append({"id": "f%d" % k, "sourceId": source.id, "kind": source.kind, "hitTick": hit,
					"endTick": hit + 40, "projectile": k >= 60})
		var player := {"x": 9000 + (t * 19 if moving_focus else 0), "y": 0, "z": 9000}
		var state := {"tick": tick, "player": player, "pulse": {"enemies": enemies, "forecasts": forecasts}}
		var t0 := Time.get_ticks_usec()
		horde.present(state, {}, false, false, "high", Vector3(35, 25, 35))
		var dt := Time.get_ticks_usec() - t0
		if t >= 20:
			samples.append(dt)
	samples.sort()
	var total := 0
	for sample in samples:
		total += sample
	print("BENCH present 1000 enemies | ", label, " | mean ", total / samples.size(), " us | p50 ",
		samples[samples.size() / 2], " us | p95 ", samples[int(samples.size() * 0.95)], " us")
	horde.free()

func _run():
	var rounds := 3
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("rounds="):
			rounds = int(arg.trim_prefix("rounds="))
	for round in rounds:
		_scenario("still", false, false, false)
		_scenario("half moving", true, false, false)
		_scenario("moving focus", true, true, false)
		_scenario("fight", true, false, true)
	print("PASS density present bench (indicative timings)")
	quit(0)
