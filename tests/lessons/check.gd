extends SceneTree
## U-19. Play a Quick lesson including a deliberate brush with the first field.
const Lessons := preload("res://lessons.gd")
var coach := Lessons.new()
var route := preload("res://route.gd").new()
var appeal := preload("res://appeal.gd").new()


const SUBJECTS := ["Camera contact","Contact broken","Cache","Sync ready","Sync spent","Jammer",
	"Pulse zone","three waves","marked Relay","Daemon","Moderate","Extraction is open",
	"extraction ring","Extraction complete"]
var witnessed := {}
var last := ""


func inspect_step() -> bool:
	var s := route.state
	var before := route.events.duplicate(true)
	coach.observe(s,route.events)
	var text := coach.hint(s,false)
	var pad := coach.hint(s,true)
	if route.events!=before or s!=route.kernel.snapshot():
		return false
	if not s.tick and not (text.contains("WASD") and pad.contains("Left stick")):
		return false
	if text.contains("Space") and not pad.contains("tap A") and not pad.contains("Tap A"):
		return false
	if text.contains("Hold E") and not pad.contains("Hold RB"):
		return false
	if text.contains("Sync ready")!=s.pulse.sync or text.contains("extraction ring")!=(s.extraction.hold>0 and not s.terminal):
		return false
	if text.contains("Camera contact")!=s.contact.cameras.any(func(c): return c.contact):
		return false
	for copy in [text,pad]:
		var lines: PackedStringArray = copy.split("\n")
		if lines.size()>2 or copy.is_empty() or lines[0].length()>46 or lines[-1].length()>46:
			print("Oversize ",copy)
			return false
	if text!=last:
		print(s.tick," ",text.replace("\n"," "))
		last = text
		for subject in SUBJECTS:
			if text.contains(subject):
				witnessed[subject] = true
	if s.build.pending:
		if not text.contains("Enter") or not coach.hint(s,true).contains("A confirms"):
			return false
		witnessed[s.build.pending] = true
	return true


func advance() -> bool:
	var s := route.state
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	if s.build.pending:
		for pick in ["signalJammer","deadAir","vitality",s.build.options.front()]:
			if pick in s.build.options:
				cmd.choiceId = pick
				return route.move(cmd)
	if s.tick<72:
		cmd.moveZ = -127 if s.tick<54 else 127
		cmd.dodge = s.tick==54
	elif "moderate" in s.gates:
		if absi(s.player.z)>18:
			cmd.moveZ = -signi(s.player.z)*127
		elif s.player.x<192*256-20:
			cmd.moveX = 127
	elif "daemon" in s.gates:
		return appeal.advance(route)
	else:
		match s.contracts.core:
			"cache","pulse":
				if s.player.x<s.contracts.target.x-20:
					cmd.moveX = 127
			"disrupt":
				if s.player.x<s.contracts.target.x-20:
					cmd.moveX = 127
				elif s.player.z<s.contracts.target.z-20:
					cmd.moveZ = 127
				else:
					cmd.interact = true
			"done":
				if s.player.z>18:
					cmd.moveZ = -127
				elif s.player.x<72*256-20:
					cmd.moveX = 127
				cmd.interact = s.get("daemon",{}).get("relayOpen",false)
	return route.move(cmd)


func play() -> bool:
	if not route.operation("quick","20261212","chorus","assist") or not inspect_step():
		return false
	for i in 13000:
		if route.complete():
			break
		if not advance() or not inspect_step():
			return false
	for subject in SUBJECTS+["branch","specialization","perk"]:
		if not witnessed.has(subject):
			print("Missing ",subject)
			return false
	return route.state.terminal=="extracted" and route.clock()==9441


# Skip contact and dodge. A player who goes straight to the Cache still gets
# the offer, with advice tailored to their actual pick at the same tick.
func shortcut(pick: String, explanation: String) -> bool:
	if not route.operation("quick","20261212","chorus","assist"):
		return false
	coach.observe(route.state,[])
	for tick in range(1,320):
		var step := {"moveX":127 if tick<=106 else 0,"moveZ":0,"dodge":false,
			"targetCycle":false,"interact":false,"choiceId":null}
		if not route.move(step):
			return false
		coach.observe(route.state,route.events)
		if tick==1 and not coach.hint(route.state,false).contains("Space"):
			return false
	if not coach.hint(route.state,false).contains("Enter"):
		return false
	if not route.move({"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":pick}):
		return false
	coach.observe(route.state,route.events)
	return route.clock()==319 and coach.hint(route.state,false).contains(explanation)


func _initialize():
	if not play() or not shortcut("ghostStep","Ghost Step") or not shortcut("ricochetPulse","Ricochet"):
		print("FAIL lessons ",route.clock()," ",route.state.player," ",route.state.terminal)
		quit(1)
		return
	print("PASS lessons 9441 ticks, ",witnessed.size()," cues, all three branches")
	quit()
