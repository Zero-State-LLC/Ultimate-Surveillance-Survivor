extends SceneTree
## U-09 A06. One input tape across all six workshop specializations.
const Course := preload("res://route.gd")
const PATHS := {
	"signalJammer": ["deadAir", "shortMemory"],
	"ricochetPulse": ["longWire", "closedCircuit"],
	"ghostStep": ["longFade", "slipstream"],
}
const OFFERS := [
	["tacticalReserve", "breachGuard", "vitality"],
	["breachGuard", "quickRecovery", "fieldDiscipline"],
]
# Inclusive end tick, movement axes, interact, dodge. Suppress the relay,
# then the west Camera. Dodge out as its field returns and head east.
const TAPE := [
	[112, 1, 1, true, false], [139, 1, 0, true, false], [172, 0, 0, true, false],
	[472, -1, -1, true, false], [525, 0, -1, true, false], [559, 0, 0, true, false],
	[677, 0, 1, false, false], [678, 0, 1, false, true],
	[938, 1, -1, true, false], [1192, 1, 0, true, false], [1225, 0, 0, true, false],
]


func _initialize():
	var proof := []
	for branch in PATHS:
		for spec in PATHS[branch]:
			var route := Course.new()
			var error := trial(route, branch, spec)
			if error:
				print("FAIL six ", spec, " tick ", route.state.get("tick", 0), " ", error)
				quit(1)
				return
			proof.append(route.kernel.digest())
	print("PASS six ", JSON.stringify(proof).sha256_text())
	quit()


func trial(route: Course, branch: String, spec: String) -> String:
	if not route.workshop("20261212", "chorus", "assist"):
		return "workshop"
	var kinds := ["branch", "specialization", "perk", "perk"]
	var offers := [PATHS.keys(), PATHS[branch]] + OFFERS
	var picks := [branch, spec, "vitality", "quickRecovery"]
	var count := 0
	var observed := false
	for leg in TAPE:
		var command := {"moveX":127*leg[1], "moveZ":127*leg[2], "interact":leg[3],
			"dodge":leg[4], "targetCycle":false, "choiceId":null}
		while route.clock() < leg[0]:
			var before := route.state
			if not route.move(command) or route.clock() != before.tick + 1:
				return "movement"
			var build: Dictionary = route.state.build
			if build.specialization == spec and not observed:
				observed = effect(route, before, spec)
			if not build.pending:
				continue
			if count >= 4 or build.pending != kinds[count] or build.options != offers[count]:
				return "unexpected offer " + str(build.options)
			var tick := route.clock()
			var pick := {"moveX":0, "moveZ":0, "interact":false, "dodge":false,
				"targetCycle":false, "choiceId":picks[count]}
			var hp: int = route.state.pulse.hp
			if not route.move(pick) or route.clock() != tick or route.state.build.pending:
				return "choice " + picks[count]
			if count == 2 and (route.state.pulse.maxHp != 120 or route.state.pulse.hp != hp + 20):
				return "vitality"
			count += 1
	var result: Dictionary = route.state.build
	if count != 4 or result.branch != branch or result.specialization != spec \
			or result.perks != ["vitality", "quickRecovery"] or result.milestones != 2:
		return "incomplete build"
	if not observed:
		return "missing specialization effect"
	if not route.move({"moveX":127, "moveZ":0, "interact":false, "dodge":true,
			"targetCycle":false, "choiceId":null}) or route.state.player.cooldownTicks != 63:
		return "quickRecovery"
	return ""


func effect(route: Course, before: Dictionary, spec: String) -> bool:
	var contact: Dictionary = route.state.contact
	if spec == "shortMemory":
		return contact.clearTicks == 31 and before.contact.exposure - contact.exposure == 4
	for event in route.events:
		var data: Dictionary = event.payload
		if spec == "deadAir" and event.eventType == "nodeSuppressed":
			return data.until == event.tick + 240
		if spec == "longFade" and event.eventType == "dodgeStarted":
			return contact.ghost.concealedUntil == event.tick + 48 \
				and contact.ghost.decoy.expiresTick == event.tick + 60
		if spec == "slipstream" and event.eventType == "slipstream":
			return route.state.player.cooldownTicks + event.tick - data.startedTick == 54
		if event.eventType != "damage" or data.get("kind") != "ricochetPulse" or data.amount != 5:
			continue
		for enemy in route.state.pulse.enemies:
			if spec == "closedCircuit" and enemy.id == data.originId and enemy.hp > 0:
				return true
			if spec == "longWire" and enemy.id == event.secondaryId:
				var distance := Vector2i(enemy.x - data.originX, enemy.z - data.originZ).length_squared()
				if distance > 1280 * 1280 and distance <= 2048 * 2048:
					return true
	return false
