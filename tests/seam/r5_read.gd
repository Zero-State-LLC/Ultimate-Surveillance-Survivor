extends SceneTree
## Actual Jammer commands bracket the last clean diagonal and first wide one.
const Route:=preload("res://route.gd")
const Signals:=preload("res://signals.gd")
var failed:=false

func _initialize():
	run.call_deferred()

func check(ok:bool,msg:String):
	if not ok:
		print("FAIL ",msg)
		failed=true

func run():
	# A continuous chord barely hits x1. The discrete car travels just wide.
	var strip:={"surface":"22","id":"T1","status":"active","reader":"74","x0":-17408,"x1":-16640,"z":12416,"y":512}
	var lane:={"sourceId":"137","kind":"cableCarCorrelator","surface":"22","x":-16696,"z":11772,
		"originX":-16384,"originZ":15360,"frontX":-16384,"frontZ":15360,"hitTick":100,"endTick":128,"radius":128}
	var sample:={"tick":80,"player":{"surface":"22"},"pulse":{"forecasts":[lane]}}
	var before:=var_to_bytes(sample)
	check(not preload("res://overlay.gd").car_path(sample,strip).aligned,"swept rounding at x1")
	check(before==var_to_bytes(sample),"projection mutated a warning")
	for test in [[-19140,13282,false],[-19151,13287,true]]:
		lane.frontX=-15616
		lane.originX=lane.frontX
		lane.frontZ=11520
		lane.originZ=lane.frontZ
		lane.endTick=130
		lane.x=test[0]
		lane.z=test[1]
		check(preload("res://overlay.gd").car_path(sample,strip).aligned==test[2],"swept rounding at x0")
	for edge in [[-16738,11289,32,false],[-16725,11438,31,true]]:
		lane.originX=-16384
		lane.frontX=lane.originX
		lane.originZ=15360
		lane.frontZ=lane.originZ
		lane.x=edge[0]
		lane.z=edge[1]
		lane.endTick=99+edge[2]
		check(preload("res://overlay.gd").car_path(sample,strip).aligned==edge[3],"live socket ties")
	for onset in [921,922]:
		var view:=Signals.new()
		root.add_child(view)
		view.operation="standard"
		view.compact=true
		var route:=Route.new()
		check(route.operation("standard","20261212","civicPulse","normal",false,true),"route")
		var reports:=0
		var shut:=0
		var restored:=0
		for i in 1481:
			var t:=route.clock()
			var choice:bool=not route.state.build.pending.is_empty()
			var dx:=127 if t<106 else (-127 if t>=onset and t<onset+79 else 0)
			check(route.move({"moveX":0 if choice else dx,"moveZ":127 if not choice and t>=346 else 0,
				"dodge":false,"targetCycle":false,"interact":false,"choiceId":"signalJammer" if choice else null}),"input")
			var s:=route.state
			if s.tick in [880,918,946,1011]:
				view.present(s,route.events,false,false)
				var label:String=view.captions().target
				if s.tick==880 or s.tick==918:
					check("strip T1" in label and "74" in label and "shut" in label,"guidance while movable "+label)
					check(view.captions().side.is_empty(),"keep remote offers away from the alignment cue")
				if s.tick==946:check(("On line" if onset==921 else "Wide") in label and "Sidestep" in label,"locked "+label)
				print("Check ",onset," ",s.tick," ",label)
			for e in route.events:
				if e.eventType=="alertDelivered" and s.player.surface=="22":reports+=1
				if e.eventType=="transitPriority":shut=s.tick
				if e.eventType=="nodeRestored" and e.primaryId=="74":restored=s.tick
		check([shut,restored,reports]==([1010,1130,0] if onset==921 else [0,0,12]),"crossing facts")
		var snap:=route.state.duplicate(true)
		snap.tick=2786
		var msgs:=[]
		for source in ["77","78"]:
			msgs.append({"eventType":"alertEmitted","primaryId":source,"secondaryId":source,"tick":2786,"payload":{"hop":0}})
		view.present(snap,msgs,false,false)
		check("77 + 78" in view.captions().packet,"combined send")
		for n in [2798,2859]:
			snap.tick=n
			var ev:={"eventType":"alertDelivered","tick":n,"primaryId":"77" if n==2798 else "85",
				"secondaryId":"79" if n==2798 else "88","payload":{"hop":1 if n==2798 else 4,"source":"77"}}
			view.present(snap,[ev],false,false)
		snap.tick=2888
		view.present(snap,[],false,false)
		check("85 → 88" not in view.captions().packet,"stale fourth hop")
		check("Forwarded" in view.report_page(0)[0],"kept in book")
		var mark:={"eventType":"syncGranted","tick":2889,"primaryId":"1","payload":{"kind":"relayDisable"}}
		view.listen(2889,[mark])
		view.listen(2889,[mark])
		check(view.has_method("kit_record") and "1 earned" in view.call("kit_record",snap),"one award per event")
		snap.pulse.sync=false
		snap.pulse.grantReady=3009
		snap.tick=2979
		check("Recharge 0.5 s" in view.kit_record(snap),"distinguish grant lockout from an empty slot")
		snap.tick=3009
		check("Recharge" not in view.kit_record(snap),"lockout ends at the actual tick")
		snap.player.surface="22"
		snap.player.x=-16650
		snap.player.z=12416
		snap.nodes.targetId=""
		snap.director.pending={}
		snap.pulse.forecasts=[]
		snap.pulse.enemies=[{"id":"111","surface":"22","hp":1,"kind":"cableCarCorrelator","stillUntil":3050,"x":-16500,"z":11600}]
		snap.contracts.sideTarget.x=snap.player.x
		snap.contracts.sideTarget.z=snap.player.z
		check(view.confirm_offer(snap),"recovering car must not hide a reachable job")
		view.free()
	print("FAIL R5 route cues" if failed else "PASS R5 route cues")
	quit(int(failed))
