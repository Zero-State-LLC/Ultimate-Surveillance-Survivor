extends SceneTree
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
func _initialize():
	run.call_deferred()

func run():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 43
	var route := preload("res://route.gd").new()
	var tape := preload("res://departure.gd").new()
	if not tape.has_method("sidestep") or not route.extraction("20261212","chorus","assist"):
		quit(1)
		return
	var witness := preload("res://ghost_review.gd").new()
	witness.begin(route)
	var hp := 0
	var warned := false
	while not route.complete() and route.clock()<12200:
		if not tape.sidestep(route):
			quit(1)
			return
		if route.clock()>=11900:
			const Overlay = preload("res://overlay.gd")
			var origin: Vector3 = Overlay._point(route.state.player)
			camera.position = origin+SHIPPED_VIEW
			camera.look_at(origin)
			var tags: Dictionary = Overlay.standard_tags(camera,route.state)
			var plates := [Overlay.TOP_RIGHT_HUD,Overlay.STANDARD_CAPTION]
			if route.clock()==12031:
				var inbound: Dictionary = Overlay.standard_guide(camera,route.state,Overlay._point(route.state.director.pending),"INBOUND",true)
				if inbound.bounds.end.y>928:
					print("FAIL inbound overlaps perks")
					quit(1)
					return
			for e in route.state.pulse.enemies:
				if e.kind!="sutroSignalWitch" or e.hp<=0:
					continue
				var foot: Vector2 = camera.unproject_position(Overlay._point(e))
				if Rect2(0,0,1920,1080).has_point(foot):
					for zone in plates:
						if tags[e.id].grow(4).intersects(zone):
							print("FAIL Witch label hidden at ",route.clock(),foot,tags[e.id])
							quit(1)
							return
					plates.append(tags[e.id])
		if route.state.extraction.hold==1:
			hp = route.state.pulse.hp
		if hp and route.events.any(func(event): return event.eventType=="warning" and event.payload.kind=="sutroSignalWitch"):
			warned = true
	if not warned or route.state.pulse.hp!=hp or route.state.terminal!="extracted" or route.clock()!=12164:
		print("Missed ",route.clock()," ",hp," ",route.state.pulse.hp)
		quit(1)
		return
	var trail := witness.finish(route)
	if trail.size()!=12165 or trail[-1]!=Vector3(route.state.player.x,route.state.player.y,route.state.player.z)/256.0:
		quit(1)
		return
	print("PASS sidestep ",hp," ",route.kernel.digest())
	quit()
