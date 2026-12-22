extends SceneTree
## #28 A02/A05. Moving courier clearance at both text sizes on the native card route.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
const SCREEN := Rect2(0,0,1920,1080)
const CARDS := [7720,7740,8180]
var camera := Camera3D.new()
var faults := {}
var cores := 0

func _initialize():
	run.call_deferred()

func problem(reason: String, tick: int, id: String):
	if not faults.has(reason):
		print("FAIL ",reason," first at ",tick," actor ",id)
		faults[reason] = 0
	faults[reason] += 1

func point(actor: Dictionary) -> Vector3:
	return Vector3(actor.x,actor.y,actor.z)/256.0

func measure(frame: Dictionary, player: Vector2, tags: Dictionary, mode: String):
	var courier := Rect2(player-Vector2(40,67),Vector2(80,96))
	var occupied: Array[Rect2] = []
	var openings: Array[PackedVector2Array] = []
	for warning in frame.pulse.forecasts:
		if warning.get("shape")!="ring" or warning.get("spent",false) or camera.is_position_behind(point(warning)):
			continue
		var rim := PackedVector2Array()
		for i in 32:
			var angle := TAU*i/32
			var offset := Vector3(cos(angle),0,sin(angle))*float(warning.innerRadius)/256.0
			rim.append(camera.unproject_position(point(warning)+offset))
		openings.append(rim)
		cores += 1
	var size := Vector2(162,43) if mode=="standard" else Vector2(376,62)
	for enemy in frame.pulse.enemies:
		if enemy.hp <= 0 or camera.is_position_behind(point(enemy)):
			continue
		var foot := camera.unproject_position(point(enemy))
		if not SCREEN.has_point(foot):
			continue
		var plate: Rect2 = tags.get(enemy.id,Rect2())
		if not plate.is_finite() or plate.size!=size or not SCREEN.encloses(plate):
			problem(mode+" missing",frame.tick,enemy.id)
			continue
		for rim in openings:
			for edge in rim:
				if plate.grow(3).has_point(edge):
					problem(mode+" covers opening",frame.tick,enemy.id)
					break
		if plate.intersects(courier):
			problem(mode+" covers courier",frame.tick,enemy.id)
		for other in occupied:
			if plate.intersects(other):
				problem(mode+" stacked",frame.tick,enemy.id)
		occupied.append(plate)

func run():
	var tape := preload("res://tour.gd").new()
	var route := preload("res://route.gd").new()
	var overlay := preload("res://overlay.gd").new()
	root.add_child(camera)
	root.add_child(overlay)
	camera.fov = 43
	if not route.extraction("20261212","chorus","assist"):
		quit(1)
		return
	var cards := 0
	while route.clock()<8440:
		var tick := route.clock()
		if not tape.advance(route):
			print("FAIL rejected input ",tick)
			quit(1)
			return
		if route.clock()==tick:
			continue
		var frame := route.state
		var before := frame.duplicate(true)
		var origin := point(frame.player)
		camera.position = origin+SHIPPED_VIEW
		camera.look_at(origin)
		var center := camera.unproject_position(origin)
		if frame.tick in CARDS and frame.get("daemon",{}).get("status")=="active":
			cards += 1
		measure(frame,center,overlay.standard_tags(camera,frame),"standard")
		measure(frame,center,overlay.large_tags(camera,frame),"large")
		if before!=frame:
			problem("mutated snapshot",frame.tick,"")
	if cards!=CARDS.size() or cores==0:
		problem("missing coverage",route.clock(),"")
	if not faults.is_empty():
		print("FAIL contact plates ",faults)
		quit(1)
		return
	print("PASS contact plates")
	quit()
