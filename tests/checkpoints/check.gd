extends SceneTree
const Course := preload("res://route.gd")
const BASE := {"moveX":0,"moveZ":0,"interact":false,"dodge":false,"targetCycle":false,"choiceId":null}

func _initialize():
	var proof := []
	for branch in ["signalJammer","ricochetPulse","ghostStep"]:
		var route := Course.new()
		if not route.has_method("workshop") or not route.call("workshop","20261212","chorus","assist"):
			return fail("no workshop")
		var input := BASE.duplicate()
		input.targetCycle = true
		if not route.move(input):
			return fail("cannot start")
		for i in 1800:
			if route.state.build.pending:
				break
			if not route.move(BASE):
				return fail("first encounter")
		if route.state.build.pending != "branch" or route.state.build.options.size()!=3:
			return fail("missing offer")
		var next_ordinal := route.events.size()
		var before := route.kernel.digest()
		var tick := route.clock()
		if route.move(BASE):
			return fail("clock ran while deciding")
		input.choiceId = branch
		if route.move(input):
			return fail("accepted mixed command")
		input.targetCycle = false
		input.choiceId = "unknown"
		if route.move(input) or route.kernel.digest()!=before:
			return fail("non-atomic rejection")
		input.choiceId = branch
		if not route.move(input) or route.clock()!=tick or route.state.build.branch!=branch:
			return fail("choice")
		if route.events.size()!=1 or route.events[0].ordinal!=next_ordinal or route.events[0].insertionSeq!=next_ordinal:
			return fail("duplicate event key")
		if route.move(input) or not route.move(BASE) or route.clock()!=tick+1:
			return fail("resumption")
		proof.append(route.kernel.digest())
	print("PASS workshop ",JSON.stringify(proof).sha256_text())
	quit()

func fail(why: String):
	print("FAIL ",why)
	quit(1)
