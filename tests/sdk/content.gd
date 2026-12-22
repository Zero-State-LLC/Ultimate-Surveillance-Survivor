extends SceneTree
## SDK-A02, A03, A09, A10. Real title panel with an isolated library and synthetic inputs.
const Kit := preload("res://sdk_kit.gd")
var page
var failed := false

func check(ok: bool, why: String):
	if not ok:
		print("FAIL ",why)
		failed = true

func key(code: int):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	page.event_action(event)

func pad(button: int):
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	page.event_action(event)

func click(x: int, y: int, button := MOUSE_BUTTON_LEFT):
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = Vector2(x,y)
	event.pressed = true
	page.event_action(event)

func inspect(project: Dictionary):
	var path := "user://inspection.usskit"
	check(Kit.pack(project,path).ok,"pack")
	page.inspect_file(path)

func _initialize():
	call_deferred("_run")

func _run():
	page = load("res://sdk_content.gd").new()
	root.add_child(page)
	page.open(false,false)
	var courier := Kit.template("player")
	var digest := Kit.sha(courier)
	inspect(courier)
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(page.db.data.selected==[digest],"install disabled then enable")
	var conflict := courier.duplicate(true)
	conflict.manifest.name = "Another Courier"
	inspect(conflict)
	check("revision" in page.accessibility_description and "version" in page.accessibility_description,"conflict diagnosed before install")
	key(KEY_ENTER)
	check(page.tab==1 and page.db.data.catalog.size()==1,"conflicting import stays blocked")
	inspect(courier)
	check("Already enabled" in page.accessibility_description,"existing active version identified")
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(page.db.data.selected==[digest],"inspecting an enabled kit never toggles it off")
	var companion := Kit.template("enemy")
	companion.manifest.dependencies=[Kit.pin(courier)]
	inspect(companion)
	key(KEY_ENTER)
	key(KEY_ENTER)
	var session := preload("res://sdk_run.gd").new()
	var route := preload("res://route.gd").new()
	check(session.start(page.db,page.db.selection(),route,"quick","20261212","chorus","assist","2026-12-16"),"open Custom run")
	check(preload("res://world_pilot.gd").new().advance(route),"advance")
	session.leave(route)
	var update := courier.duplicate(true)
	update.manifest.version = "1.0.1"
	inspect(update)
	check("1.0.0" in page.accessibility_description and "1 saved run" in page.accessibility_description,"previous version and history impact")
	check("Tide Vendor" in page.accessibility_description and "conflict" in page.accessibility_description,"warn about active dependent before install")
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(page.db.data.selected==[digest,Kit.sha(companion)],"blocked update preserves both selections")
	page.tab_to(2,digest)
	key(KEY_ENTER)
	check("Tide Vendor" in page.accessibility_description and page.db.data.selected.size()==2,"confirm dependent before disabling")
	key(KEY_ESCAPE)
	check(page.db.data.selected.size()==2,"cancel multi-disable")
	check(page.find_children("*","SubViewport",false,false).size()==1,"render the selected character on a separate stage")
	page.hide()
	await process_frame
	check(page.find_children("*","SubViewport",false,false).is_empty(),"release portrait when Content closes")
	page.open(true,true)
	click(660,200)
	check(page.tab==1,"click Import")
	var long_kit := Kit.template("boss")
	long_kit.manifest.source="W".repeat(90)+"END"
	long_kit.manifest.name="M".repeat(40)
	inspect(long_kit)
	click(492,957)
	check(page.get("reading")==true,"click Details")
	var body: Label=page.get_node_or_null("Details")
	check(body!=null,"visible text and accessible details")
	if body:
		await process_frame
		check(body.visible and body.get_theme_font_size("font_size")==48 and long_kit.manifest.source in body.text and Kit.sha(long_kit) in body.text,"200% complete text")
		check(body.get_visible_line_count()==body.max_lines_visible and body.get_rect().end.y<=880,"page fits the panel")
		pad(JOY_BUTTON_DPAD_DOWN)
		check(body.lines_skipped==body.max_lines_visible,"D-pad reads next page")
		for i in range(4):
			key(KEY_PAGEDOWN)
		check(body.lines_skipped+body.get_visible_line_count()==body.get_line_count(),"last metadata line reachable")
		for i in range(4):
			key(KEY_PAGEUP)
		check(body.lines_skipped==0,"keyboard previous")
		click(1600,970)
		check(body.lines_skipped>0,"pointer next")
		click(940,600,MOUSE_BUTTON_WHEEL_UP)
		check(body.lines_skipped==0,"wheel previous")
		pad(JOY_BUTTON_B)
		check(not page.reading and page.pending.ok,"Back keeps inspection")
		pad(JOY_BUTTON_X)
		check(page.reading,"pad opens details")
		key(KEY_ESCAPE)
		key(KEY_I)
		check(page.reading,"keyboard opens details")
		key(KEY_ENTER)
		check(page.tab==1 and not page.reading,"return from details does not install")
		click(1480,965)
		check(page.tab==2 and not page.db.data.selected.has(Kit.sha(long_kit)),"click Install")
		pad(JOY_BUTTON_A)
		check(page.db.data.selected.has(Kit.sha(long_kit)),"pad enables")
		click(332,536)
		check(page.cursor==1,"200% pointer row")
		click(332,801)
		check(page.cursor==2,"200% third row")
		pad(JOY_BUTTON_DPAD_DOWN)
		check(page.cursor==3,"D-pad pages to fourth entry")
		page.large=false
		await process_frame
		check(body.get_theme_font_size("font_size")==24,"return to standard text")
		page.inspect_file("user://missing.usskit")
		key(KEY_I)
		check("Locate the original local file." in body.text,"diagnostic stays readable")
		key(KEY_ESCAPE)
		page.tab_to(2,Kit.sha(companion))
		pad(JOY_BUTTON_A)
		page.tab_to(2,Kit.sha(update))
		check("replaces" in body.text and "1 saved run" in body.text,"switch keeps prior replay references")
		pad(JOY_BUTTON_A)
		check(page.db.data.selected.has(Kit.sha(update)) and not page.db.data.selected.has(digest),"explicit switch")
		page.tab_to(2,digest)
		key(KEY_ENTER)
		check(page.db.data.selected.has(digest) and not page.db.data.selected.has(Kit.sha(update)),"rollback")
		pad(JOY_BUTTON_Y)
		check("Tide Vendor" in body.text and "1 saved run" in body.text,"removal shows disabled dependent and history")
		click(190,967)
		check(page.db.data.catalog.has(digest) and not page.confirm,"pointer cancels removal")
	page.queue_free()
	await process_frame
	if not failed:
		print("PASS SDK Content inspection, activation and navigation")
	quit(int(failed))
