extends SceneTree
## #15 A03/A07. Play the full Network Practice route using only player commands.
const Course := preload("res://route.gd")
const EAST := Vector2i.RIGHT
const SOUTH := Vector2i.DOWN
var course := Course.new()
var trace := HashingContext.new()
var awards := 0
var destroyed := 0


func _initialize():
	trace.start(HashingContext.HASH_SHA256)
	if not run_tape():
		print("FAIL blackout ", course.state.get("tick", 0), " after ", destroyed, " Cameras ", course.state.get("player"), course.state.get("terminal"))
		quit(1)
		return
	print("PASS blackout ", trace.finish().hex_encode(), " ", course.clock())
	quit()


func run_tape() -> bool:
	if not course.begin("20261212", true) or course.state.nodes.totalCameras != 14:
		return false
	# Cycle once to start combat and let Civic Pulse clear the Vendors.
	if not command(Vector2i.ZERO, false, true) or not walk(Vector2i.ZERO, 180):
		return false
	# Residential, Transit, Service, Civic, Grid, Authority, Phoenix.
	# Enter at pad centre. Each ramp links centres 64 m apart.
	if not walk(EAST, 107):
		return false
	for approach in [Vector2i.ZERO, SOUTH, EAST, -SOUTH, EAST, EAST, EAST]:
		if approach != Vector2i.ZERO and not walk(approach, 853):
			return false
		# North lane at z = -14 m. Visit x = -16 m then +16 m.
		if not walk(-SOUTH, 187) or not walk(-EAST, 213) or not destroy_camera():
			return false
		if not walk(EAST, 426) or not destroy_camera():
			return false
		var before: int = course.state.player.x
		if not walk(-EAST, 213) or course.state.player.x >= before or not walk(SOUTH, 187):
			return false
	return destroyed == 14 and awards == 1 and not course.complete()


func destroy_camera() -> bool:
	var target: String = course.state.nodes.targetId
	if target.is_empty():
		return false
	for hit in 3:
		if hit and not walk(Vector2i.ZERO, 23):
			return false
		if not command(Vector2i.ZERO, true, true):
			return false
		var matched := false
		for event in course.events:
			if event.eventType == "nodeHit" and event.primaryId == target:
				matched = event.payload.kind == "camera" and event.payload.integrity == 2 - hit
		if not matched:
			return false
	destroyed += 1
	return course.state.nodes.destroyedCameras == destroyed


func walk(direction: Vector2i, ticks: int) -> bool:
	for tick in ticks:
		if not command(direction):
			return false
	return true


func command(direction: Vector2i, interact := false, cycle := false) -> bool:
	var input := {"moveX":direction.x * 127, "moveZ":direction.y * 127,
		"interact":interact, "targetCycle":cycle, "dodge":false, "choiceId":null}
	if not course.move(input):
		return false
	for event in course.events:
		if event.eventType == "networkBlackout":
			awards += 1
	var all_down: bool = course.state.nodes.destroyedCameras == 14
	if course.state.nodes.blackout != all_down or awards != int(all_down):
		return false
	trace.update(JSON.stringify([course.state, course.events]).to_utf8_buffer())
	return true
