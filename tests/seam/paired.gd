extends SceneTree
## R3 / M3 · A03, A05–10, A12. Unscored Standard route prefixes, seed 20261212.
## Path keys are the accepted simulation clock BEFORE the command. No target
## cycling, dodge or interaction. A choice occupies a frame without a new tick.
const Contact := preload("res://contact.gd")
const Route := preload("res://route.gd")
const Roles := preload("res://roles.gd")
const Tape := preload("res://tape.gd")
const END := 1480
# Bind all five UT2 checksums, state and ordered event hashes and observed/conditional results.
const GOLD := "2acd479d57924347d64eac24e37d91d5759c7e9a1101e41259ca5241a02d83ef"
const SOUTH := Vector2i(0,127)
const WEST := Vector2i(-127,0)
const DIAGONAL := Vector2i(-127,127)
const APPROACH := {0:Vector2i(127,0),106:Vector2i.ZERO,346:SOUTH}
const PATHS := {
	# These three command prefixes match priority.gd on the pinned seed.
	"bait":{906:DIAGONAL,985:SOUTH},
	"miss":{946:WEST,986:SOUTH},
	"quiet":{906:Vector2i(127,0),960:SOUTH,1160:WEST,1267:SOUTH},
	# Shift the walk and pause by three ticks. Neither responds to a warning,
	# a strip or an alert. 'Incidental' describes the script, never human intent.
	"early":{927:DIAGONAL,1002:Vector2i.ZERO,1077:SOUTH},
	"incidental":{930:DIAGONAL,1005:Vector2i.ZERO,1080:SOUTH}
}

func _initialize():
	print("Standard 20261212 Civic Pulse + Signal Jammer. Each UT2 prefix runs three times.")
	print("entry = first Transit tick. seam = first tick at z >= 64 m. reader counts cover all of Transit through 1480.")
	print("on = accepted game. off = unscored Contact counterfactual, removing only T1 suppression.")
	print("Anchors, build, combat and Sync eligibility stay fixed. No alternate AI or win prediction.")
	print("hops = [tick,event,source,sequence,hop,from,to,due]. Delivery alone does not imply pursuit.")
	print("warnings = [tick,id,first travel,projected across T1]. shots = [launch,impact,id,damage].")
	var rows := []
	for tactic in PATHS:
		var row := measure(tactic)
		print("PAIR ",tactic," ",JSON.stringify(row))
		if not row or not validate(tactic,row):
			print("FAIL Civic paired ",tactic)
			quit(1)
			return
		rows.append(row)
	var digest := JSON.stringify(rows).sha256_text()
	if digest!=GOLD:
		print("FAIL paired digests ",digest)
		quit(1)
		return
	print("PASS Civic paired ",digest)
	quit()


func measure(tactic: String) -> Dictionary:
	var r := Route.new()
	if not r.operation("standard","20261212","civicPulse","normal",false,true):
		return {}
	var tape := Tape.new(true)
	r.accepted.connect(tape.append)
	var trace := HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var axes := Vector2i.ZERO
	var row := {"source":"","arrival":0,"spawn":0,"warnings":[],"trips":[],"restores":[],
		"damage":0,"entry":0,"seam":0,"death":0,"cut":[],"shots":[]}
	var launches := {}
	var control := Contact.new()
	var off := Contact.new()
	control.reset(r.world.recipe,true)
	off.reset(r.world.recipe,true)
	row.on = evidence()
	row.off = evidence()
	for frame in END+1:
		var clock := r.clock()
		axes = PATHS[tactic].get(clock,APPROACH.get(clock,axes))
		var choice: bool = not r.state.build.pending.is_empty()
		var cmd := {"moveX":0 if choice else axes.x,"moveZ":0 if choice else axes.y,
			"dodge":false,"interact":false,"targetCycle":false,"choiceId":"signalJammer" if choice else null}
		var before: Dictionary = r.state
		if not r.move(cmd):
			return {}
		if r.events:
			trace.update(JSON.stringify(r.events).to_utf8_buffer())
		if choice:
			continue
		var s: Dictionary = r.state
		if s.player.surface=="22":
			if not row.entry:
				row.entry = s.tick
			if not row.seam and s.player.z >= 64*256:
				row.seam = s.tick
		# The two timing variants leave reader 74 before the second charge.
		if tactic in ["early","incidental"] and s.player.surface=="22":
			for camera in s.contact.cameras:
				if camera.id=="74" and camera.contact!=(s.tick>=1097 and s.tick<1177):
					print("FAIL timing pair lost its common reader path on ",s.tick)
					return {}
		if not observe_combat(r,s,row,launches) or not compare(r,s,before,row,control,off):
			return {}
	if r.clock()!=END or r.complete():
		return {}
	row.state = r.kernel.digest()
	row.events = trace.finish().hex_encode()
	var wire := tape.encode()
	row.input = wire.substr(4,64)
	if not verify_prefix(wire,row):
		return {}
	# Optional private input evidence. Use only in a fresh, isolated profile.
	if "--save-paired" in OS.get_cmdline_user_args():
		var path := "user://transit-"+tactic+".ut2"
		if FileAccess.file_exists(path):
			return {}
		var file := FileAccess.open(path,FileAccess.WRITE)
		if not file or not file.store_string(wire):
			return {}
		file.close()
	return row


