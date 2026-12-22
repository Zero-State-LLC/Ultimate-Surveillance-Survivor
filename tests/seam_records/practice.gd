extends SceneTree
## R1 · A02 A11–13 A20. Original accepted inputs. Fresh isolated Civic profile.
const Archive := preload("res://archive.gd")
const Journal := preload("res://journal.gd")
const Route := preload("res://route.gd")
const Tape := preload("res://tape.gd")
const Playback := preload("res://playback.gd")
const DATE := "2026-12-13"
const STEP := {"moveX":0,"moveZ":0,"dodge":false,"interact":false,"targetCycle":false,"choiceId":null}
var game
var polls := 0

func _initialize():
	check.call_deferred()

# Walk to the cache, take Jammer and walk into Transit. Wait for the fatal hit.
func advance(route: Route) -> bool:
	var command := STEP.duplicate()
	if route.state.build.pending:
		command.choiceId = "signalJammer"
	elif route.clock()<106:
		command.moveX = 127
	elif route.clock()>=346 and route.clock()<1200:
		command.moveZ = 127
	return route.move(command)

func press(key: int, pad := false):
	for down in [true,false]:
		var event
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = key
		else:
			event = InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	game._physics_process(1.0/60)

func run(mode: String, pad: bool) -> bool:
	if not game.home.visible:
		return false
	# Home retains the previous menu selection when a run ends.
	if mode=="standard":
		press(KEY_DOWN)
		press(KEY_DOWN)
	else:
		press(KEY_UP)
	press(KEY_ENTER)
	press(KEY_ENTER)
	var route: Route = game.course
	var journal: Journal = game.journal
	if game.operation!=mode or not journal.eligible:
		return false
	var approach := ""
	while not route.complete() and route.clock()<4000:
		if not advance(route):
			return false
		if route.clock()==667:
			approach = route.kernel.digest()
	if route.state.terminal!="death" or route.clock()!=(2852 if mode=="standard" else 3173) or journal.last.outcome!="death":
		print("Unexpected death ",mode," ",route.clock()," ",route.state.identity)
		return false
	var store := Archive.new()
	var saved := store.load()
	print("Loss ",mode," ",journal.last.stateDigest," ",journal.last.eventsDigest)
	if not journal.status(pad).begins_with("L3" if pad else "J") or "Practice last fight" not in journal.status(pad):
		print("Missing defeat prompt ",journal.status(pad))
		return false
	press(JOY_BUTTON_LEFT_STICK if pad else KEY_J,pad)
	if not journal.busy() or "Preparing practice" not in journal.status(pad):
		return false
	while journal.busy():
		await process_frame
		game._physics_process(1.0/60)
	var prefix: Route = game.course
	if not game.rehearsal or not game.gate.paused or journal.eligible or not journal.positions.is_empty():
		print("Unsafe practice entry")
		return false
	if "FIGHT PRACTICE" not in game.info.run_label or "UNRANKED" not in game.info.run_label:
		print("Wrong label ",game.info.run_label)
		return false
	if prefix.clock()!=667 or prefix.kernel.digest()!=approach:
		return false
	if prefix.state.player.surface!="31" or prefix.state.build.branch!="signalJammer" or prefix.state.pulse.hp!=91:
		return false
	print("Practice ",mode," ",prefix.clock()," ",prefix.kernel.digest())
	game._physics_process(1.0/60)
	press(JOY_BUTTON_START if pad else KEY_ESCAPE,pad)
	if game.gate.paused or prefix.clock()!=667:
		return false
	while not prefix.complete() and prefix.clock()<4000:
		if not advance(prefix):
			return false
	if prefix.kernel.digest()!=route.kernel.digest() or journal.busy() or not store.current() or store.load()!=saved:
		return false
	press(JOY_BUTTON_Y if pad else KEY_R,pad)
	if game.rehearsal or not journal.eligible or game.course.clock()!=0 or game.course.state.identity!=route.state.identity:
		return false
	press(KEY_ESCAPE)
	press(KEY_HOME)
	return game.home.visible and store.load()==saved

func cancel_after_approach() -> bool:
	polls += 1
	return polls>=23

func rejected(record: Dictionary, wire: String) -> bool:
	if Playback.verify(record,wire) or Playback.resume_court(record,wire,667):
		return false
	if Playback.resume_missed(record,wire.left(-1)) or Playback.resume_missed(record,wire,cancel_after_approach) or polls!=23:
		return false
	# The final dodge changes the suffix but preserves the full prefix under test.
	var payload := wire.substr(Tape.HEADER).left(-2)+"01"
	var changed := "UT2:"+("UT2:"+payload).sha256_text()+":"+payload
	if not Tape.decode(changed,true) or Playback.resume_missed(record,changed):
		return false
	var edited := record.duplicate(true)
	edited.incident.hit.amount += 1
	return not Playback.resume_missed(edited,wire)

