extends SceneTree
## U-16 / A02 A05 A14. Check projected guidance on the native review tape.
## Geometry can detect occlusion but cannot establish human readability.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
var route := preload("res://route.gd").new()
var marks := preload("res://signals.gd").new()
var camera := Camera3D.new()
var failed := false

func _initialize():
	call_deferred("_test")

func check(ok: bool, reason: String):
	if not ok:
		print("FAIL ",reason)
		failed = true

func _test():
	root.add_child(camera)
	root.add_child(marks)
	camera.fov = 43
	marks.enlarged = true
	check(route.workshop("20261212","chorus","assist"),"Workshop start")
	for tick in range(1,21):
		route.move({"moveX":0,"moveZ":0,"dodge":false,"interact":false,
			"targetCycle":tick==1,"choiceId":null})
		if tick not in [8,20]:
			continue
		var frame := route.state
		var p: Dictionary = frame.player
		var origin := Vector3(p.x,p.y,p.z)/256.0
		camera.position = origin+SHIPPED_VIEW
		camera.look_at(origin)
		marks.present(frame,[],false,false)
		var guide: Dictionary = marks.nearest_guide(camera)
		check(guide.get("caption") == "RELAY 73   10 m","nearest active relay")
		if not guide:
			break
		var bounds: Rect2 = guide.bounds
		check(Rect2(0,259,1920,549).encloses(bounds),"guidance behind HUD")
		check(bounds.encloses(Rect2(guide.pin-Vector2(21,21),Vector2(42,42))),"arrow clipped")
		check(guide.direction.x > 0 and guide.direction.y > 0,"wrong relay bearing")
		# Pixel extents from matched cards 1020/1220 at design resolution.
		check(not bounds.intersects(Rect2(855,446,522,362)),"courier, warning or attacker covered")
		check(not bounds.intersects(Rect2(1328,623,418,156)),"hostile labels covered")
	check(route.begin("20261212",true),"network start")
	var frame := route.state
	var relay: Dictionary = frame.nodes.nodes.filter(func(n): return n.id=="73")[0]
	frame.nodes.nodes = [relay]
	relay.surface = frame.player.surface
	# A node under the enlarged footer still needs a direction indicator.
	var ground := Plane(Vector3.UP,0)
	var pixel := Vector2(1000,850)
	var hidden: Vector3 = ground.intersects_ray(camera.project_ray_origin(pixel),camera.project_ray_normal(pixel))
	relay.merge({"x":roundi(hidden.x*256),"y":0,"z":roundi(hidden.z*256)},true)
	marks.present(frame,[],false,false)
	check(not marks.nearest_guide(camera).is_empty(),"hidden network relay lacks direction")
	marks.enlarged = false
	check(marks.nearest_guide(camera).is_empty(),"visible standard relay duplicated")
	marks.enlarged = true
	relay.merge({"x":frame.player.x,"y":frame.player.y,"z":frame.player.z},true)
	frame.nodes.targetId = relay.id
	marks.present(frame,[],false,false)
	var selected: Dictionary = marks.marker(camera,relay)
	check(selected.has("bounds") and not selected.bounds.intersects(Rect2(892,423,136,174)),
		"selected relay covers the player")
	check(route.contracts("20261212","chorus","assist"),"contracts start")
	marks.present(route.state,[],false,false)
	check(marks.nearest_guide(camera).is_empty(),"network competes with objective")
	var overlay := preload("res://overlay.gd").new()
	overlay.enlarged = true
	overlay.set_view(route.state,"",false,false,false)
	var goal: Dictionary = overlay.contract_goal()
	var badge := overlay.large_guide(camera,route.state,Vector3(goal.x,goal.y,goal.z)/256.0,"CACHE")
	check(badge.caption.begins_with("CACHE "),"contract caption missing")
	check(Rect2(0,313,1920,441).encloses(badge.bounds),"objective behind HUD")
	overlay.free()
	if not failed:
		print("PASS guidance spacing")
	quit(int(failed))
