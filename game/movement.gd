extends RefCounted
## Phase-three movement authority for candidate 001. No scene tree or device input.
# NetworkPractice inherits World to validate the stock-only 002 density path.
const World := preload("res://world_recipe.gd")
const City := preload("res://sdk_city.gd")
const HZ := 60
const SPEED := 1152
const DODGE := 18
const COOLDOWN := 75
const INVULNERABLE := 10
# Smallest whole multiple of walk speed that clears Afterimage's 3 m threshold.
const BURST_SPEED := 3 * SPEED
const VERSIONS := {
	"rulesetVersion":"uss-rules-001", "contentVersion":"uss-content-001",
	"arenaVersion":"uss-civic-seam-001", "generatorVersion":"uss-worldgen-001",
	"commandVersion":"uss-command-001", "replayVersion":"uss-replay-001",
	"profileVersion":"uss-save-001"
}
# Civic is selected by the validated recipe, never by client-provided
# identity fields alone. The command encoding has not changed.
const VERSIONS_CIVIC := {
	"rulesetVersion":"uss-rules-003", "contentVersion":"uss-content-003",
	"arenaVersion":"uss-civic-seam-002", "generatorVersion":"uss-worldgen-002",
	"commandVersion":"uss-command-001", "replayVersion":"uss-replay-002",
	"profileVersion":"uss-save-002"
}
const Traversal := preload("res://traversal.gd")
var _state := {}
var _ground: Traversal


static func identity_for(world: Dictionary, loadout := "civicPulse", difficulty := "normal") -> Dictionary:
	var request: Dictionary = world.recipe.request
	# One identity owner for three validated world families: stock 001, Civic 002
	# (rules 003) and Creator kit cities (001 rules on uss-kit-city-001 geometry).
	# The recipe, already validated by City.validate, decides; the stamp is a no-op
	# for stock and Civic because their requests carry the same arena/generator.
	var id := VERSIONS_CIVIC.duplicate() if request.generatorVersion == VERSIONS_CIVIC.generatorVersion else VERSIONS.duplicate()
	id.arenaVersion = request.arenaVersion
	id.generatorVersion = request.generatorVersion
	id.merge({"mode":request.mode, "seed":request.seed, "recipeDigest":world.recipeDigest,
		"loadout":loadout, "difficulty":difficulty})
	return id


func snapshot() -> Dictionary:
	return _state.duplicate(true)


func digest() -> String:
	return JSON.stringify(_state).sha256_text()


static func _shape(value: Variant, count: int) -> bool:
	if typeof(value) != TYPE_DICTIONARY or value.size() != count:
		return false
	for k in value:
		if typeof(k) != TYPE_STRING:
			return false
	return true


static func _identified(id: Variant, world: Dictionary) -> bool:
	if not _shape(id, 12):
		return false
	for k in id:
		if typeof(id[k]) != TYPE_STRING:
			return false
	if id.get("difficulty") not in ["assist","normal","hard"]:
		return false
	if id.get("loadout") not in ["civicPulse","chorus","afterimage","arcLoom"]:
		return false
	if world.recipe.request.mode == "daily" and id.difficulty != "normal":
		return false
	return id == identity_for(world, id.loadout, id.difficulty)


func reset(identity: Variant, recipe: Variant) -> Dictionary:
	var world := City.validate(recipe)
	if not world.ok:
		return {"ok":false, "error":"InvalidWorld"}
	if not _identified(identity, world):
		return {"ok":false, "error":"InvalidIdentity"}
	var start: Dictionary = world.recipe.slots[0]
	var gates := ["open", "quick"] if identity.mode == "quick" else ["open"]
	_ground = Traversal.new(world.recipe, gates)
	_state = {"tick":0, "identity":identity.duplicate(), "gates":gates, "player":{
		"x":start.x, "y":start.y, "z":start.z, "surface":start.surface,
		"carryX":0, "carryZ":0, "facingX":127, "facingZ":0, "id":"124",
		"dodgeTicks":0, "cooldownTicks":0, "invulnerableTicks":0,
		"originX":start.x, "originZ":start.z}}
	return {"ok":true, "snapshot":snapshot(), "events":[]}


# Nearest Q8 velocity component. Compare the half-step directly in squared
# integers so no square-root approximation or platform float enters the replay.
static func _component(axis: int, length_sq: int, speed: int) -> int:
	if not axis:
		return 0
	var scaled := 4 * axis * axis * speed * speed
	var low := 0
	var high := speed
	while low < high:
		var mid := (low + high) >> 1
		var half := 2 * mid + 1
		if scaled >= half * half * length_sq:
			low = mid + 1
		else:
			high = mid
	return signi(axis) * low


func _admitted(c: Variant) -> bool:
	if _state.is_empty() or not _shape(c, 7):
		return false
	if typeof(c.get("tick")) != TYPE_INT or c.tick != _state.tick + 1:
		return false
	for k in ["moveX","moveZ"]:
		if typeof(c.get(k)) != TYPE_INT or c[k] < -127 or c[k] > 127:
			return false
	for k in ["targetCycle","interact","dodge"]:
		if typeof(c.get(k)) != TYPE_BOOL:
			return false
	return c.has("choiceId") and c.choiceId == null


func _event(events: Array, kind: String, data: Dictionary, other := ""):
	if other.is_empty():
		other = _state.player.id
	var ordinal := events.size()
	events.append({"phase":3, "tick":_state.tick, "ordinal":ordinal, "eventType":kind,
		"primaryId":_state.player.id, "secondaryId":other, "insertionSeq":ordinal, "payload":data})


@warning_ignore("integer_division")
func step(command: Variant) -> Dictionary:
	if not _admitted(command):
		return {"ok":false, "error":"InvalidCommand"}
	_state.tick += 1
	var p: Dictionary = _state.player
	var events := []
	for k in ["dodgeTicks","cooldownTicks","invulnerableTicks"]:
		p[k] = maxi(0, p[k] - 1)
	var x: int = command.moveX
	var z: int = command.moveZ
	if not p.dodgeTicks and (x or z):
		p.facingX = x
		p.facingZ = z
	if command.dodge and not p.cooldownTicks:
		p.dodgeTicks = DODGE
		p.invulnerableTicks = INVULNERABLE
		p.cooldownTicks = COOLDOWN
		p.originX = p.x
		p.originZ = p.z
		_event(events, "dodgeStarted", {"x":p.x, "z":p.z})
	var speed := SPEED
	var length_sq := maxi(127 * 127, x * x + z * z)
	if p.dodgeTicks:
		x = p.facingX
		z = p.facingZ
		length_sq = x * x + z * z
		speed = BURST_SPEED
	var dx: int = p.carryX + _component(x, length_sq, speed)
	var dz: int = p.carryZ + _component(z, length_sq, speed)
	p.carryX = dx % HZ
	p.carryZ = dz % HZ
	var last: String = p.surface
	for hit in _ground.sweep(p, dx / HZ, dz / HZ):
		_event(events, "blocked", {"x":hit.x, "z":hit.z}, hit.id)
	if p.surface != last:
		_event(events, "groundChanged", {"from":last}, p.surface)
	if p.dodgeTicks == 1:
		var net_x: int = p.x - p.originX
		var net_z: int = p.z - p.originZ
		_event(events, "dodgeEnded", {"netSquared":net_x * net_x + net_z * net_z})
	return {"ok":true, "snapshot":snapshot(), "events":events}
