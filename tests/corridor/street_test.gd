extends SceneTree
## Test projected bounds at the presentation seam without an oracle or graphics device.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene = load("res://street.gd")
	if scene == null or not scene.can_instantiate():
		push_error("Street cannot be constructed")
		quit(1)
		return
	var street: Node3D = scene.new()
	root.add_child(street)
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.position = Vector3(15, 25, 8)
	eye.look_at(Vector3(8, 0, -6))
	var wall := Rect2(0, 384, 128, 512)
	var door := Rect2(1248, 512, 32, 192)
	var s := {"solids": [wall, door], "gate_rects": [door], "pos": Vector2(160,192),
		"tick":0, "cameras":[], "enemies":[], "objective":Vector2(224,256)}
	var old := s.duplicate(true)
	street.present(s,eye,"running")
	if s != old or eye.environment == null or street.get_node_or_null("Cover/Wall0") == null:
		push_error("Missing scene or snapshot mutated")
		quit(1)
		return
	var block: MeshInstance3D = street.get_node("Cover/Wall0")
	var aabb: AABB = block.global_transform * block.get_aabb()
	if not Vector2(aabb.position.x,aabb.position.z).is_equal_approx(Vector2(0,-16.8)) or not Vector2(aabb.end.x,aabb.end.z).is_equal_approx(Vector2(2.4,-7.2)):
		push_error("Incorrect wall scale, centre or sign")
		quit(1)
		return
	if not street.has_node("Cover/Gate1"):
		push_error("Closed gate missing")
		quit(1)
		return
	s.solids.pop_back()
	s.gate_rects.clear()
	street.present(s,eye,"running")
	if street.has_node("Cover/Gate1") or not street.has_node("Cover/Wall0"):
		push_error("Stale cover")
		quit(1)
		return
	var upper := street.get_node("Cover/Upper0") as Node3D
	block = street.get_node("Cover/Wall0")
	var path := Vector2(64,920)
	var initial: Vector2 = s.pos
	for whom in ["pos","enemies","cameras"]:
		if whom == "pos":
			s.pos = path
		else:
			s[whom] = [{"pos":path,"hp":1}]
		street.present(s,eye,"running")
		if upper.visible or not block.visible or (block.global_transform * block.get_aabb()) != aabb:
			push_error("A cutaway failed or changed cover for " + whom)
			quit(1)
			return
		s.pos = initial
		s.enemies.clear()
		s.cameras.clear()
		street.present(s,eye,"running")
		if not upper.visible:
			push_error("Upper storey failed to return")
			quit(1)
			return
	print("PASS street. Cover matches the snapshot, the opened gate is gone and the input is unchanged.")
	quit(0)