func observe_combat(r: Route, s: Dictionary, row: Dictionary, launches: Dictionary) -> bool:
	for e in r.events:
		var d: Dictionary = e.payload
		match e.eventType:
			"arrivalWarning","reinforcement":
				if d.get("priority",false) and d.kind=="cableCarCorrelator" and d.surface=="22" and d.cost==8:
					if e.eventType=="arrivalWarning":
						row.arrival = e.tick
					else:
						row.source = e.secondaryId
						row.spawn = e.tick
			"warning":
				if e.primaryId == row.source:
					var origin := {"x":d.originX,"z":d.originZ,"surface":d.surface}
					row.warnings.append([e.tick,d.id,d.hitTick,Roles.crossed(origin,d,r.world.recipe.strips[0])])
			"launch":
				if e.primaryId==s.player.id and e.secondaryId==row.source:
					launches[d.id] = e.tick
			"damage":
				if e.secondaryId==s.player.id and s.player.surface=="22":
					row.damage += d.amount
				if e.primaryId==s.player.id and e.secondaryId==row.source and d.kind=="civicPulse":
					row.shots.append([launches.get(d.id,-1),e.tick,d.id,d.amount])
			"defeated":
				if e.primaryId==s.player.id and e.secondaryId==row.source:
					row.death = e.tick
			"interrupted":
				if e.primaryId==row.source:
					row.cut.append([e.tick,d.id])
			"transitPriority":
				if e.primaryId!=row.source or e.secondaryId!="74" or d.stripId!="T1" or d.until!=e.tick+120:
					return false
				row.trips.append(e.tick)
			"nodeRestored":
				if e.primaryId=="74":
					row.restores.append(e.tick)
	return true


func compare(r: Route, s: Dictionary, before: Dictionary, row: Dictionary, control: Contact, off: Contact) -> bool:
	# No player node controls, other strips, boss releases or alternate
	# movement. Read status from the accepted snapshot, never write to it.
	var disabled := {}
	for node in s.nodes.nodes:
		if node.status!="active":
			disabled[node.id] = node.status
	var build: Dictionary = before.build.duplicate()
	# Sync may expire or be spent before sensing. Grants settle afterwards.
	var spent: bool = r.events.any(func(e): return e.eventType=="syncSpent")
	var held: bool = before.pulse.sync and s.tick<=before.pulse.syncUntil and not spent
	build.syncEligible = not held and s.tick>=before.pulse.grantReady
	var live := control.step(s.tick,s.player,disabled,s.pulse.fogPulse,build,r.events)
	if live.snapshot!=s.contact or hops(live.events)!=hops(r.events):
		print("FAIL Contact control diverged on ",s.tick)
		return false
	# Counterfactual only. Remove reader 74's T1 shutter for [trip,trip+120).
	var priority: bool = not row.trips.is_empty() and s.tick<row.trips[0]+120
	if disabled!=({"74":"suppressed"} if priority else {}):
		print("FAIL unexpected node status on ",s.tick)
		return false
	if priority:
		disabled.erase("74")
	var comparison := off.step(s.tick,s.player,disabled,s.pulse.fogPulse,build,r.events)
	if s.player.surface=="22":
		record(row.on,s.contact,r.events,s.tick==row.seam)
		record(row.off,comparison.snapshot,comparison.events,s.tick==row.seam)
	return true


