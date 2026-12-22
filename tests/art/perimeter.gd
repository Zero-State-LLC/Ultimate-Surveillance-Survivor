extends SceneTree
## #24 A03 A14. Project the perimeter of a stepped Camera field without tile seams.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, reason: String):
	if not ok:
		print("FAIL ",reason)
		failed = true

func run():
	var view = load("res://overlay.gd").new()
	root.add_child(view)
	if not view.has_method("field_perimeter"):
		print("FAIL missing Camera perimeter")
		quit(1)
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 43
	var field := [{"x0":-512,"x1":0,"z0":-768,"z1":512},
		{"x0":0,"x1":512,"z0":-768,"z1":-256},{"x0":0,"x1":512,"z0":256,"z1":512}]
	var saved := field.duplicate(true)
	# The shared x=0 edge survives only across the one-metre recess on each side of z=0.
	var corners := [Vector2(-2,-3),Vector2(2,-3),Vector2(2,-1),Vector2(0,-1),
		Vector2(0,1),Vector2(2,1),Vector2(2,2),Vector2(-2,2)]
	for offset in [Vector3.ZERO,Vector3(3,1,-2)]:
		camera.position = SHIPPED_VIEW+offset
		camera.look_at(offset)
		var quiet: Dictionary = view.field_perimeter(camera,field,384,false)
		var live: Dictionary = view.field_perimeter(camera,field,384,true)
		check(quiet.edges==live.edges and quiet.edges.size()==16,"contact moved the boundary or a seam remains")
		check(quiet.dashes.size()==44 and live.dashes.is_empty(),"expected one dash per metre and solid contact")
		for i in corners.size():
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i+1)%corners.size()]
			var start := camera.unproject_position(Vector3(a.x,1.5,a.y))
			var end := camera.unproject_position(Vector3(b.x,1.5,b.y))
			var found := false
			for j in range(0,quiet.edges.size(),2):
				var p: Vector2 = quiet.edges[j]
				var q: Vector2 = quiet.edges[j+1]
				if (p.is_equal_approx(start) and q.is_equal_approx(end)) or (p.is_equal_approx(end) and q.is_equal_approx(start)):
					found = true
			check(found,"missing projected step")
		for point in quiet.dashes:
			var on_edge := false
			for j in range(0,quiet.edges.size(),2):
				if Geometry2D.get_closest_point_to_segment(point,quiet.edges[j],quiet.edges[j+1]).distance_to(point)<0.01:
					on_edge = true
			check(on_edge,"dash off the boundary")
	check(saved==field,"read-only field changed")
	var route := preload("res://route.gd").new()
	check(route.extraction("20261212","chorus","assist"),"failed to start Contracts")
	for sensor in route.state.contact.cameras:
		var origin := Vector3(sensor.x,sensor.y,sensor.z)/256.0
		camera.position = origin+SHIPPED_VIEW
		camera.look_at(origin)
		var outline: Dictionary = view.field_perimeter(camera,sensor.field,sensor.y,false)
		check(outline.edges.size()==24,"%s stepped mount" % sensor.id)
	if not failed:
		print("PASS perimeter")
	quit(int(failed))
