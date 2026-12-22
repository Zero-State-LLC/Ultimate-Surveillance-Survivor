extends SceneTree
## SDK-P2 · use the public operation and step path. Never change live state.
const City := preload("res://sdk_city.gd")
const Route := preload("res://route.gd")
const Pilot := preload("res://world_pilot.gd")
const GRAPH := ["cache","pulse","disrupt","daemonEngaged","daemonPhase2","daemonPhase3",
	"courtUnlocked","moderateEngaged","moderatePhase2","moderatePhase3","extractionArmed","studyEnded"]
const SEED := "20261212"
var route := Route.new()
var accepted := 0


func _play(mode: String, city: Dictionary) -> Dictionary:
	if not route.custom_operation(mode,SEED,"chorus","assist",city):
		return {}
	var pilot := Pilot.new()
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var graph := []
	var initial := route.kernel.digest()
	var frames := 0
	accepted = 0
	for frame in 15000:
		if route.complete():
			break
		if not pilot.advance(route) or accepted != frame+1:
			print("frame rejected ",mode," ",frame)
			return {}
		frames += 1
		if route.events:
			trace.update(JSON.stringify(route.events).to_utf8_buffer())
		for event in route.events:
			match event.eventType:
				"coreComplete":
					graph.append(event.payload.objective)
				"daemonPhase","moderatePhase":
					graph.append(event.eventType+str(event.payload.fact.phase))
				"daemonEngaged","moderateEngaged","courtUnlocked","extractionArmed","studyEnded":
					graph.append(event.eventType)
	var state := route.state
	var jobs := {"token":"failed"} if mode == "quick" else {"token":"complete","rescue":"complete","restore":"complete"}
	if state.terminal != "extracted" or not state.extraction.won or state.pulse.hp <= 0 \
			or state.extraction.active != "phoenixSteps" or state.player.surface != "27" \
			or state.contracts.history != jobs or state.extraction.routes.size() != (1 if mode == "quick" else 3) \
			or state.daemon.status != "defeated" or state.moderate.status != "defeated" or graph != GRAPH:
		print("incomplete ",mode," ",state.tick," ",state.terminal," ",state.player," ",state.contracts.history," ",graph)
		return {}
	return {"tick":state.tick,"frames":frames,"hp":state.pulse.hp,"jobs":state.contracts.history,
		"initial":initial,"digest":route.kernel.digest(),"events":trace.finish().hex_encode()}


func _defeat(mode: String, city: Dictionary) -> bool:
	if not route.custom_operation(mode,SEED,"civicPulse","hard",city):
		return false
	var initial := route.kernel.digest()
	var cmd := {"moveX":0,"moveZ":0,"dodge":false,"targetCycle":false,"interact":false,"choiceId":null}
	for i in 3000:
		cmd.moveZ = -127 if i < 50 else 0
		if not route.move(cmd):
			return false
		if route.complete():
			break
	if route.state.terminal != "death" or route.state.pulse.hp != 0 or not route.state.pulse.lastDamage or route.move(cmd):
		return false
	print(mode," death ",route.clock()," ",route.kernel.digest())
	return route.custom_operation(mode,SEED,"civicPulse","hard",city) and initial == route.kernel.digest() \
		and not route.events and not route.complete() and route.clock() == 0


func _initialize():
	var args := OS.get_cmdline_user_args()
	var layout := args[0] if args else "harbor"
	route.accepted.connect(func(_command,_decision): accepted += 1)
	for mode in ["quick","standard"]:
		var city := City.template(layout)
		if not _defeat(mode,city):
			print("FAIL SDK city defeat/retry ",mode," ",route.clock()," ",route.state.terminal," ",route.state.pulse.hp)
			quit(1)
			return
		var result := _play(mode,city)
		# Reuse the same live Route and change every decorative dimension.
		city.theme = "moss"
		for d in city.districts:
			d.name = "West "+d.name
			d.facade = "brick" if d.facade == "steel" else "steel"
		if not result or _play(mode,city) != result:
			print("FAIL SDK city run ",mode)
			quit(1)
			return
		print(mode," ",JSON.stringify(result))
	print("PASS SDK city run")
	quit()
