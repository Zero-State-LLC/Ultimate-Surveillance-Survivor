extends SceneTree
## #24 U-15 A04/A15. Sparse presentation along the accepted Phoenix sidestep tape.
const NW := Vector2i(-1,-1)
const SW := Vector2i(-1,0)
const N := Vector2i(0,-1)
const S := Vector2i(0,0)
const NE := Vector2i(1,-1)
const SE := Vector2i(1,0)
# Tick, player cell, expected settled frontage. Release beyond 60 m, prefetch within 48 m.
const STOPS := [
	[1,SW,[NW,SW]],
	[1146,SW,[NW,SW]], [1147,SW,[SW]],
	[2052,SW,[SW,S]], [2053,S,[SW,S]],
	[2200,S,[SW,S]], [2300,S,[NW,SW,N,S]],
	[3857,SW,[NW,SW,N,S]], [4068,S,[NW,SW,N,S]],
	[4922,SW,[SW,S]], [5133,S,[SW,S]],
	[5986,S,[NW,SW,N,S]],
	[6786,S,[NW,SW,N,S]], [6787,S,[N,S]],
	[8584,S,[N,S]], [8585,S,[N,S,SE]],
	[11037,S,[N,S,NE,SE]], [11038,SE,[N,S,NE,SE]],
	[11837,SE,[N,S,NE,SE]], [11838,SE,[NE,SE]],
	[12164,SE,[NE,SE]],
]
# tests/extraction/editor-packs.json, without the city attached.
const SIDESTEP := "ef91c5f6e5c449526141d847e73efa389ed6a5c7f4aadafd0f2ec97270552e0c"

var route := preload("res://route.gd").new()
var city := preload("res://city.gd").new()

func _initialize():
	_run.call_deferred()

func _run():
	root.add_child(city)
	var ok := await _verify()
	city.free()
	if ok:
		print("PASS eviction ",route.clock()," ",route.kernel.digest())
	else:
		print("FAIL eviction at tick ",route.clock() if route.state else 0)
	quit(0 if ok else 1)

func _verify() -> bool:
	var tape := preload("res://departure.gd").new()
	if not route.extraction("20261212","chorus","assist") or not city.reset(route.world.recipe,1):
		return false
	var cameras: Array = route.state.contact.cameras.map(func(c): return c.id)
	if "71" not in cameras:
		return false
	var previous := SW
	for stop in STOPS:
		while route.clock() < stop[0]:
			if not tape.sidestep(route):
				return false
		var snapshot := route.kernel.snapshot()
		var scene := await _settled(stop[1] != previous)
		previous = stop[1]
		if scene.is_empty() or scene.cell != stop[1] or scene.chunks != stop[2]:
			print("Expected ",stop," got ",scene.get("cell")," ",scene.get("chunks"))
			return false
		var p: Dictionary = snapshot.player
		var pos := Vector3(p.x,p.y,p.z)/256.0
		var view := root.get_camera_3d()
		if scene.feet != pos or not view or view.global_position != pos + Vector3(7,25,14) or view.fov != 43:
			return false
		if snapshot != route.state or snapshot != route.kernel.snapshot():
			return false
		if snapshot.contact.cameras.map(func(c): return c.id) != cameras:
			return false
	return route.state.terminal == "extracted" and route.state.extraction.active == "phoenixSteps" \
		and route.kernel.digest() == SIDESTEP

func _settled(crossing: bool) -> Dictionary:
	for frame in 1000:
		var scene := city.present(route.state,route.events,"high")
		if crossing and scene.cell not in scene.chunks:
			print("Missing frontage on entry to ",scene.cell)
			return {}
		if scene.active_jobs > 2:
			return {}
		if scene.idle:
			return scene
		await process_frame
	return {}
