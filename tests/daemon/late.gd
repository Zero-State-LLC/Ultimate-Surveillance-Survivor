extends SceneTree
## Regression fixtures from independent review. Start at ten HP in phase three.
const Tribunal := preload("res://tribunal.gd")
const Arsenal := preload("res://arsenal.gd")
const Director := preload("res://director.gd")
const Roles := preload("res://roles.gd")

func scenario(node_hit: bool) -> bool:
	var boss := Tribunal.new({"slots":[]},"normal")
	var gun := Arsenal.new()
	var live := gun.live()
	var target := {"surface":"25","x":0,"y":0,"z":0,"id":"129","hp":10,
		"kind":"improperSearchDaemon","markedUntil":0,"aware":true}
	boss.hit(1,300)
	boss.model.begin_tick(91,[])
	boss.hit(91,500)
	boss.model.begin_tick(181,[])
	boss.hit(181,217)
	boss.model.step(181,target,target,false,[])
	boss.model.step(211,target,target,true,[])
	boss.actor = target
	boss.relay = target
	boss.status = "active"
	gun.tribunal = boss
	live.merge({"tick":212,"hp":100,"lastDamage":{},"loadout":"arcLoom","enemies":[target],
		"targetId":"129","lockId":"","nextId":140,"forecasts":[]})
	gun.apply_build({"branch":"ricochetPulse","specialization":"longWire","perks":[]})
	var events := []
	if not node_hit:
		var nearby := {"surface":"25","x":1152,"z":0,"id":"130","hp":10,
			"kind":"autonomousInformant","markedUntil":0,"aware":true}
		live.enemies.append(nearby)
		gun._impact({"targetId":"129","id":"20","sync":false},target,events)
		return target.hp == 0 and nearby.hp == 5
	var roles := Roles.new()
	var director := Director.new()
	director.reset(load_recipe(),"normal",{"nextId":125})
	for tick in [212,236]:
		live.tick = tick
		boss.begin(tick,target,live,director,events)
		boss.resolve(tick,target,live,{"interact":false},roles,director,events)
		gun.node_hook({"kind":"camera","surface":"25","x":1280,"z":0,"id":"1"},events)
		boss.flush(tick,target,live,roles,director,events)
	return boss.status == "defeated" and live.enemies.is_empty() and boss.facts.is_empty()

func load_recipe() -> Dictionary:
	var r := preload("res://route.gd").new()
	r.begin("20261212")
	return r.world.recipe

func _initialize():
	if scenario(true) and scenario(false):
		print("PASS late ricochet")
		quit()
	else:
		print("FAIL late ricochet")
		quit(1)
