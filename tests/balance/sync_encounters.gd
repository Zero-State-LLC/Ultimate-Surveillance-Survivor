extends SceneTree
## R4-Tactics A05–07. Isolate actual Arsenal decisions at equal distances.
## Stationary targets isolate opportunity. These are subsystem fixtures, not runs.
const Arsenal := preload("res://arsenal.gd")
const Choices := preload("res://choices.gd")
const Contact := preload("res://contact.gd")
const World := preload("res://world_recipe.gd")
const Nodes := preload("res://nodes.gd")
const PLAYER := {"id":"124","x":0,"y":0,"z":0,"surface":"21"}
var errors := 0
var matrix := []
var recipe := {}


func check(ok: bool, label: String):
	if not ok:
		print("FAIL ",label)
		errors += 1


func target(p: Dictionary, index: int, hp := 48) -> Dictionary:
	return {"id":str(200+index),"x":p.x+128+index*128,"z":p.z,"surface":p.surface,
		"kind":"victorianVendor","aware":true,"hp":hp,"maxHp":hp,"markedUntil":0,"disruptedUntil":0}


func load_kit(kit: String, p: Dictionary, n: int, build: Dictionary) -> Arsenal:
	var gun := Arsenal.new()
	gun.reset({"slots":[p],"solids":[]})
	check(gun.configure(kit),"kit "+kit)
	gun.apply_build(build)
	for i in n:
		gun.live().enemies.append(target(p,i))
	return gun


func count(events: Array, kind: String) -> int:
	var n := 0
	for e in events:
		if e.eventType==kind:
			n += 1
	return n


func first_impact(n: int, build: Dictionary, hp := 48, guarded := false) -> Array:
	var gun := load_kit("chorus",PLAYER,n,build)
	gun.live().enemies[0].hp = hp
	if guarded:
		gun.live().enemies[1].guardedUntil = 60
	var result := gun.step(1,PLAYER,{"targetCycle":false})
	var hits := []
	for e in result.events:
		if e.eventType=="damage":
			hits.append([e.secondaryId,e.payload.amount,e.payload.kind])
	print("CHORUS ",JSON.stringify({"n":n,"build":build,"hp":hp,"guard":guarded,"hits":hits,"grant":result.snapshot.sync}))
	return [hits,result.snapshot.sync]


func chorus():
	var none := {"branch":"","specialization":"","perks":[]}
	var ricochet := {"branch":"ricochetPulse","specialization":"longWire","perks":[]}
	var circuit := {"branch":"ricochetPulse","specialization":"closedCircuit","perks":[]}
	check(first_impact(1,none)==[[["200",12,"chorus"]],false],"isolated damage")
	var pair := [["200",8,"chorus"],["201",4,"chorus"]]
	check(first_impact(2,none)==[pair,false],"single echo")
	check(first_impact(3,none)==[pair,false],"ordinary echo cap")
	check(first_impact(3,ricochet)==[pair,false],"no bounce from a survivor")
	var triple := [["200",8,"chorus"],["201",5,"ricochetPulse"],["202",4,"chorus"]]
	check(first_impact(3,ricochet,8)==[triple,true],"lethal bounce and separate echo")
	check(first_impact(3,circuit)==[triple,true],"Closed Circuit without kill")
	check(first_impact(3,circuit,48,true)==[[triple[0],triple[2]],false],"guard consumes bounce")


func equal_wave(kit: String, branch: String, spec: String):
	var build := {"branch":branch,"specialization":spec,"perks":[]}
	var gun := load_kit(kit,PLAYER,3,build)
	var row := {"kit":kit,"spec":spec,"roots":0,"groups":0,"confirmed3":0,"eligible":0,
		"granted":0,"spent":0,"lockout":0,"full":0,"miss":0,"cleared":0,"firstGrant":0}
	for tick in range(1,900):
		var events := []
		var result := gun.resolve(tick,PLAYER,{"targetCycle":false},events)
		# Three stationary, alerted, mutually visible targets start inside
		# every secondary reach. Count group windows at launch, before damage.
		var active: int = gun.live().enemies.size()+count(events,"defeated")
		row.roots += count(events,"launch")
		if active>=3:
			row.groups += count(events,"launch")
		row.confirmed3 += int(count(events,"damage")>=3)
		row.miss += count(events,"miss")
		row.spent += count(events,"syncSpent")
		if result.focusGrant:
			row.eligible += 1
			if gun.live().sync:
				row.full += 1
			elif tick<gun.live().grantReady:
				row.lockout += 1
		# An empty test wave is not a terminal operation.
		gun.settle(result.focusGrant,false,events)
		if count(events,"syncGranted"):
			row.granted += 1
			if not row.firstGrant:
				row.firstGrant = tick
		if result.cleared:
			row.cleared = tick
			break
	check(row.cleared>0 and row.eligible==row.granted+row.lockout+row.full,"settlement "+kit+" "+spec)
	check(row.spent<=row.granted and row.roots>=row.spent and not row.miss,"roots "+kit+" "+spec)
	if kit=="civicPulse":
		check(row.firstGrant==49,"Focus on the third hit")
	if kit=="arcLoom":
		check(row.firstGrant==1 and row.lockout>0,"chain qualifies but cannot refresh")
	if kit=="afterimage":
		check(not row.eligible,"Afterimage needs contact or evasion")
	matrix.append(row)


