extends SceneTree

const Receipt := preload("res://receipt.gd")
const Route := preload("res://route.gd")
var view: Control
var failed := false


func _initialize():
	call_deferred("_test")


func check(ok: bool, detail: String):
	if not ok:
		failed = true
		print("FAIL ", detail)


func screen(required: Array, large: bool) -> String:
	var text := ""
	var occupied := []
	for line in view.find_children("*", "Label", true, false):
		if not line.is_visible_in_tree():
			continue
		var area: Rect2 = line.get_global_rect()
		var font: Font = line.get_theme_font("font")
		var px: int = line.get_theme_font_size("font_size")
		var measured := font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		check(px >= (36 if large else 18), "too small "+line.text)
		check(measured.x <= area.size.x and measured.y <= area.size.y, "clipped "+line.text)
		check(Rect2(0,0,1920,1080).encloses(area), "offscreen "+line.text)
		for previous in occupied:
			check(not area.intersects(previous), "overlap "+line.text+str(area)+str(previous))
		occupied.append(area)
		text += line.text+"\n"
	for word in required:
		check(word in text, "missing "+word)
	return text


func _test():
	if not ResourceLoader.exists("res://history.gd"):
		print("FAIL missing archive viewer")
		quit(1)
		return
	view = load("res://history.gd").new()
	root.add_child(view)
	var route := Route.new()
	var book := Receipt.new()
	check(route.extraction("123456789","civicPulse","normal"), "fixture")
	check(book.begin(route.state, "2026-12-13"), "begin")
	var record := book.finish(route.kernel.digest(), true)
	for large in [false, true]:
		view.present([record], 0, false, large)
		var text := screen(["Abandoned", "0:00", "Civic Pulse", "Copy summary", "2026-12-13"], large)
		check(view.summary == Receipt.share(record) and "123456789" not in text, "summary privacy")
		view.present([], 0, true, large)
		check("Copy summary" not in screen(["No saved runs", "Back"], large) and not view.summary, "empty stale")
	var history := [record]
	for n in 50:
		var item := record.duplicate(true)
		item.date = "2026-01-%02d" % (1+n%28)
		history.append(item)
	view.present(history,0,false,true)
	check(view.summary == Receipt.share(history.back()), "newest first")
	view.present(history,49,true,true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(100,200)
	check(view.mouse_action(click,49,history.size()).index==45,"oldest page pointer")
	click.position.y = 324
	check(view.mouse_action(click,49,history.size()).index==49,"row gap")
	click.position = Vector2(950,975)
	check(view.mouse_action(click,49,history.size()).key==KEY_C,"copy action")
	var older := screen(["Run 50 / 50","2026-01-01","X   Copy summary"],true)
	check(view.summary == Receipt.share(history[1]) and "2026-12-13" not in older, "fifty run cap")
	for pair in [["identity","loadout"],["upgrades","perks"],["contracts","history"],["contracts","cleared"],
			["cameras","active"],["counters","shots"],["cameras","blackout"],["identity","recipeDigest"]]:
		var invalid := record.duplicate(true)
		invalid[pair[0]][pair[1]] = "PRIVATE"
		view.present([record,invalid],0,false,true)
		var text := screen(["Unreadable run"],true)
		check("PRIVATE\n" not in text and "Copy summary" not in text and not view.summary, "unsafe "+str(pair))
	for pair in [["identity","profileVersion"],["contracts","core"]]:
		var damaged := record.duplicate(true)
		damaged[pair[0]][pair[1]] = []
		view.present([damaged],0,false,true)
		check(not view.summary,"non-string field "+str(pair))
	for invalid in [null,42,{"schema":"uss-receipt-001"}]:
		view.present([invalid],0,true,false)
		check("Copy summary" not in screen(["Unreadable run"],false) and not view.summary,"bad row")
	var win := _extracted()
	for large in [false,true]:
		view.present([record,win],0,true,large)
		screen(["Extracted","3:22","Chorus","Hunted","103","1791","Dead Air","3 / 3"],large)
		check(view.summary == Receipt.share(win), "extraction summary")
	print("FAIL archive history" if failed else "PASS archive history")
	quit(1 if failed else 0)


func _extracted() -> Dictionary:
	var run := Route.new()
	var book := Receipt.new()
	var driver := preload("res://departure.gd").new()
	if not run.extraction("20261212","chorus","assist") or not book.begin(run.state,"2026-12-13"):
		return {}
	while not run.complete() and run.clock() < 12164:
		if not driver.advance(run,"phoenixSteps") or not book.observe(run.state,run.events):
			return {}
	return book.finish(run.kernel.digest())
