extends "launch.gd"
## A05 A12 A15. Drive both Plaza cars from the Standard route.
func check() -> bool:
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	var controller=load("res://civic_trace.gd").new()
	var path:Array=controller.PATH.duplicate(true)
	var pair:=[]
	var spare_seen:=false
	while game.course.clock()<3060 and not game.course.complete():
		var t:int=game.course.clock()
		game._advance(controller.next_command(game.course.state,path))
		if t%40==0 or t>=3057:game._show_state()
		if t>=1200 and t<=3020:
			for other in game.get_children():
				if other.has_method("park") and not other.visible and not game.vendors.values().has(other):
					if game.vendors.values().has(other) or other.last_tick!=-1:return false
					spare_seen=true
	if not spare_seen:
		print("FAIL no off-duty second car")
		return false
	if not game.vendors.has("145") or not game.vendors.has("153"):return false
	for id in ["145","153"]:
		var model=game.vendors[id]
		if not model.visible or model.last_tick!=3060:return false
		pair.append(model)
	if pair[0].position==pair[1].position or pair[0].cab==pair[1].cab:return false
	if pair[0].cab.get_child(0).mesh!=pair[1].cab.get_child(0).mesh:
		print("FAIL duplicate immutable cab surfaces")
		return false
	# The mechanism follows a live warning. Cancellation removes the
	# extra rake even when an idle recovery pose remains.
	var stamp=pair[0].cab.get_node_or_null("ChargeGrille")
	if not stamp:
		print("FAIL unmarked grille")
		return false
	var order:={"tick":3061,"pulse":{"forecasts":[{"sourceId":"145","x":128,"z":0,"originX":0,"originZ":0,"hitTick":3101}]}}
	pair[0].present(order,{"id":"145"},true)
	if not stamp.visible or pair[0].boots[0].position.y!=0:return false
	order.pulse.forecasts.clear()
	order.tick=3062
	pair[0].present(order,{"id":"145"},true)
	if stamp.visible:return false
	var fixed:Transform3D=pair[1].boots[0].transform
	pair[0].park()
	if not pair[1].visible or pair[1].boots[0].transform!=fixed:return false
	if not game.reset() or not game.vendors.is_empty():return false
	for actor in pair:
		if not is_instance_valid(actor) or actor.visible or actor.last_tick!=-1 or actor.travel:return false
	for i in 4:
		if not game.reset():return false
		if game.get_children().filter(func(n):return n.has_method("park")).size()!=2:return false
	return true

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok:=check()
	print("PASS R6 fleet" if ok else "FAIL R6 fleet")
	await game.silence()
	quit(0 if ok else 1)
