extends SceneTree
## Player-visible setup, checkpoint and recovery copy. Run against staged source or a pack.
const Info := preload("res://overlay.gd")
const Signals := preload("res://signals.gd")
var failures := 0

func check(ok: bool, where: String):
	if not ok:
		failures += 1
		print("FAIL ", where)

func _initialize():
	call_deferred("exercise")

func exercise():
	var font := ThemeDB.fallback_font
	var bold := FontVariation.new()
	bold.base_font = font
	bold.variation_embolden = 0.7
	for i in 4:
		var line: String = Info.TRAITS[i]
		check(bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x <= 990, "setup 100% "+line)
		check(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,56).x <= 1900, "setup 200% "+line)
		check(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,56).x * 1.10 <= 1920, "10% width reserve "+line)
		for item in [["3", "+5"],["alerted","4"],["0.2 s","3 m"],["alerted","3 m"]][i]:
			check(item in line,Info.NAMES[i]+" missing "+item)
		var detail := "Auto-fire    •    %d m range    •    %s" % [Info.RANGES[i],Info.BRIEF[i]]
		check(font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x <= 1890,"secondary line "+detail)
	check("1.5 s" in Info.BRIEF[2] and "enemy" in Info.BRIEF[2],"Afterimage window and eligible shot")
	check("in a row" in Info.TRAITS[0],"Focus needs consecutive hits")
	var selection := {"kit":1,"mode":"tutorial","difficulty":0}
	var panel := preload("res://large.gd").new()
	root.add_child(panel)
	for pad in [true,false]:
		panel.present({},false,pad,selection,0,"",{},false)
		var captions := []
		for label in panel.get_children():
			if label.visible:
				captions.append(label.text)
				check(Rect2(0,0,1920,1080).encloses(label.get_rect()),"training overflow "+label.text)
		check("Fixed kit" in captions and not "← →   Kit" in captions and not "D-pad   Kit" in captions,"locked training input")
		check("Field training" in Info.practice_mode(selection),"mode naming")
	for shape in ["ring","spiral","wall"]:
		var hint: String = Info.retry_hint("fogAnalyticsCloud",shape)
		check(shape in hint.to_lower() and "Exposure" not in hint,"wrong hazard "+hint)
		check(font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x <= 800, "retry fit "+hint)
	var hud := Signals.new()
	root.add_child(hud)
	var frame := {"nodes":{"nodes":[],"targetId":"","ready":0,"holdTicks":0,"activeCameras":0,
		"totalCameras":1,"destroyedCameras":0,"blackout":false},"tick":1,"terminal":"",
		"contact":{"alerts":{"pending":[],"delivered":[]}},"player":{"x":0,"z":0,"surface":"1"}}
	var cam := {"id":"71","kind":"camera","status":"active","integrity":3,"maxIntegrity":3}
	frame.nodes.nodes = [cam]
	frame.nodes.targetId = "71"
	frame.contact.recoveryFloor = 450
	hud.present(frame,[],false,false)
	var preview: String = hud.captions().feedback
	check("Exposure" in preview and "+150" in preview and "500" in preview,"destruction preview "+preview)
	check(font.get_string_size(preview,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x <= 660,"preview fit")
	hud.free()
	panel.free()
	print("Display errors ",failures)
	quit(1 if failures else 0)
