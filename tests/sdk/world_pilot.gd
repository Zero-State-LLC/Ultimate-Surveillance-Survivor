extends RefCounted
## SDK-P2 · test pilot for unedited starters. Seed 20261212, Chorus, Assist.
## One accepted frame per call, including choices that do not advance time.
const SHORTCUT := [[106,1,0],[346,0,0],[1199,1,0],[2199,0,0],[3052,1,0],
	[3132,0,1],[3392,0,0],[3472,0,-1],[3579,1,0]]
var journey := preload("res://journey.gd").new()


func advance(route) -> bool:
	if route.complete():
		return false
	var s: Dictionary = route.state
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	if s.build.pending:
		for pick in ["signalJammer","deadAir","vitality","heal","kineticCadence","quickRecovery",s.build.options.front()]:
			if pick in s.build.options:
				cmd.choiceId = pick
				return route.move(cmd)
	var recipe: Dictionary = route.world.recipe
	if "moderate" in s.gates:
		_walk(cmd,s.player,recipe.surfaces[5],recipe.surfaces[6])
		return route.move(cmd)
	if s.identity.mode == "standard" and route.clock() < 8460:
		return journey.advance(route)
	if "daemon" in s.gates:
		if recipe.surfaces[5].z == 0:
			return journey.appeal.advance(route)
		_walk(cmd,s.player,recipe.surfaces[4],recipe.surfaces[5])
		for warning in s.pulse.forecasts:
			if warning.surface == s.player.surface and warning.hitTick-s.tick == 5 and s.player.cooldownTicks <= 1:
				cmd.moveZ = 0
				cmd.moveX = -127 if s.player.x > recipe.surfaces[5].x else 127
				cmd.dodge = true
				break
		return route.move(cmd)
	# Quick takes the direct ramp. Accept the optional token, then deliberately
	# let it expire while clearing the mandatory waves.
	var tick: int = route.clock()+1
	for leg in SHORTCUT:
		if tick <= leg[0]:
			cmd.moveX = leg[1]*127
			cmd.moveZ = leg[2]*127
			break
	cmd.interact = (tick > 3052 and tick <= 3392) or s.get("daemon",{}).get("relayOpen",false)
	return route.move(cmd,"accept" if tick == 347 else "")


# Align with the landing before crossing. A full stride is just under 20 Q8.
func _walk(cmd: Dictionary, player: Dictionary, source: Dictionary, goal: Dictionary):
	var dx: int = goal.x-player.x
	var dz: int = goal.z-player.z
	if source.x == goal.x and absi(dx) >= 20:
		cmd.moveX = signi(dx)*127
	elif absi(dz) >= 20:
		cmd.moveZ = signi(dz)*127
	elif absi(dx) >= 20:
		cmd.moveX = signi(dx)*127
