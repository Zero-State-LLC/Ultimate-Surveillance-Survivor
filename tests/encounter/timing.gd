extends SceneTree
## Headless development probe, never a rendered frame budget or release benchmark.
const Course := preload("res://route.gd")


func _initialize():
	var course := Course.new()
	for trial in 13:
		var times := []
		var start := Time.get_ticks_usec()
		if not course.begin("20261212"):
			quit(1)
			return
		var startup := Time.get_ticks_usec() - start
		for tick in range(1, 216):
			var z := -127 if tick <= 56 else (127 if tick >= 87 and tick <= 142 else 0)
			var command := {"tick":tick, "moveX":0, "moveZ":z, "dodge":false,
				"targetCycle":false, "interact":false, "choiceId":null}
			start = Time.get_ticks_usec()
			var reply := course.kernel.step(command)
			times.append(Time.get_ticks_usec() - start)
			if not reply.ok or (tick == 215 and reply.snapshot.terminal != "clear"):
				quit(1)
				return
		print(JSON.stringify([trial,startup,times]))
	quit()
