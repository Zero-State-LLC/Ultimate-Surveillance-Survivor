extends SceneTree
## U-10 A06/A09. Player-facing cues in the practice study.
var large := preload("res://large.gd").new()
var failed := false

func _initialize():
	call_deferred("_test")

func check(ok: bool, why: String):
	if not ok:
		print("FAIL ",why)
		failed = true

func screen(expected: Array):
	var text := ""
	var occupied := []
	for label in large.get_children():
		if not label.visible:
			continue
		var bounds: Rect2 = label.get_global_rect()
		var px: int = label.get_theme_font_size("font_size")
		check(px >= 36,"small type "+label.text)
		check(Rect2(0,0,1920,1080).encloses(bounds),"offscreen "+label.text)
		for prior in occupied:
			check(not bounds.intersects(prior),"overlap "+label.text)
		occupied.append(bounds)
		text += label.text+"\n"
	for word in expected:
		check(word in text,"missing "+word)

func _test():
	root.add_child(large)
	var setup := {"kit":0,"difficulty":1,"workshop":false,"contracts":true}
	large.present({},false,true,setup,0,"",{},false)
	screen(["Contracts","X","Start"])
	var route := preload("res://route.gd").new()
	check(route.contracts("20261212","chorus","assist"),"practice")
	var slots := {}
	for slot in route.world.recipe.slots:
		slots[slot.kind] = slot
	var frame := route.state
	var net := preload("res://signals.gd").new()
	var overlay := preload("res://overlay.gd").new()
	var c: Dictionary = frame.contracts
	c.hold = 120
	var before := frame.duplicate(true)
	net.present(frame,[],false,false)
	var text := net.captions()
	check("Cache" in text.checkpoint and "2.0" in text.checkpoint,"cache progress")
	check("Defeat" not in text.checkpoint,"no workshop scoring")
	overlay.layout = route.world.recipe
	overlay.set_view(frame,"",false,false,false)
	check(overlay.contract_goal() == slots.cache,"initial core marker")
	check(frame == before,"mutated snapshot")
	c.merge({"core":"pulse","target":slots.pulse,"hold":0,"cleared":["cache"]},true)
	check("Pulse" in net.captions().checkpoint,"enter pulse")
	var ramp := overlay.contract_goal()
	check(ramp.kind == "ramp" and ramp.x == -16384 and ramp.z == 6144,"route south to Transit")
	frame.player.surface = "31"
	ramp = overlay.contract_goal()
	check(ramp.kind == "ramp" and ramp.z == 10240,"cross ramp")
	frame.player.surface = slots.cache.surface
	frame.gates.append("restore")
	ramp = overlay.contract_goal()
	check(ramp.kind == "ramp" and ramp.x == -10240 and ramp.z == 0,"unlocked shortcut")
	frame.player.surface = slots.pulse.surface
	c.merge({"waves":2,"waveActive":true},true)
	check("2/3" in net.captions().checkpoint and overlay.contract_goal().is_empty(),"wave in progress")
	frame.director.wave = {"id":"129","number":2,"surface":slots.pulse.surface}
	frame.pulse.enemies = [{"id":"129","kind":"relayWarden","x":0,"y":512,"z":4608,"hp":8}]
	check(overlay.contract_goal().get("z") == 4608 and "Warden" in net.captions().checkpoint,"find wave guard")
	frame.pulse.enemies.clear()
	frame.player.surface = slots.cache.surface
	c.waveActive = false
	check("Return" in net.captions().checkpoint and not overlay.contract_goal().is_empty(),"return for next wave")
	frame.player.surface = slots.disrupt.surface
	c.merge({"core":"disrupt","target":slots.disrupt,"hold":60,"cleared":["cache","pulse"]},true)
	large.present(frame,false,false,{},0,"",net.captions(),false)
	screen(["Relay "+slots.disrupt.target,"1.0 / 2.0 s","Hold E"])
	c.merge({"core":"done","target":{},"cleared":["cache","pulse","disrupt"]},true)
	check("Core complete" in net.captions().checkpoint and overlay.contract_goal().is_empty(),"all clear")
	large.present(frame,false,false,{},0,"",net.captions(),false)
	screen(["Token","20 s","Y   Accept","J   Decline"])
	net.present(frame,[],true,false)
	large.present(frame,false,true,{},0,"",net.captions(),false)
	screen(["L3   Accept","B   Decline"])
	c.merge({"core":"disrupt","target":slots.disrupt,"side":"rescue",
		"sideState":"active","remaining":61,"sideTarget":slots.refuge},true)
	large.present(frame,false,true,{},0,"Damage",net.captions(),false)
	screen(["Rescue","refuge","1.1 s","Relay","Damage"])
	frame.player.surface = slots.refuge.surface
	check(overlay.contract_goal() == slots.refuge,"rescue route")
	frame.player.surface = slots.disrupt.surface
	for outcome in ["failed","declined","complete"]:
		c.sideState = outcome
		large.present(frame,false,true,{},0,"",net.captions(),false)
		screen(["Rescue",outcome,"Relay"])
		check(overlay.contract_goal() == slots.disrupt,"return to core after "+outcome)
	c.merge({"side":"restore","sideState":"available","sideTarget":slots.restore,
		"history":{"token":"declined","rescue":"failed"}},true)
	large.present(frame,false,true,{},0,"",net.captions(),false)
	screen(["Rescue failed","Restore","Accept"])
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.7
	check(font.get_string_size(net.captions().side,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x <= 686,"normal side width")
	c.side = ""
	c.history.restore = "complete"
	large.present(frame,false,true,{},0,"",net.captions(),false)
	screen(["Token declined","Rescue failed","Restore complete"])
	frame.build.pending = "optional"
	frame.build.options = ["heal","fieldDiscipline"]
	large.present(frame,false,true,{},0,"",{},false)
	screen(["Choose a reward","Heal 20 HP now, up to max HP.","Field Discipline"])
	net.free()
	overlay.free()
	if not failed:
		print("PASS contract HUD")
	quit(int(failed))
