extends SceneTree
## U-09 A06. Workshop captions consume snapshots, including transient status boundaries.
var hud := preload("res://signals.gd").new()

func _initialize():
	var route := preload("res://route.gd").new()
	if not route.workshop("20261212","chorus","assist"):
		return fail("workshop")
	var state := route.state
	hud.present(state,[],false,false)
	var text := hud.captions()
	var progress: String = text.get("checkpoint","")
	if not ("0/2" in progress and "Defeat +1" in progress and "First disable +2" in progress):
		return fail("checkpoint scoring")
	state.checkpoint.merge({"progress":1,"goal":3,"clears":4},true)
	state.build.branch = "signalJammer"
	state.build.specialization = "deadAir"
	state.build.perks = ["breachGuard","fieldDiscipline"]
	state.nodes.suppressionTicks = 240
	state.contact.jammer = {"attenuated":17}
	hud.present(state,[],true,false)
	text = hud.captions()
	if "1/3" not in text.checkpoint or "Signal Jammer" not in text.get("path","") or "Dead Air" not in text.path:
		return fail("specialization")
	if "Breach Guard" not in text.perks or "Field Discipline" not in text.perks:
		return fail("owned perks")
	if "17 Exposure blocked" not in text.effect or "Hold RB  1 s" not in text.action or "Suppress 4 s" not in text.action:
		return fail("jammer")
	state.build.perks = ["tacticalReserve","fieldDiscipline","quickRecovery","kineticCadence"]
	hud.present(state,[],true,false)
	var rows: Array = hud.captions().get("perkRows",[])
	if rows.size()!=2 or rows.any(func(row): return hud.bold.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>360):
		return fail("four perks must fit within the standard panel")
	state.contact.erase("jammer")
	state.build.branch = "ghostStep"
	state.build.specialization = "longFade"
	state.nodes.suppressionTicks = 120
	state.tick = 60
	state.contact.ghost = {"concealedUntil":108,"decoy":{"x":0,"z":0,"surface":state.player.surface,"expiresTick":120}}
	state.pulse.guardedUntil = 120
	hud.present(state,[],false,false)
	text = hud.captions()
	if not ("Concealed" in text.effect and "Decoy" in text.effect and "Guard" in text.effect):
		return fail("combined effects")
	state.tick = 108
	hud.present(state,[],false,false)
	if "Concealed" in hud.captions().effect or "Decoy" not in hud.captions().effect:
		return fail("concealment expiry")
	state.tick = 120
	hud.present(state,[],false,false)
	if "Practice setup" not in hud.captions().effect:
		return fail("stale effects")
	if not route.patrol("20261212","chorus","assist"):
		return fail("patrol")
	hud.present(route.state,[],false,false)
	if hud.captions().has("checkpoint"):
		return fail("workshop cues in patrol")
	print("PASS workshop cues")
	hud.free()
	quit()

func fail(why: String):
	print("FAIL ",why)
	hud.free()
	quit(1)
