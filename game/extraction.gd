extends RefCounted
## U-14. Encounter supplies an admitted recipe and steps only living players.
const PRESSURE := {"phoenixSteps":3, "serviceGate":2, "transitExit":1}
var _routes := []
var _active := ""
var _hold := 0


func _init(recipe: Dictionary):
	for slot in recipe.slots:
		if slot.kind in PRESSURE:
			_routes.append({"kind":slot.kind, "surface":slot.surface, "x":slot.x, "y":slot.y,
				"z":slot.z, "radius":slot.radius, "required":slot.holdTicks, "pressure":PRESSURE[slot.kind]})


func _eligible(state: Dictionary) -> Array:
	var routes := []
	if state.contracts.core != "done" or "daemon" not in state.gates or "moderate" not in state.gates:
		return routes
	for route in _routes:
		if route.kind == "serviceGate" and "restore" not in state.gates:
			continue
		if route.kind == "transitExit" and state.contracts.history.get("token") != "complete":
			continue
		routes.append(route.duplicate())
	return routes


func step(state: Dictionary) -> Dictionary:
	var routes := _eligible(state)
	var player: Dictionary = state.player
	for route in routes:
		var dx: int = player.x - route.x
		var dz: int = player.z - route.z
		if player.surface == route.surface and dx * dx + dz * dz <= route.radius * route.radius:
			_hold = _hold + 1 if _active == route.kind else 1
			_active = route.kind
			return {"routes":routes, "active":_active, "hold":_hold, "won":_hold == route.required}
	_active = ""
	_hold = 0
	return {"routes":routes, "active":_active, "hold":_hold, "won":false}
