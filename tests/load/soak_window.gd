extends SceneTree
## Focused return-route HUD regression. Run with the headless pack and reject any engine errors.
const Departure := preload("res://departure.gd")


func _initialize():
	call_deferred("_run")


func _run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.home.hide()
	game._open_picker("contracts")
	game._selection.kit = game.KITS.find("chorus")
	game._selection.difficulty = 0
	game.choosing = false
	game._launch()
	var driver := Departure.new()
	var ticks := 0
	var route = game.course
	while not route.complete() and route.clock() < 14034:
		if not driver.advance(route,"serviceGate"):
			break
		var tick: int = route.clock()
		if (tick > 11943 and tick <= 12243) or (tick > 12840 and tick <= 13140):
			game._show_state()
			ticks += 1
			await process_frame
	await game.silence()
	var ok: bool = ticks == 600 and route.kernel.digest() == "441e0a2e3b6e20bc41a8974ec35ec2efce6c382707b08039398bb000be48fa83"
	print("PASS return route" if ok else "FAIL return route")
	quit(0 if ok else 1)
