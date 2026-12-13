extends RefCounted
## Developer-only bridge to the separately reproduced Signal & Noise kernel.

const ORACLE_SHA256 := "d8e6b8f691f46cf0929ac3cb2da2015e081c5ee88b8ed1cc3c8a74b456bedf4c"
const ROUTE_SEED := -8287381782512239048
const METRES := 3.0 / 160.0
const Q := 256

var _kernel
var _attacks

func start(oracle: String) -> String:
	if not _external(oracle):
		return "oracle_path"
	if FileAccess.get_sha256(oracle) != ORACLE_SHA256:
		return "oracle_integrity"
	if not ProjectSettings.load_resource_pack(oracle, false):
		return "oracle_mount"
	var script = load("res://sim/kernel.gd")
	if not script or not script.can_instantiate():
		return "oracle_kernel"
	_kernel = script.new()
	_attacks = load("res://sim/encounter_attacks.gd")
	reset()
	return ""

func _external(path: String) -> bool:
	return path.is_absolute_path() and not "://" in path.replace("\\", "/")

func snapshot() -> Dictionary:
	var frame: Dictionary = _kernel.snapshot()
	for actor in frame.enemies:
		if actor.state == "telegraph":
			actor.preview = preview(actor,frame.pos)
	return frame

# Ask the pinned engine for its geometry. The snapshot owns the returned display data.
func preview(actor: Dictionary, player: Vector2) -> Dictionary:
	var pos: Vector2 = actor.pos
	var a := Vector2i((pos * Q).round())
	match actor.attack:
		"query":
			return {"radius":_attacks.QUERY_RADIUS}
		"receiptMine":
			return {"radius":_attacks.MINE.radius}
		"fogPulse","safetyRationale":
			var r: int = _attacks.FOG_PULSE.range if actor.attack == "fogPulse" else _attacks.DATA.boss.attacks.safetyRationale.range
			var edge := PackedVector2Array()
			for i in 96:
				var travel := Vector2i((Vector2.RIGHT.rotated(TAU*i/96)*Q*r).round())
				edge.append(_stop_at_wall(a,travel))
			return {"radius":r,"edge":edge}
		"narrowTailoring","independentReview":
			var lanes := []
			var duration: int = _attacks.DATA.boss.attacks[actor.attack].lifetime
			for v in _attacks.volley(actor.attack,Vector2i((player-pos)*Q)):
				lanes.append(_stop_at_wall(a,v*duration))
			return {"lanes":lanes}
		"sutroBolt":
			var vector: Vector2i = _attacks.sutro_velocity(Vector2i((player-pos)*Q))
			return {"lanes":[_stop_at_wall(a,vector*_attacks.WITCH_SHOT.lifetime)]}
		"charge","dash":
			# The frozen comparison pack stores the elite's fixed 30 ticks at 288 in
			# encounter_attacks.gd. Use its steering and body query for the forecast.
			var car: bool = actor.attack == "charge"
			var span: int = _attacks.CHARGE.ticks if car else 30
			var goal: Vector2 = player if car else actor.aim
			var speed: int = _attacks._speed(_attacks.CHARGE.speed if car else 288)
			var step_q: Vector2i = _attacks._steer(Vector2i((goal-pos)*Q),speed)
			var path := [pos]
			for i in span:
				var next: Vector2i = _kernel.move_body(a,step_q,actor.radius)
				if next == a:
					break
				path.append(Vector2(next)/Q)
				if car and next != a+step_q:
					break
				a = next
			return {"path":path}
	return {}

func _stop_at_wall(a:Vector2i, delta: Vector2i) -> Vector2:
	var t := mini(Q, _kernel.wall_time(a, a+delta))
	return (Vector2(a) + Vector2(delta) * (float(t)/Q))/Q

const TAPE_SHA256 := "8449c81e8795f60525c7701eee48e59d29a169ec1d0962dbe5bd99b40b97068f"
var _tape

func replay(path: String) -> String:
	if not _external(path) or FileAccess.get_sha256(path) != TAPE_SHA256:
		return "tape_integrity"
	var script = load("res://tape.gd")
	if not script or not script.can_instantiate():
		return "oracle_tape"
	var route = script.new()
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or route.load_run(data) != "" or int(data.seed) != ROUTE_SEED:
		return "tape_format"
	_tape = route
	reset()
	return ""

func reset() -> void:
	if _tape:
		_tape.rewind()
		_kernel.reset(ROUTE_SEED, false, _tape.weapon)
	else:
		_kernel.reset(ROUTE_SEED)

func step(axis := Vector2.ZERO, dodge := false, choice := "") -> Array:
	if _kernel.outcome != "running":
		return []
	if _tape:
		return _kernel.step(_tape.next())
	if _kernel.pending and choice == "":
		return []
	var move := (axis.limit_length() * 32767.0).round()
	return _kernel.step({"tick": _kernel.tick + 1, "moveX": int(move.x),
		"moveY": int(move.y), "dodgePressed": dodge, "choice": choice})

func digest() -> String:
	return _kernel.digest()

