extends "attempt.gd"
## U-21. Matched tactical variant of Standard Normal blackout.
## Same kit, branch, specialization, seed, difficulty and exit as baseline.

func plan():
	if policy!="blackout":
		path.clear()
		return
	path.append([-64,0,"cache"])
	cameras(-64,0)
	path.append([-64,64,"walk"])
	cameras(-64,64)
	path.append([0,64,"walk"])
	cameras(0,64)
	path.append([0,0,"pulse"])
	cameras(0,0)
	# Take both jobs on a return trip before entering Grid Junction.
	path.append_array([[-8,0,"rescue"],[0,0,"walk"],[0,64,"walk"],[-8,64,"walk"],
		[0,64,"restore"],[0,57,"walk"],[0,0,"walk"]])
	# Open the Court before sweeping the two Grid cameras.
	path.append_array([[64,0,"walk"],[64,6,"disrupt"],[64,0,"walk"],[72,0,"daemon"],[64,0,"walk"]])
	cameras(64,0)
	path.append([128,0,"moderate"])
	cameras(128,0)
	path.append_array([[176,0,"walk"],[176,-14,"walk"],[192,-14,"walk"]])
	cameras(192,0)
	path.append([192,0,"exit"])


func advance() -> bool:
	if not path:
		return false
	var s := route.state
	var p: Dictionary = s.player
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	if s.build.pending:
		if s.build.pending=="optional" and s.pulse.hp+20<=s.pulse.maxHp:
			cmd.choiceId = "heal"
			return route.move(cmd)
		return choice(s,cmd)
	var job: Dictionary = s.contracts
	var decision := ""
	var goal: Array = path[0]
	var action: String = goal[2]
	if job.sideState=="available":
		if (job.side=="token" and goal[1]==64) or job.side==action:
			decision = "accept"
	var dx: int = goal[0]*256-p.x
	var dz: int = goal[1]*256-p.z
	if absi(dx)>16:
		cmd.moveX = signi(dx)*127
	elif absi(dz)>16:
		cmd.moveZ = signi(dz)*127
	else:
		match action:
			"walk","rescue","restore":
				path.pop_front()
			"cache","pulse","disrupt":
				if job.core!=action:
					path.pop_front()
				elif action=="disrupt":
					cmd.interact = true
			"destroy":
				if s.nodes.targetId:
					cmd.interact = true
					cmd.targetCycle = true
				else:
					path.pop_front()
			"daemon","moderate":
				if action in s.gates:
					path.pop_front()
	# Sidestep while defending a waypoint. Stay on the bridge axis
	# during long crossings to avoid snagging a curb.
	if action in ["pulse","daemon","moderate","destroy","disrupt"] and absi(dx)<512:
		evade(s,cmd)
	if action=="daemon" and s.get("daemon",{}).get("relayOpen",false):
		cmd.interact = true
	return route.move(cmd,decision)
