extends SceneTree
## C2 · A05 A09 A14. The lower pan names the next policy as soon as the Court announces it.
const Court := preload("res://moderate_view.gd")
const Moderate := preload("res://moderate.gd")
var failures := 0


func check(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func _initialize():
	run.call_deferred()


func run():
	var view := Court.new()
	root.add_child(view)
	var boss := Moderate.new()
	boss.reset("normal")
	boss.hit(10, 300, [])
	# 90 blocked ticks, first Safety warning at 40, next warning at 400.
	var ordinary := 0
	for tick in [39, 40, 99, 100, 399, 400, 414, 415, 430, 445, 459, 460, 760, 819, 820]:
		boss.begin_tick(tick, [])
		var frame := {"tick": tick, "moderate": boss.snapshot()}
		var before := frame.duplicate(true)
		for reduced in [false, true]:
			view.present(frame, reduced)
			var drop := view.pans[0].global_position.y - view.pans[1].global_position.y
			if tick == 39:
				check(is_zero_approx(drop), "no prediction before the announcement")
			elif tick < 400 or tick >= 760:
				check(drop > 0.3, "camera pan down for Public Safety at %d" % tick)
			else:
				check(drop < -0.3, "paper pan down for Civil Liberties at %d" % tick)
		check(before == frame, "view cannot enact the announced policy")
		# Count visible marks in the real reduced-motion projection, ignoring colour.
		var visible := view.find_children("*", "MeshInstance3D", true, false).filter(
			func(part): return part.is_visible_in_tree()).size()
		if tick == 399:
			ordinary = visible
		var marks := {400:4, 414:4, 415:3, 430:2, 445:1, 459:1, 460:0, 760:4, 819:1, 820:0}
		if tick in marks:
			check(visible - ordinary == marks[tick], "quarter-seconds to switch at %d" % tick)
	inspect_court(view)
	check_fan(view)
	check_overlap(view)
	if not failures:
		print("PASS Court commissioner")
	quit(int(failures > 0))


func inspect_court(view: Court):
	# The uniform must read below the beam, within the gap between the pans.
	var low := 0.0
	var meshes := view.find_children("*", "MeshInstance3D", true, false)
	var triangles := 0
	var draws := 0
	for mesh in meshes:
		var faces: PackedVector3Array = mesh.mesh.get_faces()
		triangles += faces.size()/3
		draws += mesh.mesh.get_surface_count()
		if not mesh.is_visible_in_tree():
			continue
		for point in faces:
			var vertex := view.court.to_local(mesh.global_transform * point) - view.beam.position
			if absf(vertex.x) < 0.65:
				low = minf(low, vertex.y)
	check(low < -1.8, "commissioner silhouette reaches below the scales")
	for pan in view.pans:
		var span := Vector2.ZERO
		for mesh in pan.find_children("*", "MeshInstance3D", true, false):
			for point in mesh.mesh.get_faces():
				var p := pan.to_local(mesh.global_transform * point)
				# Measure only the cargo above the bowl and in front of its suspension.
				if p.y > -0.8 and p.y < -0.18 and p.z > 0.02:
					span.x = minf(span.x, p.x)
					span.y = maxf(span.y, p.x)
		var width := span.y - span.x
		if pan.position.x > 0:
			check(width > 0.7, "camera load fills the Public Safety pan")
		else:
			check(width >= 0.25 and width < 0.55, "one narrow slip on the Civil Liberties pan")
	check(draws <= 31 and triangles <= 2500, "preserve stock surface and boss triangle budgets")
	print("Court | surfaces ", draws, " | triangles ", triangles)


func check_fan(view: Court):
	var frame := {"tick": 59, "moderate":{"phase":3, "policy":"", "transitionUntil":0,
		"vulnerableFrom":1, "vulnerableUntil":100, "forecast":{"shape":"disk", "dueTick":60}}}
	view.present(frame, true)
	var lights := 0
	for ray in view.rays:
		for mesh in ray.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree() and mesh.get_active_material(0) == view.signal_light:
				# The upper edge of the gilded beam is 0.13 m above its hinge.
				if view.beam.to_local(mesh.global_position).y > 0.20:
					lights += 1
	check(lights == 6, "all three pairs of phase lamps clear the beam at full windup")


func check_overlap(view: Court):
	# Approach from either side. With a charge along the camera bearing the
	# pans must leave the 0.75 m endpoint radius clear along the whole lane.
	var charge := {"tick":59, "moderate":{"phase":1, "policy":"", "transitionUntil":0,
		"vulnerableFrom":0, "vulnerableUntil":0, "forecast":{"charge":true, "dueTick":60}}}
	var right := Vector3(2, 0, -1).normalized()
	for heading in [atan2(7,14), atan2(-7,-14)]:
		view.rotation.y = heading
		view.present(charge, true)
		var gap := INF
		for pan in view.pans:
			for mesh in pan.find_children("*", "MeshInstance3D", true, false):
				for vertex in mesh.mesh.get_faces():
					gap = minf(gap, absf(right.dot(mesh.global_transform * vertex)))
		check(gap > 0.75, "pans clear the central charge lane")
	# A sidestep can put the Courier behind any part of the body or a pan.
	# All surfaces must accept the gameplay silhouette mask after batching.
	var runner := preload("res://courier.gd").new()
	root.add_child(runner)
	runner.mark_occluder(view)
	for mesh in view.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var paint: StandardMaterial3D = mesh.get_active_material(surface)
			check(paint and paint.stencil_flags & BaseMaterial3D.STENCIL_FLAG_WRITE and
				paint.stencil_reference == runner.ENEMY_PIXEL, "Courier visible through boss overlap")
