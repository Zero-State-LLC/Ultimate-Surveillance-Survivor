extends SceneTree
const Course := preload("res://route.gd")


func _initialize():
	var last := ""
	for trial in 3:
		var digest := run_tape()
		if not digest or (trial and digest != last):
			print("FAIL network tape ", trial)
			quit(1)
			return
		print("Network ", trial, " ", digest)
		last = digest
	print("PASS network")
	quit()


func run_tape() -> String:
	var course := Course.new()
	if not course.begin("20261212", true) or course.state.nodes.totalCameras != 14:
		return ""
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	var deliveries := 0
	var spikes := 0
	for t in range(1, 611):
		var input := {"moveX":-127 if t <= 107 else 0, "moveZ":-127 if t > 107 and t <= 294 else 0,
			"interact":t in [295,319,343] or (t >= 344 and t <= 403), "targetCycle":t in [295,319,343],
			"dodge":false, "choiceId":null}
		if not course.move(input):
			print("FAIL command ",t)
			return ""
		for event in course.events:
			if event.eventType == "alertDelivered":
				deliveries += 1
			if event.eventType == "tamperSpike":
				spikes += 1
		var c: Dictionary = course.state.contact.cameras[0]
		if t in [295,319,343] and (c.integrity != 2 - (t-295)/24 or c.integrity != course.state.nodes.nodes[0].integrity):
			print("FAIL integrity ",t)
			return ""
		if t >= 343 and (c.alive or c.contact or spikes != 1 or not c.field.is_empty()):
			return ""
		if t == 610 and (not deliveries or course.state.contact.recoveryFloor != 50):
			return ""
		hash_context.update(JSON.stringify([course.state,course.events]).to_utf8_buffer())
	return hash_context.finish().hex_encode()
