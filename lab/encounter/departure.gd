extends RefCounted
## One accepted-input journey per instance. Follow the Court tape, then choose an exit.
var journey := preload("res://journey.gd").new()


func advance(route, kind: String) -> bool:
	if kind not in ["phoenixSteps","serviceGate","transitExit"] or route.complete():
		return false
	if "moderate" not in route.state.gates or kind == "phoenixSteps":
		return journey.advance(route)
	# Return west to Civic Plaza, cross to Service Seam and turn toward the chosen pad.
	var tick: int = route.clock()+1
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
	if tick <= 12742:
		cmd.moveX = -127
	elif tick <= 13595:
		cmd.moveZ = 127
	elif kind == "serviceGate" and tick <= 13700:
		cmd.moveX = 127
	elif kind == "transitExit" and tick <= 14342:
		cmd.moveX = -127
	return route.move(cmd)

func turn_back(route) -> bool:
	if route.clock()>=11970 and route.clock()<12030:
		return route.move({"moveX":-127,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null})
	return advance(route,"phoenixSteps")

# Step just over a metre once the first line locks onto the centre.
func sidestep(route) -> bool:
	if route.clock()>=12031:
		return route.move({"moveX":-127 if route.clock()<12046 else 0,"moveZ":0,
			"dodge":false,"interact":false,"targetCycle":false,"choiceId":null})
	return advance(route,"phoenixSteps")
