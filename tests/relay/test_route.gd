extends SceneTree
## Exercise the comparison-free, non-ranking five-stop traversal trial.
func _initialize():
	var script := "res://route.gd"
	if not ResourceLoader.exists(script):
		print("FAIL missing relay route")
		quit(1)
		return
	var c = load(script).new()
	if not c.begin("20261212") or c.reached != 0 or c.clock() != 0:
		print("FAIL reset")
		quit(2)
		return
	for i in 60:
		c.move(Vector2i.ZERO,false)
	if c.clock() != 0 or c.state.tick != 0:
		print("FAIL clock started without input")
		quit(3)
		return
	var ramp := false
	var original: String = c.kernel.digest()
	for axis in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.RIGHT]:
		var index: int = c.reached
		for i in 1200:
			c.move(axis * 127,i == 1)
			if c.state.player.surface == "31" and c.state.player.y > 0 and c.state.player.y < 512:
				ramp = true
			if c.complete() or (c.reached > index and c.distance_to_mark(index) < 0.11):
				break
		if c.reached != index + 1:
			print("FAIL stop ",index," ",c.state.player)
			quit(4)
			return
	var end := [c.kernel.digest(),c.clock(),c.splits.duplicate()]
	c.move(Vector2i.UP * 127, true)
	if not ramp or not c.complete() or c.reached != 5 or c.splits.size() != 5 or end != [c.kernel.digest(),c.clock(),c.splits]:
		print("FAIL completion")
		quit(5)
		return
	if not c.begin("20261212") or c.kernel.digest() != original or c.reached != 0 or c.clock() != 0 or c.complete():
		print("FAIL retry")
		quit(6)
		return
	print("PASS relay ", end)
	quit(0)
