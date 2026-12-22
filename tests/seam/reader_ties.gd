extends SceneTree
## C5-F · A03 A05 A07 A12. T1 using real charge travel, node order and sensing.
## Phase fixtures, distinct from the full accepted-input bait route.
const World := preload("res://world_recipe.gd")
const Roles := preload("res://roles.gd")
const Nodes := preload("res://nodes.gd")
const Contact := preload("res://contact.gd")
const U := 256
var recipe: Dictionary


func pose(x: int, z: int) -> Dictionary:
	return {"id":"124","surface":"22","x":x,"y":2*U,"z":z,"invulnerableTicks":0}


func squad(x: int, z: int, ready: int, kind := "cableCarCorrelator") -> Dictionary:
	var actor := {"id":"205","surface":"22","x":x,"y":2*U,"z":z,"kind":kind,
		"aware":true,"ready":ready,"disruptedUntil":0}
	return {"hp":100,"nextId":206,"enemies":[actor],"forecasts":[]}


func _initialize():
	var world := World.compile(World.civic_request("0","standard"))
	if not world.ok:
		quit(1)
		return
	recipe = world.recipe
	for strip in recipe.strips:
		if not bounds(strip):
			print("FAIL strip edge ",strip.id)
			quit(1)
			return
	for action in ["charge","spent","evaded","interrupted","projectile"]:
		if not travel(action):
			print("FAIL T1 travel ",action)
			quit(1)
			return
	for action in ["priority","hold","destroy","already suppressed"]:
		if not settle(action):
			print("FAIL T1 order ",action)
			quit(1)
			return
	print("PASS civic reader ties 5 charge paths 4 node outcomes")
	quit()


# Land on either endpoint from both directions. Leaving it, moving along
# it, grazing just outside or entering from a different surface is inert.
func bounds(strip: Dictionary) -> bool:
	for x in [strip.x0,strip.x1]:
		var at := {"surface":strip.surface,"x":x,"z":strip.z}
		for dz in [-1,1]:
			var from := {"surface":strip.surface,"x":x,"z":strip.z+dz}
			if not Roles.crossed(from,at,strip) or Roles.crossed(at,from,strip):
				return false
			var beyond := {"surface":strip.surface,"x":x-1 if x == strip.x0 else x+1,"z":strip.z}
			if Roles.crossed(from,beyond,strip) or Roles.crossed(at,beyond,strip):
				return false
			from.surface = "21"
			if Roles.crossed(from,at,strip):
				return false
	return true


# Charge 4 m north through T1. The stationary target gives an eight-step
# approach. In the spent cases the Courier closes 3 m during the windup.
func travel(action: String) -> bool:
	var roles := Roles.new()
	roles.reset(recipe,"normal")
	var x := -66*U
	var strip_z := 48*U + U/2
	var p := pose(x,strip_z-2*U)
	var kind := "interceptorDrone" if action == "projectile" else "cableCarCorrelator"
	var live := squad(x,strip_z+2*U,1,kind)
	var actor: Dictionary = live.enemies[0]
	var events := []
	var entries := []
	for t in range(1,51):
		if action in ["spent","evaded"]:
			p.z = strip_z-2*U + mini(t-1,40)*768/40
			if t == 43 and action == "evaded":
				p.invulnerableTicks = 10
		if t == 45 and action == "interrupted":
			actor.disruptedUntil = 55
		var crossings := []
		roles.step(t,p,live,events,crossings)
		for crossing in crossings:
			entries.append([t,crossing.charger,crossing.strip.id,actor.z])
	if entries != ([[46,"205","T1",strip_z]] if action == "charge" else []):
		return false
	var expected := {"charge":"damage","spent":"damage","evaded":"evaded",
		"interrupted":"interrupted","projectile":"damage"}
	var hit_tick := 31 if action == "projectile" else 43
	if events.size() != 2 or events[0].eventType != "warning" or events[0].payload.hitTick != hit_tick:
		return false
	if events[1].eventType != expected[action] or not live.forecasts.is_empty():
		return false
	if action in ["spent","evaded"] and events[1].tick != 43:
		return false
	if action == "interrupted":
		return actor.z > strip_z
	if action == "projectile":
		return actor.z == strip_z+2*U
	return actor.z == strip_z-2*U


# The accepted charge from (-61,45) to socket 74 at (-74,52) travels for
# 30 ticks. The halfway point (-67.5,48.5) lies on T1. A warning on tick 4
# puts entry on tick 60, tied with a complete hold or the third legal shot.
func settle(action: String) -> bool:
	var roles := Roles.new()
	roles.reset(recipe,"normal")
	var nodes := Nodes.new()
	nodes.reset(recipe)
	var contact := Contact.new()
	contact.reset(recipe,true)
	var p := pose(-74*U,52*U)
	var late := action == "already suppressed"
	var live := squad(-61*U,45*U,5 if late else 4)
	var trace := []
	var entries := []
	var destroyed := action == "destroy"
	for t in range(1,181):
		var crossings := []
		var events := []
		roles.step(t,p,live,events,crossings)
		for crossing in crossings:
			entries.append([t,crossing.strip.id,live.enemies[0].x,live.enemies[0].z])
		var firing := destroyed and t in [12,36,60]
		var holding := action in ["hold","already suppressed"] and t <= 60
		var input := {"interact":holding or firing,"targetCycle":firing}
		var hurt := events.any(func(e): return e.eventType == "damage")
		var result := nodes.step(t,p,input,hurt,0,crossings)
		var sensing := contact.step(t,p,result.disabled)
		for event in result.events + sensing.events:
			if event.eventType == "transitPriority":
				if event.primaryId != "205" or event.secondaryId != "74" or event.payload.until != 180:
					return false
				trace.append([t,"priority"])
			elif event.eventType in ["nodeSuppressed","nodeRestored","nodeDestroyed","tamperSpike"]:
				trace.append([t,event.eventType])
		var camera: Dictionary = sensing.snapshot.cameras[2]
		var node: Dictionary = result.snapshot.nodes[3]
		var active := t < 60 or (not destroyed and t == 180)
		if camera.id != "74" or node.id != "74" or camera.contact != active or camera.field.is_empty() == active:
			return false
		if result.snapshot.blackout or result.snapshot.destroyedCameras != int(destroyed and t>=60):
			return false
		if not destroyed and (node.integrity != 3 or node.until != (0 if active else 180)):
			return false
		if sensing.snapshot.recoveryFloor != (50 if destroyed and t>=60 else 0):
			return false
	if entries != [[61 if late else 60,"T1",-17280,12416]]:
		return false
	if destroyed:
		return trace == [[60,"nodeDestroyed"],[60,"tamperSpike"]]
	var cause := "priority" if action == "priority" else "nodeSuppressed"
	return trace == [[60,cause],[180,"nodeRestored"]]