func verify_prefix(wire: String, row: Dictionary) -> bool:
	var frames := Tape.decode(wire,true)
	if frames.size()!=END+1:
		print("FAIL incomplete UT2 prefix")
		return false
	for repeat in 2:
		var replay := Route.new()
		if not replay.operation("standard","20261212","civicPulse","normal",false,true):
			return false
		var trace := HashingContext.new()
		trace.start(HashingContext.HASH_SHA256)
		for frame in frames:
			if not replay.move(frame.command,frame.decision):
				return false
			if replay.events:
				trace.update(JSON.stringify(replay.events).to_utf8_buffer())
		if replay.clock()!=END or replay.kernel.digest()!=row.state or trace.finish().hex_encode()!=row.events:
			print("FAIL UT2 replay ",repeat+2)
			return false
	return true


func hops(events: Array) -> Array:
	var facts := []
	for e in events:
		if e.eventType in ["alertEmitted","alertDelivered","alertDropped"]:
			var d: Dictionary = e.payload
			facts.append([e.tick,e.eventType,d.source,d.sequence,d.hop,e.primaryId,e.secondaryId,d.dueTick])
	return facts


func evidence() -> Dictionary:
	return {"reader74":0,"reader75":0,"peakExposure":0,"seamExposure":0,"hops":[]}


func record(result: Dictionary, contact: Dictionary, events: Array, seam: bool):
	for c in contact.cameras:
		if c.contact and c.id in ["74","75"]:
			result["reader"+c.id] += 1
	result.peakExposure = maxi(result.peakExposure,contact.exposure)
	if seam:
		result.seamExposure = contact.exposure
	result.hops.append_array(hops(events))


func validate(tactic: String, row: Dictionary) -> bool:
	if row.arrival!=880 or row.spawn!=940 or row.source!="136" or row.damage or row.entry!=880 or not row.seam:
		return false
	var elapsed: int = row.seam-row.entry
	if row.on.reader75 or row.off.reader75 or not row.shots:
		return false
	if tactic=="bait":
		return row.trips==[1011] and row.restores==[1131] and elapsed==343 \
			and not row.on.reader74 and not row.on.hops and row.off.reader74==80 \
			and row.off.hops.size()==15 and row.off.peakExposure==248 and not row.on.peakExposure
	if tactic=="quiet":
		return elapsed==481 and not row.trips and row.on==row.off and not row.on.reader74 and not row.on.hops
	if tactic=="miss":
		return elapsed==360 and not row.trips and row.on==row.off and row.on.reader74==80 and row.on.hops.size()==15
	if elapsed!=417 or row.warnings!=[[946,"137",988,false],[1138,"145",1180,true]]:
		return false
	if tactic=="early":
		return row.shots.back()==[1135,1141,"144",10] and row.death==1141 and row.cut==[[1141,"145"]] \
			and not row.trips and not row.restores and row.on==row.off
	# Trip after contact ended. The copy already past Relay 76 still reaches
	# downstream recipients, while the newer packet dies on its first hop.
	return row.trips==[1180] and row.restores==[1300] and row.death==1215 and not row.cut \
		and row.on.reader74==80 and row.off.reader74==80 and row.on.hops.size()==12 and row.off.hops.size()==15 \
		and [1180,"alertDropped","74",3,1,"74","76",1183] in row.on.hops \
		and [1183,"alertDelivered","74",3,1,"74","76",1183] in row.off.hops \
		and [1191,"alertDelivered","74",2,3,"79","82",1191] in row.on.hops \
		and [1203,"alertDelivered","74",2,4,"82","85",1203] in row.on.hops
