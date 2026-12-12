extends SceneTree
const Course := preload("res://route.gd")


func _initialize():
	var course := Course.new()
	if not course.begin("20261212", true):
		quit(1)
		return
	var failed := false
	for t in range(1,66):
		course.move({"moveX":0,"moveZ":0,"interact":true,"targetCycle":t==1,"dodge":false,"choiceId":null})
	if course.state.pulse.targetId != "126" or course.state.pulse.enemies[1].hp != 11:
		print("FAIL unmatched interaction steals cycle or launch")
		failed = true
	course.begin("20261212", true)
	for t in range(1,123):
		course.move({"moveX":127,"moveZ":95,"interact":t==122,"targetCycle":t==122,"dodge":false,"choiceId":null})
	if course.state.nodes.ready != 145 or course.state.nodes.nodes[2].integrity != 4:
		print("FAIL shared shot deadline ",course.state.nodes.ready," ",course.state.pulse.ready)
		failed = true
	if not failed:
		print("PASS intent")
	quit(int(failed))
