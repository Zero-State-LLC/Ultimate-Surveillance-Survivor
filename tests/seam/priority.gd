extends SceneTree
## CS-3. Committed line before the strip, then cross and leave at walk speed.
const Route := preload("res://route.gd")

func _initialize():
	var passed := true
	for tactic in ["bait","miss","quiet","through"]:
		passed = run(tactic) and passed
	quit(0 if passed else 1)

func run(tactic: String) -> bool:
	var r := Route.new()
	if not r.operation("standard","20261212","civicPulse","normal",false,true):
		return false
	var trips := []
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var sent := 0
	var first := 0
	var hit := 0
	var restored := 0
	var entrance := 0
	var cost := 0
	var crossed := 0
	while r.clock() < 1480 and not r.complete():
		var p: Dictionary = r.state.player
		var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
		if r.state.build.pending:
			cmd.choiceId = r.state.build.options[0]
		elif r.clock() < 106:
			cmd.moveX = 127
		elif r.clock() >= 346:
			if p.surface != "22":
				cmd.moveZ = 127
			else:
				if not entrance:
					entrance = r.clock()
				var x := int(p.x)+64*256
				var z := int(p.z)-64*256
				if z < -22*256:
					cmd.moveZ = 127
				elif tactic=="quiet":
					if z < -7*256 and x<1024:
						cmd.moveX = 127
					elif z >= -7*256 and x > -1024:
						cmd.moveX = -127
					else:
						cmd.moveZ = 127
				elif not first and tactic=="bait" and x > -600:
					cmd.moveX = -127
					cmd.moveZ = 127
				elif first and tactic=="bait" and x > -1080:
					cmd.moveX = -127
					cmd.moveZ = 127
				elif first and tactic=="miss" and x > -768:
					cmd.moveX = -127
				elif first or z < -18*256 or tactic=="through":
					cmd.moveZ = 127
		if not r.move(cmd):
			return false
		if r.events:
			trace.update(JSON.stringify(r.events).to_utf8_buffer())
		for e in r.events:
			if e.eventType=="transitPriority":
				trips.append(e.tick)
				if e.secondaryId!="74" or e.payload.until!=e.tick+120 or r.state.nodes.nodes[3].integrity!=3:
					return false
			if e.eventType=="nodeRestored" and e.primaryId=="74":
				restored = e.tick
			if p.surface=="22" and e.eventType=="warning" and e.payload.kind=="cableCarCorrelator" and not first:
				first = e.tick
				print("line ",tactic," ",[e.payload.originX,e.payload.originZ,e.payload.x,e.payload.z])
			if p.surface=="22" and e.eventType=="damage" and e.secondaryId=="124":
				hit += e.payload.amount
			if p.surface=="22" and e.eventType=="alertEmitted":
				sent += 1
		if trips and r.clock()<trips[0]+120 and (r.state.contact.cameras[2].field or r.state.nodes.nodes[3].status!="suppressed"):
			return false
		if p.surface=="22" and not crossed:
			cost += int(r.state.contact.cameras[2].contact)
			if r.state.player.z >= 64*256:
				crossed = r.clock()-entrance
	print("TACTIC ",tactic," warning ",first," trip ",trips," restored ",restored," hits ",hit," reports ",sent," seen ",cost," toSeam ",crossed," ",r.kernel.digest()," ",trace.finish().hex_encode())
	if tactic=="bait":
		return trips.size()==1 and first>0 and trips[0]>first+42 and restored==trips[0]+120 and not hit and cost==0
	return not trips and (tactic!="quiet" or (cost==0 and crossed>343))
