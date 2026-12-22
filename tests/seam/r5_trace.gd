extends "launch.gd"
## R5-Trace. One prepared model, first lease on a real car and a cleared retry.
func check() -> bool:
	if not game.home.visible or not game.civic_rules:return false
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	if not is_instance_valid(game._spare_car) or not game._spare_car.is_inside_tree():
		print("FAIL no prepared car")
		return false
	if game._staged_principals.size()!=2:return false
	for boss in game._staged_principals.values():
		if boss.visible or game.vendors.values().has(boss):return false
	var standby = game._spare_car
	if standby==null or standby.visible or game.vendors.values().has(standby):return false
	var old_id: String=""
	for i in 970:
		var t: int=game.course.clock()
		var command:={"moveX":127 if t<106 else 0,"moveZ":127 if t>=346 else 0,"dodge":false,"interact":false,"choiceId":null,"targetCycle":false}
		if game.course.state.build.pending:command.choiceId="ghostStep"
		game._advance(command)
		if t>=910:
			game._show_state()
			for e in game.course.state.pulse.enemies:
				if e.kind=="cableCarCorrelator":
					old_id=e.id
					if game.vendors[e.id]!=standby or not standby.visible:return false
	if not old_id or not game.reset():return false
	var next=game._spare_car
	return next==standby and next.is_inside_tree() and not next.visible and next.last_tick==-1 and game.vendors.is_empty()

func _run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok := check()
	print("PASS R5 car lease" if ok else "FAIL R5 car lease")
	await game.silence()
	quit(0 if ok else 1)
