extends SceneTree
## Raw command replay, without native rendering. Include every measured district.
func _initialize():
	var review = load("res://journey.gd")
	if not review:
		quit(1)
		return
	var plan = review.new()
	var route := preload("res://route.gd").new()
	var frames := {}
	if not route.moderate("20261212","chorus","assist"):
		quit(1)
		return
	while route.clock()<plan.last_tick():
		if not plan.advance(route):
			print("FAIL command ",route.clock())
			quit(1)
			return
		var key: int = plan.index(route.clock())
		if key >= 0:
			var surface: String = route.state.player.surface
			if surface != plan.CARDS[key][1]:
				print("FAIL surface ",surface," at ",route.clock())
				quit(1)
				return
			frames[surface] = frames.get(surface,0)+1
	if frames.size()!=7 or frames.values().min()!=plan.WINDOW or frames.values().max()!=plan.WINDOW:
		print("FAIL windows ",frames)
		quit(1)
		return
	print("PASS seven districts ",route.clock()," ",route.kernel.digest())
	quit()
