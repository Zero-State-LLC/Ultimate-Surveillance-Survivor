extends SceneTree
const Route := preload("res://route.gd")

func frame(x := 0,z := 0, choice = null):
	return {"moveX":x,"moveZ":z,"dodge":false,"targetCycle":false,"interact":false,"choiceId":choice}

func run() -> bool:
	var route := Route.new()
	if not route.contracts("20261212","chorus","assist"):
		return false
	var before := route.kernel.digest()
	if route.move(frame(), "bogus") or route.kernel.digest() != before:
		return false
	if not route.move(frame(), "decline") or route.state.contracts.history.get("token") != "declined":
		return false
	for i in 400:
		var delta: int = route.state.contracts.target.x-route.state.player.x
		if not route.move(frame(127 if delta > 32 else 0)):
			return false
		if route.state.build.pending:
			break
	if route.state.build.pending != "branch" or route.state.contracts.cleared != ["cache"]:
		return false
	var frozen := route.kernel.digest()
	if route.move(frame(127)) or route.move(frame(0,0,"ghostStep"),"accept") or frozen != route.kernel.digest():
		return false
	var tick := route.clock()
	if not route.move(frame(0,0,"ghostStep")) or route.clock() != tick or not route.move(frame()):
		return false
	print("PASS contract route ",tick," ",route.kernel.digest())
	return true

func _initialize():
	quit(0 if run() else 1)
