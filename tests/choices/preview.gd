extends SceneTree
## R4. A02 A05–06 A08 A14. Check the actual enlarged picker and prediction at the public HUD seam.
const Large := preload("res://large.gd")
var failed := false

func _initialize():
	call_deferred("_run")

func check(ok: bool, msg: String):
	if not ok:
		print("FAIL ",msg)
		failed = true

func _run():
	var view := Large.new()
	root.add_child(view)
	var state := {"terminal":"","checkpoint":{"clears":1},
		"identity":{"rulesetVersion":"uss-rules-003","loadout":"afterimage"},
		"pulse":{"hp":115,"maxHp":120},"contact":{"exposure":399,"detection":"observed"},
		"build":{"pending":"branch","options":["signalJammer","ricochetPulse","ghostStep"],
			"perks":[],"branch":"","specialization":""}}
	var original := state.duplicate(true)
	var first := render(view,state,2)
	check("0 → 0.5 s" in first and "0.17 s" in first,"distinguish Camera concealment and damage immunity")
	check("2 → 3 s" in first,"indicate time gained on a shutter")
	check("Bounce targets" in first,"distinguish bounce from weapon effects")
	check("Sync" in first,"keep earning conditions")
	check(original == state,"choice preview changed kernel state")
	for row in [
		["heal","115/120 → 120/120"],["vitality","115/120 → 135/140"],
		["kineticCadence","0.43 → 0.38 s"],["longFade","0.5 → 0.8 s"],
		["deadAir","3 → 4 s"],["longWire","5 → 8 m"],["closedCircuit","Kill → Hit"],
		["breachGuard","0 → 1"],["tacticalReserve","12 HP max"],["slipstream","1.25 → 0.9 s"],
		["quickRecovery","1.25 → 1.05 s"],["fieldDiscipline","1 → 0.8 s"]]:
		state.build.options = [row[0]]
		check(row[1] in render(view,state,0),row[0])
	for perk in ["breachGuard","tacticalReserve"]:
		state.build.options = [perk]
		check("Clear a Workshop checkpoint" in render(view,state,0),"Workshop trigger "+perk)
		state.contracts = {"core":"active"}
		check("Finish a core contract" in render(view,state,0),"contract trigger "+perk)
		state.erase("contracts")
	state.pulse.hp = 120
	state.build.options = ["heal"]
	check("Already at full health" in render(view,state,0),"full health case")
	state.build.perks = ["quickRecovery","fieldDiscipline"]
	state.build.options = ["shortMemory","slipstream"]
	check("0.8 → 0.3 s" in render(view,state,0) and "1.05 → 0.7 s" in render(view,state,1),"equipped perks")
	state.build.perks.clear()
	state.build.specialization = "shortMemory"
	state.build.options = ["fieldDiscipline"]
	check("0.5 → 0.3 s" in render(view,state,0),"specialization affects perk")
	state.build.pending = ""
	state.build.specialization = ""
	for version in ["uss-rules-001","uss-rules-003"]:
		state.identity.rulesetVersion = version
		check("At 400" not in render(view,state,0,true),"mode leakage")
	state.identity.rulesetVersion = "uss-rules-002"
	state.identity.loadout = "chorus"
	state.build.branch = "signalJammer"
	var tracked := render(view,state,0,true)
	check("No new volleys" in tracked and "At 400" in tracked and "2 extra echoes" in tracked,"density pressure prediction")
	state.contact = {"exposure":400,"detection":"tracked"}
	check("At 700" in render(view,state,0,true),"tracked boundary")
	state.contact = {"exposure":700,"detection":"hunted"}
	for kit in ["afterimage","arcLoom","civicPulse","chorus"]:
		state.identity.loadout = kit
		var high := render(view,state,0,true)
		check("spirals" in high and "At 900" in high,"hunted "+kit)
	state.contact = {"exposure":840,"detection":"lockdown"}
	check("Ring ×12" in render(view,state,0,true),"latched Lockdown")
	state.identity.loadout = "civicPulse"
	check("up to 3" in render(view,state,0,true),"Lockdown beam maximum")
	state.contact = {"exposure":100,"detection":"hidden"}
	state.nodes = {"activeCameras":12,"totalCameras":14}
	check("Base weapon" not in render(view,state,0,true),"two silent Cameras unlock piercing")
	state.nodes.activeCameras = 13
	check("Base weapon" in render(view,state,0,true),"one silent Camera is insufficient")
	state.identity.loadout = "afterimage"
	state.build.branch = "ghostStep"
	check("3 m decoy" not in render(view,state,0,true) and "4 m decoy" in render(view,state,0,true),"Ghost synergy")
	state.identity.loadout = "arcLoom"
	state.build.branch = "ricochetPulse"
	check("Mark up to 1 nearby" in render(view,state,0,true),"Ricochet synergy")
	view.free()
	print("FAIL field notes" if failed else "PASS field notes")
	quit(int(failed))

func render(view: Control,state: Dictionary,cursor: int,paused := false) -> String:
	view.present(state,paused,false,{},cursor,"",{"reduced":true,"captions":true,"quality":"high"},false)
	var text := ""
	var seen := []
	for label: Label in view.find_children("*","Label",true,false):
		if not label.is_visible_in_tree():
			continue
		var bounds := label.get_global_rect()
		var px := label.get_theme_font_size("font_size")
		var font := label.get_theme_font("font")
		check(px >= 36 and Rect2(0,0,1920,1080).encloses(bounds),"label bounds "+label.text)
		check(font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,bounds.size.x,px).y <= bounds.size.y,"label height "+label.text)
		for previous in seen:
			check(not bounds.intersects(previous),"overlap "+label.text)
		seen.append(bounds)
		text += label.text+"\n"
	return text
