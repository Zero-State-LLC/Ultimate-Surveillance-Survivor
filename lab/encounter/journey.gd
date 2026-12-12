extends RefCounted
## Real accepted input, including all three side jobs and both bosses.
const CARDS := [[40,"21","Residential Wedge"],[920,"22","Transit Cut"],[1780,"24","Service Seam"],
	[3000,"23","Civic Plaza"],[7724,"25","Grid Junction"],[9342,"26","Authority Court"],
	[11640,"27","Phoenix Steps"]]
const WINDOW := 24
var tour := preload("res://tour.gd").new()
var appeal := preload("res://appeal.gd").new()

func last_tick() -> int:
	return CARDS.back()[0]+WINDOW-1

func index(tick: int) -> int:
	for i in CARDS.size():
		if tick>=CARDS[i][0] and tick<CARDS[i][0]+WINDOW:
			return i
	return -1

func advance(route) -> bool:
	if route.clock()<8460:
		return tour.advance(route)
	if "moderate" not in route.state.gates:
		return appeal.advance(route)
	var p: Dictionary = route.state.player
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
	if absi(p.z)>18:
		cmd.moveZ = -signi(p.z)*127
	elif p.x<192*256-20:
		cmd.moveX = 127
	return route.move(cmd)