func loom_at_relay(shoot_first: bool):
	var socket: Dictionary = recipe.sockets[8]
	var p := {"id":"124","x":socket.x,"z":socket.z,"surface":socket.surface,"y":recipe.surfaces[2].y}
	var net := Nodes.new()
	net.reset(recipe)
	var gun := load_kit("arcLoom",p,3,{"branch":"","specialization":"","perks":[]})
	var granted := []
	var spent := []
	var held := int(shoot_first)
	var occupied := 0
	var locked := 0
	var marked := 0
	var relay := ""
	for tick in range(1,100):
		var pressing := tick>held and tick<=held+Nodes.HOLD_TICKS
		var cmd := {"targetCycle":false,"interact":pressing}
		var events := []
		var result := gun.resolve(tick,p,cmd,events,pressing and net.in_range(p))
		events.append_array(net.step(tick,p,cmd,false,result.ready).events)
		gun.sense(p,{"cameras":[]},events)
		if result.focusGrant or gun.live().contextFeat:
			if gun.live().sync:
				occupied += 1
			elif tick<gun.live().grantReady:
				locked += 1
		gun.settle(result.focusGrant,false,events)
		for e in events:
			match e.eventType:
				"nodeSuppressed": relay = e.primaryId
				"syncGranted": granted.append([tick,e.payload.kind])
				"syncSpent": spent.append(tick)
				"marked": marked += 1
	print("LOOM ",JSON.stringify({"firstShot":shoot_first,"grants":granted,"spent":spent,
		"relay":relay,"marks":marked,"full":occupied,"lockout":locked}))
	check(relay=="79" and marked==2,"actual Relay and two secondary marks")
	check(granted==([[1,"distinctHits"]] if shoot_first else [[60,"relayDisable"]]),"first eligible event")
	check(occupied==held and locked==1 and spent==[61+held],"occupied slot, spend and cooldown")


func break_sight():
	var pad: Dictionary = recipe.surfaces[0]
	var p := {"id":"124","x":pad.x-8*256,"y":pad.y,"surface":pad.id,"z":pad.z-4*256}
	var contact := Contact.new()
	contact.reset(recipe,true)
	var gun := load_kit("afterimage",p,0,{"branch":"","specialization":"","perks":[]})
	var earned := 0
	var spent := 0
	var seen := 0
	var hit := 0
	for tick in range(1,81):
		if tick>12 and not earned:
			p.z += 19
		if earned and tick==earned+1:
			gun.live().enemies.append(target(p,0))
		var events := []
		var result := gun.resolve(tick,p,{"targetCycle":false},events)
		var actual := contact.step(tick,p,{})
		events.append_array(actual.events)
		seen += int(actual.snapshot.cameras[0].contact)
		gun.sense(p,actual.snapshot,events)
		gun.settle(result.focusGrant,false,events)
		for e in events:
			match e.eventType:
				"syncGranted":
					check(e.payload.kind=="contactBreak","real contact break")
					earned = tick
				"syncSpent": spent = tick
				"damage":
					if e.payload.sync:
						hit = e.payload.amount
		if spent:
			break
	print("SIGHT ",JSON.stringify({"seen":seen,"grant":earned,"spent":spent,"damage":hit}))
	check(seen>=12 and earned==seen+1 and spent==earned+1 and hit==18,"CAM 71 break earns Prime and Sync")


func _initialize():
	var world := World.compile(World.civic_request("20261212","standard"))
	if not world.ok:
		quit(1)
		return
	recipe = world.recipe
	chorus()
	loom_at_relay(false)
	loom_at_relay(true)
	break_sight()
	for kit in Arsenal.LOADOUTS:
		for branch in Choices.PATHS:
			for spec in Choices.PATHS[branch]:
				equal_wave(kit,branch,spec)
	check(matrix.size()==24,"all four kits and six specializations")
	print("WAVE ",JSON.stringify(matrix))
	print("PASS R4 Sync opportunities" if not errors else "FAIL R4 Sync opportunities")
	quit(1 if errors else 0)