extends RefCounted
## Accepted player inputs for native reviews. No snapshot edits or skipped ticks.
const LEGS := [[106,1,0],[346,0,0],[1199,0,1],[2053,1,0],[2906,0,-1],[3856,0,0],
	[3962,-1,0],[4068,1,0],[4921,0,1],[5027,-1,0],[5133,1,0],[5226,0,-1],
	[5986,0,-1],[6839,1,0],[6919,0,1],[7179,0,0],[7259,0,-1],[7366,1,0]]
const PICKS := ["signalJammer","tacticalReserve","deadAir","heal","fieldDiscipline","quickRecovery","vitality"]
var picks := 0

func advance(course, disrupt := false) -> bool:
	var tick: int = course.clock()+1
	var input := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
	if course.state.build.pending:
		if picks >= PICKS.size():
			return false
		input.choiceId = PICKS[picks]
		picks += 1
		return course.move(input)
	for leg in LEGS:
		if tick <= leg[0]:
			input.moveX = leg[1]*127
			input.moveZ = leg[2]*127
			break
	input.interact = (tick > 6839 and tick <= 7179) or (disrupt and course.state.get("daemon",{}).get("relayOpen",false))
	return course.move(input,"accept" if tick in [347,3963,5134] else "")
