extends RefCounted
## Main-thread ownership of cosmetic jobs. A worker receives a detached token.
const Geometry := preload("res://world_geometry.gd")

var _run: int
var _serial := 0
var _digest: String
var _known := {}
var _waiting := {}
var _ready := {}

static func cell(x: int, z: int) -> Vector2i:
	return Vector2i(Geometry.chunk_index(x), Geometry.chunk_index(z))

func begin(admitted: Dictionary, generation: int):
	_run = generation
	_digest = admitted.recipeDigest
	_waiting.clear()
	_ready.clear()
	_known.clear()
	for chunk in admitted.recipe.chunks:
		_known[Vector2i(chunk.x, chunk.z)] = true

func request(key: Vector2i) -> Dictionary:
	if not _known.has(key) or _waiting.has(key) or _ready.has(key):
		return {}
	_serial += 1
	var token := {"key":key, "run":_run, "digest":_digest, "serial":_serial}
	_waiting[key] = token
	return token.duplicate()

func drop(key: Vector2i):
	_waiting.erase(key)
	_ready.erase(key)

func accept(token: Dictionary) -> bool:
	var key: Variant = token.get("key")
	if not _waiting.has(key) or _waiting[key] != token:
		return false
	_waiting.erase(key)
	_ready[key] = true
	return true

func cancel(token: Dictionary):
	var key: Variant = token.get("key")
	if _waiting.has(key) and _waiting[key] == token:
		_waiting.erase(key)
