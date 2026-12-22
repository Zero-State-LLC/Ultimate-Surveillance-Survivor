extends SceneTree
var game
var errors := 0

func press(key: int):
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	game._input(event)

func check(ok: bool, reason: String):
	if not ok:
		print("FAIL ",reason)
		errors += 1

func _initialize():
	call_deferred("_run")

func _run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game._title()
	press(KEY_C)
	if not game.get("content") or not game.content.visible:
		print("FAIL title missing Content")
		await game.silence()
		quit(1)
		return
	var page = game.content
	var kit = load("res://sdk_kit.gd")
	for kind in ["harbor","player","enemy","boss"]:
		var path: String = "user://"+kind+".usskit"
		check(kit.pack(kit.template(kind),path).ok,"pack "+kind)
		page.inspect_file(path)
		check(page.pending.ok,"preview "+kind)
		press(KEY_ENTER)
		press(KEY_ENTER)
		check(page.db.selection().slots.size()==["harbor","player","enemy","boss"].find(kind)+1,"enable "+kind)
	page.tab_to(0)
	press(KEY_ENTER)
	check(game.choosing and not game._selection.eligible,"custom picker")
	check(not "Civic Plaza" in game.Info.practice_mode(game._selection),"custom shortcut name")
	press(KEY_K)
	press(KEY_ESCAPE)
	check(not DirAccess.dir_exists_absolute("user://ultimate-v3"),"custom settings isolation")
	press(KEY_TAB)
	check(game._selection.mode=="standard","cycle")
	press(KEY_TAB)
	check(game._selection.mode=="quick","no Daily")
	press(KEY_ENTER)
	game._physics_process(0)
	check(game.course.state.identity.arenaVersion=="uss-kit-city-001" and game.content.db.in_use,"custom operation")
	game._advance({"moveX":127,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null})
	press(KEY_R)
	game._physics_process(0)
	check(game.course.clock()==0 and game.content.db.data.history.size()==1,"retry")
	game._title()
	check(not game.content.db.in_use and not game.custom and game.course.state.identity.arenaVersion=="uss-civic-seam-001","back to base")
	check(not DirAccess.dir_exists_absolute("user://ultimate-v3"),"official untouched")
	var pad := InputEventJoypadButton.new()
	pad.pressed=true
	pad.button_index=JOY_BUTTON_X
	game.enlarged = true
	game._input(pad)
	check(page.visible and page.large,"physical control binding, synthetic event")
	page.tab_to(3)
	press(KEY_ENTER)
	press(KEY_SPACE)
	check(game.replay_banner.visible and "Paused" in game.replay_banner.text,"pause redraw")
	press(KEY_SPACE)
	check(game.info.visible and not game.replay_banner.visible,"enlarged replay restores fields")
	game._physics_process(0)
	check("verified" in game.replay_banner.text,"verified visible")
	check(game.custom_run.verified and not game.custom_run.watching,"playback")
	press(KEY_HOME)
	check(game.home.visible,"back home")
	await game.silence()
	game.queue_free()
	await process_frame
	if not errors:
		print("PASS SDK title install launch retry replay base")
	quit(int(errors>0))
