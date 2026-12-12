extends SceneTree
const R := preload("res://route.gd")

func _initialize():
	var records := []
	var kits := ["civicPulse","chorus","arcLoom","afterimage"]
	var args := OS.get_cmdline_user_args()
	if args and args[0] in kits:
		kits = [args[0]]
	for kit in kits:
		var r := R.new()
		var depart := 0
		r.moderate("20261212",kit,"assist")
		while r.clock()<9500 and not r.complete() and not "daemon" in r.state.gates:
			var tick := r.clock()+1
			if r.state.contracts.core == "disrupt" and not depart and tick>3116: depart = tick
			if tick>3116: tick = 4006 if not depart else tick-depart+4007
			var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
			if r.state.build.pending:
				cmd.choiceId = r.state.build.options.front()
				if kit=="arcLoom" and "vitality" in r.state.build.options: cmd.choiceId = "vitality"
			else:
				for leg in [[106,1,0],[556,0,0],[1409,0,1],[2263,1,0],[3116,0,-1],[4006,0,0],[4859,1,0],[4939,0,1],[5219,0,0],[5299,0,-1],[5406,1,0]]:
					if tick<=leg[0]:
						cmd.moveX=leg[1]*127
						cmd.moveZ=leg[2]*127
						break
				cmd.interact = tick > 4859 and tick <=5219 or r.state.get("daemon",{}).get("relayOpen",false)
			if not r.move(cmd,"accept" if tick == 1 else ""):
				break
		if "daemon" not in r.state.gates or r.state.contracts.history != {"token":"failed"} or r.state.contact.exposure != 700:
			print("FAIL denied ",kit," ",r.clock()," ",r.state.terminal)
			quit(1)
			return
		var appeal := preload("res://appeal.gd").new()
		var start := r.clock()
		while r.clock()<start+5200 and not r.complete() and "moderate" not in r.state.gates:
			if not appeal.advance(r):
				break
		records.append([kit,r.clock(),r.state.pulse.hp,r.kernel.digest()])
		if "moderate" not in r.state.gates:
			print("FAIL ",kit," ",r.state.player," ",r.state.moderate," ",r.state.pulse.lastDamage)
			quit(1)
			return
	print("PASS Moderate kits ",records)
	quit()
