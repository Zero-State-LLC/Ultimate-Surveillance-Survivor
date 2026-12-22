extends RefCounted
## #24 U-15 A03/A04/A14. Pass north of the east mount in Residential Wedge.
const STOPS := {550:1700,574:1701,594:1702}
var frames := []

func record(game,folder: String) -> bool:
	frames.clear()
	game.network = true
	game.contracts = false
	game.workshop = false
	game.patrol = false
	game.enlarged = false
	game.reduced = false
	if not game.reset():
		return false
	var route = game.course
	var view: Viewport = game.get_viewport()
	var prefix := "cover-high" if game.quality == "high" else "cover"
	var offset := 10 if game.quality == "high" else 0
	var index := 0
	var headless := DisplayServer.get_name() == "headless"
	var draw: Signal = game.get_tree().process_frame if headless else RenderingServer.frame_post_draw
	for tick in range(1,595):
		# Reach the lane behind the mount before turning east.
		var axis := Vector2i.UP if tick <= 225 else Vector2i.RIGHT
		var before: Dictionary = route.state
		if not route.move({"moveX":axis.x*127,"moveZ":axis.y*127,"dodge":false,
				"interact":false,"targetCycle":false,"choiceId":null}) or route.clock()!=tick:
			return false
		game._review_feedback(before)
		if tick < 538:
			continue
		var scene: Dictionary = game._show_state()
		await draw
		if tick < 550:
			continue
		var p: Dictionary = route.state.player
		if scene.district!="Residential Wedge" or scene.atmosphere!="clear" or scene.time_of_day!="dusk" or p.facingX!=127 or p.facingZ!=0:
			return false
		# Encounter view v2 (45 degrees) cuts the mount from tick 551; it was 558 at 58.
		if scene.cutaways != int(tick>=551 and tick<591):
			return false
		frames.append({"tick":tick,"cutaways":scene.cutaways,"player_q8":Vector3i(p.x,p.y,p.z),
			"camera":view.get_camera_3d().global_position})
		if headless or (tick-550)%4:
			continue
		var image := view.get_texture().get_image()
		if image.save_jpg(folder.path_join("%s-%02d.jpg" % [prefix,index]),0.92)!=OK:
			return false
		index += 1
		if tick in STOPS and image.save_png(folder.path_join("stop-%04d.png" % (STOPS[tick]+offset)))!=OK:
			return false
	return true
