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
			if s.tick in [880,906,918,921,938,943,944,945,946,1011]:
				view.present(s,route.events,false,false)
				var label:String=view.captions().target
				if s.tick==880 or s.tick==918:
					check("strip T1" in label and "74" in label and "shut" in label,"guidance while movable "+label)
					check(view.captions().side.is_empty(),"keep remote offers away from the alignment cue")
				if s.tick==946:check(("On line" if onset==921 else "Wide") in label and "Sidestep" in label,"locked "+label)
				if s.tick==945:check(("Likely" if onset==921 else "Wide") in label,"conditional "+label)
				if s.tick==921:check("left" in label,"correct the heading")
				print("Sight ",onset," ",s.tick," ",label)
			for e in route.events:
				if e.eventType=="alertDelivered" and s.player.surface=="22":reports+=1
				if e.eventType=="transitPriority":shut=s.tick
				if e.eventType=="nodeRestored" and e.primaryId=="74":restored=s.tick
		check([shut,restored,reports]==([1010,1130,0] if onset==921 else [0,0,12]),"crossing facts")
		view.free()
	if not failed:print("PASS R6 alignment")
	quit(1 if failed else 0)
