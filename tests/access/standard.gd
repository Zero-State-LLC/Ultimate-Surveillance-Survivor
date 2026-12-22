extends SceneTree
## U-16 / A02 A03 A05 A14. Replay the standard Contracts review cards.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
var route := preload("res://route.gd").new()
var overlay := preload("res://overlay.gd").new()
var camera := Camera3D.new()
var failed := false

func _initialize():
	call_deferred("_test")

func check(ok: bool, reason: String):
	if not ok:
		print("FAIL ",reason)
		failed = true

func _card(title: String, bearing: Vector2, blocked: Rect2):
	var p: Dictionary = route.state.player
	var origin := Vector3(p.x,p.y,p.z)/256.0
	camera.position = origin+SHIPPED_VIEW
	camera.look_at(origin)
	overlay.set_view(route.state,"",false,false,false)
	var goal: Dictionary = overlay.contract_goal()
	check(goal.kind.to_upper()==title,"wrong destination")
	var point := Vector3(goal.x,goal.y,goal.z)/256.0
	var guide := overlay.standard_guide(camera,route.state,point,title)
	check(guide.bounds.encloses(Rect2(guide.pin-Vector2(20,20),Vector2(40,40))),title+" arrow clipped")
	check(guide.caption.begins_with(title+" "),title+" missing")
	check(guide.direction.dot(bearing.normalized())>0.99,title+" bearing")
	check(Rect2(0,154,1920,844).encloses(guide.bounds),title+" behind HUD")
	check(not guide.bounds.intersects(blocked),title+" obscured")

func _test():
	root.add_child(camera)
	camera.fov = 43
	check(route.contracts("20261212","chorus","assist"),"Contracts start")
	overlay.layout = route.world.recipe
	# Pixel extents from review 49037733860, scaled to design resolution.
	_card("CACHE",Vector2(355,150),Rect2(1260,594,164,45))
	for tick in range(1,181):
		check(route.move({"moveX":127 if tick<=106 else 0,"moveZ":0,"dodge":false,
			"interact":false,"targetCycle":false,"choiceId":null},"accept" if tick==1 else ""),"Contracts move")
	_card("RAMP",Vector2(-176,300),Rect2(720,688,208,106))
	overlay.free()
	if not failed:
		print("PASS standard guidance")
	quit(int(failed))
