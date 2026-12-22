extends SceneTree
## A11–13. Neither older run may admit a Civic recipe or vice versa.
func _initialize():
	var route = load("res://route.gd").new()
	if route.get_method_argument_count("operation") < 6:
		print("FAIL missing Civic route")
		quit(1)
		return
	for mode in ["quick","standard","daily"]:
		if not route.operation(mode,"0","chorus","normal",false,true):
			quit(2)
			return
		var civic: Dictionary = route.state.identity
		var recipe: Dictionary = route.world.recipe
		if civic.rulesetVersion!="uss-rules-003" or civic.arenaVersion!="uss-civic-seam-002":
			quit(3)
			return
		for density in [false,true]:
			if not route.operation(mode,"0","chorus","normal",density):
				quit(4)
				return
			var old: Dictionary = route.state.identity
			if route.kernel.reset(old,recipe,true,true,true,true,true,true,true).ok or route.kernel.reset(civic,route.world.recipe,true,true,true,true,true,true,true).ok:
				quit(5)
				return
	if route.operation("daily","0","chorus","assist",false,true) or route.operation("standard","0","chorus","normal",true,true):
		quit(6)
		return
	print("PASS civic identity")
	quit()