func guard() -> bool:
	var journal := Journal.new()
	var route := Route.new()
	if not route.operation("quick","20261212","civicPulse","normal",false,true):
		return false
	journal.begin(route,DATE,true)
	var tape := Tape.new(true)
	route.accepted.connect(tape.append)
	var earlier := ""
	while not route.complete() and route.clock()<4000:
		var command := STEP.duplicate()
		command.moveX = 127 if route.clock()==0 else 0
		if not route.move(command):
			return false
		if route.clock()==2380:
			earlier = route.kernel.digest()
	route.accepted.disconnect(tape.append)
	if route.clock()!=2980 or route.state.terminal!="death" or not rejected(journal.last,tape.encode()):
		return false
	var prefix: Variant = Playback.resume_missed(journal.last,tape.encode())
	if not prefix or prefix.clock()!=2380 or prefix.kernel.digest()!=earlier:
		return false
	print("Practice Residential ",prefix.clock()," ",prefix.kernel.digest())
	print("Loss Residential ",journal.last.stateDigest," ",journal.last.eventsDigest)

	# While verification runs, another writer changes the profile generation.
	var store := Archive.new()
	var prefs := {"enlarged":true}
	journal.rehearse()
	if not journal.busy() or not Journal.new().save_preference("settings",prefs):
		journal.leave(route)
		return false
	while journal.busy():
		if journal.poll():
			return false
		await process_frame
	if journal.message!="Profile changed" or journal.has_missed_fight():
		print("Stale practice ",journal.message)
		return false
	journal.leave(route)
	if not route.operation("daily","7690812252781183953","civicPulse","normal",false,true):
		return false
	journal.begin(route,DATE,true)
	tape = Tape.new(true)
	route.accepted.connect(tape.append)
	while not route.complete() and route.clock()<4000:
		if not advance(route):
			return false
	journal.rehearse()
	var blocked: bool = route.state.terminal=="death" and not journal.busy() and not journal.has_missed_fight()
	journal.leave(route)
	return blocked and not Playback.resume_missed(journal.last,tape.encode()) and store.load().preferences.get("settings")==prefs

## Crossing onto a later bridge while dodging must not send the player back
## through an entire earlier district on the next attempt.
func bridge() -> bool:
	var route := Route.new()
	var receipt := preload("res://receipt.gd").new()
	var tape := Tape.new(true)
	if not route.operation("standard","20261212","civicPulse","normal",false,true) or not receipt.begin(route.state,DATE):
		return false
	route.accepted.connect(tape.append)
	var path := [[-64,0],[-64,64],[0,64]]
	var dashed := false
	var approach := ""
	while not route.complete() and route.clock() < 4600:
		var state: Dictionary = route.state
		var cmd := STEP.duplicate()
		if state.build.pending:
			cmd.choiceId = "ghostStep" if "ghostStep" in state.build.options else state.build.options[0]
		elif path:
			var p: Dictionary = state.player
			var dx: int = path[0][0]*256-p.x
			var dz: int = path[0][1]*256-p.z
			if absi(dx)>16:
				cmd.moveX = signi(dx)*127
				if not dashed and p.surface=="22" and p.x>=-42*256:
					cmd.dodge = true
					dashed = true
			elif absi(dz)>16:
				cmd.moveZ = signi(dz)*127
			elif path.size()<3 or "cache" in state.gates or state.contracts.core!="cache":
				path.pop_front()
		if not route.move(cmd) or not receipt.observe(route.state,route.events):
			return false
		if route.clock()==1477 and (route.state.player.surface!="33" or route.state.player.dodgeTicks!=10):
			return false
		if route.clock()==1487:
			approach = route.kernel.digest()
	var record := receipt.finish(route.kernel.digest())
	if route.clock()!=4533 or route.state.terminal!="death" or not record:
		return false
	var prefix: Variant = Playback.resume_missed(record,tape.encode())
	if not prefix or prefix.clock()!=1487 or prefix.kernel.digest()!=approach:
		print("Wrong bridge ",prefix.clock() if prefix else -1)
		return false
	print("Practice Service ",prefix.clock()," ",approach)
	print("Loss Service ",record.stateDigest," ",record.eventsDigest)
	return true

func check():
	var store := Archive.new()
	if not OS.get_cmdline_user_args().has("--civic-seam") or not store.load() or store.status != "fresh":
		quit(1)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.utc = func(): return DATE
	var ok := await run("standard",false) and await run("quick",true)
	await game.silence()
	if ok:
		ok = await guard()
	if ok:
		ok = bridge()
	print("PASS Civic practice" if ok else "FAIL Civic practice")
	quit(0 if ok else 1)
