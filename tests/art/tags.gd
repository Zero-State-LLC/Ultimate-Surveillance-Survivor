extends SceneTree
## #25 U-16 A03 A05 A14. Replay the moving camera around district card 1600.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, tick: int, reason: String):
	if not ok:
		print("FAIL ",tick," ",reason)
		failed = true

func run():
	var tape := preload("res://journey.gd").new()
	var route := preload("res://route.gd").new()
	var camera := Camera3D.new()
	var overlay := preload("res://overlay.gd").new()
	root.add_child(camera)
	root.add_child(overlay)
	camera.fov = 43
	if not route.moderate("20261212","chorus","assist"):
		quit(1)
		return
	var previous := {}
	while route.clock()<75:
		var before := route.state
		if not tape.advance(route):
			quit(1)
			return
		overlay.consume(route.events,before)
		var tick := route.clock()
		if tick<40:
			continue
		var frame := route.state
		var p: Dictionary = frame.player
		var origin := Vector3(p.x,p.y,p.z)/256.0
		camera.position = origin+SHIPPED_VIEW
		camera.look_at(origin)
		overlay.set_view(frame,"",false,false,false)
		var saved := frame.duplicate(true)
		var tags := overlay.standard_tags(camera,frame)
		check(tags.size()==2 and tags.has("125") and tags.has("126"),tick,"Drone or Vendor missing")
		# Courier and contact boxes sized for the 45 degree view: the courier
		# stands 65 px tall there against 49.6 px at the old 58 degree view.
		var protected: Array[Rect2] = [Rect2(887,434,146,179)]
		for enemy in frame.pulse.enemies:
			var foot := camera.unproject_position(Vector3(enemy.x,enemy.y,enemy.z)/256.0)
			protected.append(Rect2(foot-Vector2(62,103),Vector2(124,161)))
		var cache := overlay.contract_goal()
		cache.radius = 512
		var ring := overlay.forecast_polygon(camera,cache)
		var goal := Vector3(cache.x,cache.y,cache.z)/256.0
		var guide := overlay.standard_guide(camera,frame,goal,"CACHE")
		protected.append(guide.bounds)
		var warnings := overlay.warning_panels(camera,frame)
		check(warnings.size()==int(tick<49),tick,"Vendor warning")
		protected.append_array(warnings)
		for id in tags:
			var tag: Rect2 = tags[id]
			check(overlay.STANDARD_FIELD.encloses(tag) and tag.size==Vector2(162,43),tick,"full health plate")
			for zone in protected:
				check(not tag.grow(4).intersects(zone),tick,id+" obscures contact or cue")
			check(not Array(ring).any(func(point): return tag.grow(4).has_point(point)),tick,id+" covers Cache")
			if previous.has(id):
				check(tag.position.distance_to(previous[id].position)<10,tick,id+" jumped")
			protected.append(tag)
		var hits := overlay.hit_labels(camera)
		if tick==55:
			check(hits.size()==2,tick,"Chorus damage and echo missing")
		for hit in hits:
			for zone in protected:
				check(not hit.bounds.intersects(zone),tick,hit.text+" obscures contact or cue")
		previous = tags
		check(frame==saved,tick,"layout mutated snapshot")
	for pair in [[Vector2i.RIGHT,Vector2i.RIGHT],[Vector2i.RIGHT,Vector2i.DOWN],[Vector2i.ONE,Vector2i.ONE],[Vector2i.UP,Vector2i(1,-1)]]:
		overlay.clear_feedback()
		if not route.extraction("20261212","chorus","assist"):
			quit(1)
			return
		var last := {}
		while route.clock()<135:
			var axis: Vector2i = pair[int(route.clock()>=45)]
			var before := route.state
			if not route.move({"moveX":127*axis.x,"moveZ":127*axis.y,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}):
				quit(1)
				return
			overlay.consume(route.events,before)
			var tick := route.clock()
			var frame := route.state
			var p: Dictionary = frame.player
			var origin := Vector3(p.x,p.y,p.z)/256.0
			camera.position = origin+SHIPPED_VIEW
			camera.look_at(origin)
			overlay.set_view(frame,"",false,false,false)
			var tags := overlay.standard_tags(camera,frame)
			var hits := overlay.hit_labels(camera,tags)
			var reserved := [overlay.STANDARD_CAPTION,Rect2(898,437,124,161)]
			for id in tags:
				var tag: Rect2 = tags[id]
				if last.has(id):
					check(tag.position.distance_to(last[id].position)<16,tick,str(pair)+id+" jumped")
				reserved.append(tag)
			for hit in hits:
				for zone in reserved:
					check(not hit.bounds.intersects(zone),tick,str(pair)+str(hit.bounds)+" meets "+str(zone))
				reserved.append(hit.bounds)
			last = tags
	overlay.free()
	if not failed:
		print("PASS combat tags")
	quit(int(failed))
