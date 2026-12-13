extends SceneTree
## Public command tape. All travel follows the ramp centre lines at walking speed.
const Route := preload("res://route.gd")
var r := Route.new()
var picks := []
var waves := []
var tape := HashingContext.new()
var healed := false

func leg(x: int,z: int,decision := "",wait := 0,interact := false) -> bool:
	for i in 1900:
		var p: Dictionary = r.state.player
		var dx: int = x*256-p.x
		var dz: int = z*256-p.z
		var choice = null
		var hp: int = r.state.pulse.hp
		if r.state.contracts.core == "done" and r.state.build.options.any(func(item): return item in ["breachGuard","tacticalReserve"]):
			return false
		if r.state.build.pending:
			choice = r.state.build.options.front()
			if r.state.build.pending == "specialization":
				choice = "deadAir"
			if r.state.build.pending == "optional" and hp > 85:
				choice = r.state.build.options.back()
			picks.append(choice)
		elif abs(dx)<16 and abs(dz)<16:
			if wait <= 0 and not decision:
				return true
			wait -= 1
		var cmd := {"moveX":signi(dx)*127 if abs(dx)>=16 and not choice else 0,
			"moveZ":signi(dz)*127 if abs(dz)>=16 and not choice else 0,
			"dodge":false,"interact":interact and not choice,"targetCycle":false,"choiceId":choice}
		var tick := r.clock()
		if not r.move(cmd,decision) or r.clock() != tick + int(choice == null):
			return false
		decision = ""
		if choice == "heal":
			healed = hp < 100 and r.state.pulse.hp == mini(100,hp+20)
		for e in r.events:
			if e.eventType == "waveRequested":
				if waves and r.clock()-waves.back()<180:
					return false
				waves.append(r.clock())
		tape.update(JSON.stringify(r.events).to_utf8_buffer())
	return false

func play() -> bool:
	if not r.contracts("20261212","chorus","assist") or r.state.gates != ["open"]:
		return false
	for segment in [[-64,0,"",240],[-64,64,"accept"],[0,64],[0,0,"",950],
			[-8,0],[0,0,"accept"],[0,64],[-8,64],[0,64],[0,57,"accept"],
			[0,0],[64,0],[64,6,"",260,true]]:
		if not leg.callv(segment):
			return false
	var c: Dictionary = r.state.contracts
	return c.cleared == ["cache","pulse","disrupt"] and c.core == "done" and waves.size()==3 \
		and c.history == {"token":"complete","rescue":"complete","restore":"complete"} \
		and r.state.gates == ["open","restore"] and healed and picks.size()==6 \
		and r.state.build.milestones==1 and r.state.build.perks.size()==3

func _initialize():
	tape.start(HashingContext.HASH_SHA256)
	if not play():
		print("FAIL route ",r.clock()," ",picks," ",waves," ",r.state.get("contracts"))
		quit(1)
		return
	var summary := str(r.clock()," ",waves," ",picks," ",tape.finish().hex_encode()," ",r.kernel.digest())
	tape.start(HashingContext.HASH_SHA256)
	if not failure():
		print("FAIL expiry ",r.state.terminal," ",r.state.player," ",r.clock()," ",picks," ",r.state.contracts)
		quit(1)
		return
	print("PASS district contracts ",summary," expiry ",r.clock()," ",tape.finish().hex_encode()," ",r.kernel.digest())
	quit()

func failure() -> bool:
	r = Route.new()
	picks.clear()
	waves.clear()
	if not r.contracts("20261212","chorus","assist"):
		return false
	for segment in [[-64,0,"accept",450],[-64,64],[0,64],[0,0,"",890],[64,0],[64,6,"",280,true]]:
		if not leg.callv(segment):
			return false
	return r.state.contracts.history == {"token":"failed"} and r.state.contracts.core == "done" and picks.size()==3
