extends SceneTree
const Route := preload("res://route.gd")
const KIT := ["civicPulse","chorus","afterimage","arcLoom"]

func _initialize():
	var trial := Route.new()
	if not trial.has_method("patrol"):
		print("FAIL no squad practice admission")
		quit(1)
		return
	var proof := []
	for kit in KIT:
		for difficulty in ["assist","normal","hard"]:
			if not trial.call("patrol","20261212",kit,difficulty):
				return fail("admission")
			var initial := trial.kernel.digest()
			if trial.state.pulse.loadout != kit or trial.state.pulse.enemies.is_empty():
				return fail("loadout and opening squad")
			if trial.call("patrol","20261212","invalid",difficulty) or initial != trial.kernel.digest():
				return fail("atomic rejection")
			var strikes := 0
			var tells := 0
			for tick in 360:
				if trial.complete():
					break
				if not trial.move({"moveX":0,"moveZ":0,"targetCycle":tick==0,
						"dodge":tick==35,"interact":false,"choiceId":null}):
					return fail("command")
				for e in trial.events:
					if e.eventType == "damage" and e.primaryId == trial.state.player.id and e.payload.kind == kit:
						strikes += 1
					if e.eventType == "warning":
						tells += 1
			if not strikes or not tells:
				return fail(kit+" "+difficulty+" missing impacts or telegraphs "+str([strikes,tells]))
			proof.append(trial.kernel.digest())
	if proof.size() != 12:
		return fail("grid")
	print("PASS patrol 12 ",JSON.stringify(proof).sha256_text())
	quit()

func fail(reason: String):
	print("FAIL ",reason)
	quit(1)
