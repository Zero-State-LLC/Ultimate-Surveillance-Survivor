extends SceneTree
## U-09. Exercise choice authority independently of checkpoint timing and input.
const Choices := preload("res://choices.gd")
var failed := false


func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)


func _initialize():
	for test in [paths, milestones, rewards, labels]:
		check(test.call() == true, "incomplete case " + str(test.get_method()))
	print("U-09 choices ", "FAIL" if failed else "PASS")
	quit(int(failed))


func paths():
	var choices := Choices.new()
	var paths_by_branch := {
		"signalJammer":["deadAir", "shortMemory"],
		"ricochetPulse":["longWire", "closedCircuit"],
		"ghostStep":["longFade", "slipstream"]
	}
	for branch in paths_by_branch:
		for path in paths_by_branch[branch]:
			choices.reset("0", "standard")
			check(not choices.offer("specialization"), "branch required")
			check(choices.offer("branch"), "branch opens")
			var pending := choices.snapshot()
			check(pending.options == paths_by_branch.keys() and pending.pending == "branch", "branch menu")
			check(not choices.pick("") and not choices.pick(path), "cancel and premature specialization")
			check(not choices.offer("optional") and choices.snapshot() == pending, "cannot replace offer")
			pending.options.clear()
			check(choices.pick(branch), "detached projection")
			check(not choices.offer("branch") and choices.offer("specialization"), "one branch")
			check(choices.snapshot().options == paths_by_branch[branch], "only matching paths")
			check(choices.pick(path) and not choices.pick(path), "one pick")
			var result := choices.snapshot()
			check(result.pending == "" and result.options == [], "resolved offer closes")
			check(result.branch == branch and result.specialization == path, "build committed")
			check(not choices.offer("specialization"), "cannot respecialize")
	return true


func specialize(choices, seed: String, mode: String):
	choices.reset(seed, mode)
	check(not choices.offer("perk"), "wait for specialization")
	check(choices.offer("branch") and choices.pick("signalJammer"), "choose Jammer")
	check(choices.offer("specialization") and choices.pick("deadAir"), "choose Dead Air")


func milestones():
	var choices := Choices.new()
	# Candidate 001 Python reference, domain 2. Remove indices 1,1,3 then 2,3,1
	# from the remaining gameplay-v3 pool, rebuilding after the first pick.
	for mode in ["quick", "standard", "daily"]:
		specialize(choices, "0", mode)
		if not choices.offer("perk"):
			return false
		var pending := choices.snapshot()
		check(pending.options == ["quickRecovery", "fieldDiscipline", "tacticalReserve"], "seed 0")
		check(not choices.pick("vitality") and not choices.pick(""), "only offered perks")
		check(not choices.offer("perk") and choices.snapshot() == pending, "cannot reroll")
		check(choices.pick("quickRecovery"), "accept first perk")
		if mode != "quick":
			check(choices.offer("perk"), "second checkpoint")
			check(choices.snapshot().options == ["kineticCadence", "tacticalReserve", "fieldDiscipline"], "second draw")
			check(choices.pick("kineticCadence"), "accept second perk")
		check(not choices.offer("perk"), "milestone limit")
	specialize(choices, "20261212", "daily")
	check(choices.offer("perk"), "retry")
	check(choices.snapshot().options == ["tacticalReserve", "breachGuard", "vitality"], "new seed")
	return true


func rewards():
	var choices := Choices.new()
	for mode in ["quick", "standard", "daily"]:
		var limit := 3 if mode == "quick" else 4
		specialize(choices, "18446744073709551615", mode)
		if not choices.offer("optional"):
			return false
		check(choices.snapshot().options == ["heal", "quickRecovery"], "optional has one seeded perk")
		check(choices.pick("heal") and choices.snapshot().perks == [], "heal spends no perk slot")
		var picked := []
		for i in limit:
			check(choices.offer("optional"), "optional checkpoint")
			var options: Array = choices.snapshot().options
			check(options.size() == 2 and options.front() == "heal", "heal or perk")
			check(options.back() not in picked and choices.pick(options.back()), "unique optional perk")
			picked.append(options.back())
		var capped := choices.snapshot()
		check(capped.perks == picked and not choices.offer("perk"), "total perk cap")
		check(choices.offer("optional") and choices.snapshot().options == ["heal"], "heal only")
		check(choices.pick("heal") and choices.snapshot() == capped, "no RNG draw after cap")
	return true


func labels():
	for id in ["signalJammer", "ricochetPulse", "ghostStep", "deadAir", "shortMemory",
			"longWire", "closedCircuit", "longFade", "slipstream", "vitality", "quickRecovery",
			"fieldDiscipline", "kineticCadence", "breachGuard", "tacticalReserve", "heal"]:
		check(Choices.title(id) != "" and Choices.description(id) != "", "effect for " + id)
	check(Choices.title("closedCircuit") == "Closed Circuit", "preserve established names")
	check(Choices.description("vitality") == "+20 max HP. Heal 20 HP now.", "immediate effect")
	check(Choices.title("unknown") == "" and Choices.description("") == "", "no invented effect")
	return true
