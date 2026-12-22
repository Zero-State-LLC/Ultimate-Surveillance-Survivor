extends SceneTree
## A02/A06. Card text and geometry only. Use the branch, weapon and checkpoint
## fixtures for actual effect resolution and native captures for legibility.
const Choices := preload("res://choices.gd")
const Info := preload("res://overlay.gd")
const Large := preload("res://large.gd")
var failed := false


func _initialize():
	call_deferred("_test")


func check(ok: bool, message: String):
	if not ok:
		print("FAIL ",message)
		failed = true


func contains_fact(copy: String, fact: String) -> bool:
	if not fact.left(1).is_valid_int():
		return fact in copy
	var escaped := fact.replace(".", "\\.")
	return RegEx.create_from_string("(?<![0-9.])"+escaped+"(?![0-9]|[.][0-9])").search(copy) != null


func _test():
	check(not contains_fact("120 Exposure","12"), "wrong threshold admitted")
	check(not contains_fact("12.5 Exposure","12"), "fractional threshold admitted")
	check(not contains_fact("0.3 s","3 s"), "wrong decimal admitted")
	# Independent player units from gameplay-v3.json at 60 Hz. Check facts,
	# not exact sentences or punctuation. Cover every offered ID.
	var facts := {
		"signalJammer":["35%", "25%", "3 s", "12", "Exposure", "Sync"],
		"ricochetPulse":["Camera", "5 m", "5 damage", "Sync", "alerted"],
		"ghostStep":["Camera", "0.5 s", "Sync"],
		"deadAir":["Exposure", "0.6 s", "4 s"],
		"shortMemory":["0.5 s", "240", "Exposure", "0.3 s", "Field Discipline"],
		"longWire":["5 m", "8 m"],
		"closedCircuit":["bounce"],
		"longFade":["Camera", "0.8 s", "1 s"],
		"slipstream":["0.9 s", "0.7 s", "Quick Recovery"],
		"vitality":["20 max HP", "20 HP"],
		"quickRecovery":["0.2 s", "0.7 s"],
		"fieldDiscipline":["0.2 s", "0.3 s", "Exposure"],
		"kineticCadence":["0.05 s"],
		"breachGuard":["3 s"],
		"tacticalReserve":["12 HP", "contract"],
		"heal":["20 HP"]
	}
	var large := Large.new()
	root.add_child(large)
	for id in Choices.PATHS:
		check(id in facts, "missing branch "+id)
		for path in Choices.PATHS[id]:
			check(path in facts, "missing specialization "+path)
	for id in Choices.PERKS + ["heal"]:
		check(id in facts, "missing reward "+id)
	for id in facts:
		var copy := Choices.description(id)
		check(not Choices.title(id).is_empty() and not copy.is_empty(), "missing "+id)
		check(" tick" not in copy.to_lower(), "simulation time on "+id)
		for fact in facts[id]:
			check(contains_fact(copy, fact), id+" missing "+fact)
		_measure(id,copy,large)
	large.free()
	print("FAIL choice cards" if failed else "PASS choice cards")
	quit(int(failed))


func _measure(id: String, copy: String, large: Control):
	# Ask the actual reflowed view for its Label, not an estimated character cap.
	var frame := {"terminal":"", "checkpoint":{"clears":3}, "build":{"pending":"optional","options":[id]}}
	large.present(frame,false,false,{},0,"",{},false)
	var found := false
	for label in large.find_children("*","Label",true,false):
		if label.text != copy or not label.is_visible_in_tree():
			continue
		found = true
		_fit(id,label)
		var px: int = label.get_theme_font_size("font_size")
		var font: Font = label.get_theme_font("font")
		var size := font.get_multiline_string_size(copy,HORIZONTAL_ALIGNMENT_CENTER,label.size.x,px)
		check(size.x<=label.size.x-64,"English text reaches the edge "+id+" "+str(size.x))
		# One synthetic expansion sample, not a translated or rendered locale.
		label.text = copy+" "+copy.left(ceili(copy.length()*0.5))
		_fit(id+" +50%",label)
		label.text = copy
	check(found, "enlarged description "+id)


func _fit(id: String, label: Label):
	# Overlay draws the description at y+83 in the 132 px card.
	var font := ThemeDB.fallback_font
	var size := font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,1255,23)
	var bottom := 83 - font.get_ascent(23) + size.y
	check(size.x <= 1255 and bottom <= Info.offer_rect(0,false).size.y, "standard card "+id)
	var bounds := Info.offer_rect(0,true)
	check(bounds.encloses(label.get_global_rect()), "enlarged card "+id)
	check(label.get_line_count() <= label.get_visible_line_count(), "hidden lines "+id)
	var face := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	var actual := face.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,label.size.x,px)
	check(actual.x <= label.size.x and actual.y <= label.size.y, "enlarged text "+id)
