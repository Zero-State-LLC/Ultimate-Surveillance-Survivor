extends SceneTree
## U-13 A05/A09/A14. Project a Court snapshot through the practice HUD.
var failed := false

func check(ok: bool, why: String):
	if not ok:
		print("FAIL ",why)
		failed = true

func _initialize():
	call_deferred("_test")

func _test():
	var route := preload("res://route.gd").new()
	check(route.contracts("20261212","chorus","assist"),"practice")
	var slots := {}
	for slot in route.world.recipe.slots:
		slots[slot.kind] = slot
	var frame := route.state
	frame.contracts.merge({"core":"done","target":{},"side":""},true)
	frame.player.surface = slots.moderate.surface
	frame.gates.append("daemon")
	frame.daemon = {"status":"defeated","target":slots.moderate}
	frame.moderate = {"status":"waiting","target":slots.moderate}
	var overlay := preload("res://overlay.gd").new()
	var net := preload("res://signals.gd").new()
	overlay.layout = route.world.recipe
	overlay.set_view(frame,"",false,false,false)
	net.present(frame,[],false,false)
	var entry: String = net.captions().checkpoint
	check("Algorithmic Moderate" in entry and "5 m" in entry,"Court entry")
	check(overlay.contract_goal() == slots.moderate,"approach Court")
	frame.tick = 180
	frame.moderate.merge({"status":"active","phase":1,"transitionUntil":240,"vulnerableFrom":0,"vulnerableUntil":0,
		"hp":420,"maxHp":600,"policy":"","nextPolicy":"safety","changeTick":240,"forecast":{}},true)
	var text := net.captions()
	check("Phase 1" in text.target and "420/600" in text.target,"boss health")
	check("Phase 2" in text.checkpoint and "1.0 s" in text.checkpoint,"phase transition")
	check("Safety" in text.get("policy","") and "1.0 s" in text.get("policy",""),"one second policy warning")
	check(overlay.contract_goal().is_empty(),"clear entry marker during fight")
	frame.tick = 270
	frame.moderate.merge({"transitionUntil":0,"nextPolicy":"","forecast":{
		"shape":"line","charge":true,"damage":18,"dueTick":330}},true)
	text = net.captions()
	check("Charge" in text.checkpoint and "18 HP" in text.checkpoint and "1.00 s" in text.checkpoint,"charge windup")
	frame.moderate.forecast.charge = false
	check("Volley" in net.captions().checkpoint,"volley windup")
	frame.moderate.forecast.clear()
	frame.tick = 540
	frame.moderate.merge({"phase":2,"policy":"safety","nextPolicy":"liberties","changeTick":600},true)
	var before := frame.duplicate(true)
	text = net.captions()
	var policy: String = text.get("policy","")
	check("Safety" in policy and "3 m" in policy,"current zone pressure")
	check("Liberties" in policy and "1.0 s" in policy and "half" in policy and "faster" in policy,"pending tradeoff")
	var large := preload("res://large.gd").new()
	root.add_child(large)
	large.present(frame,false,false,{},0,"",text,false)
	var visible_policy := false
	for label in large.get_children():
		if label.visible and "Liberties" in label.text:
			visible_policy = true
			check(Rect2(0,0,1920,1080).encloses(label.get_rect()),"policy fits at 200%")
	check(visible_policy,"large policy warning")
	check(frame == before,"read-only HUD")
	frame.tick = 599
	check("0.1 s" in net.captions().get("policy",""),"last warning tick")
	frame.tick = 600
	frame.moderate.merge({"policy":"liberties","nextPolicy":""},true)
	policy = net.captions().get("policy","")
	check("Safety" not in policy and "faster" in policy,"switch without stale warning")
	frame.moderate.merge({"phase":3,"policy":"","vulnerableFrom":600,"vulnerableUntil":750},true)
	frame.tick = 599
	check("Vulnerable" not in net.captions().checkpoint,"recovery before damage bonus")
	frame.tick = 600
	text = net.captions()
	check("Vulnerable" in text.checkpoint and "2.5 s" in text.checkpoint,"damage window")
	frame.moderate.forecast = {"shape":"disk","damage":18,"dueTick":660}
	text = net.captions()
	check("Disk" in text.checkpoint and "Vulnerable" in text.checkpoint,"hazard during vulnerability")
	frame.moderate.forecast.clear()
	frame.tick = 750
	check("Vulnerable" not in net.captions().checkpoint,"window ended")
	frame.moderate.merge({"status":"defeated","target":slots.phoenixSteps},true)
	frame.gates.append("moderate")
	check("Phoenix Steps" in net.captions().checkpoint and overlay.contract_goal().get("kind") == "ramp","exit opens")
	check_art(frame)
	net.free()
	overlay.free()
	if not failed:
		print("PASS Moderate presentation")
	quit(int(failed))

func check_art(frame: Dictionary):
	if not ResourceLoader.exists("res://moderate_view.gd"):
		check(false,"missing Court actor")
		return
	var actor: Node3D = load("res://moderate_view.gd").new()
	root.add_child(actor)
	actor.position = Vector3(72,4,0)
	frame.moderate.merge({"status":"active","phase":1,"vulnerableUntil":0},true)
	actor.present(frame,false)
	var pose := geometry(actor)
	frame.tick += 30
	actor.present(frame,false)
	check(not pose.is_empty() and geometry(actor) != pose,"floating scales")
	actor.present(frame,true)
	pose = geometry(actor)
	frame.tick += 30
	actor.present(frame,true)
	check(geometry(actor) == pose,"freeze decorative motion")
	for change in [{"phase":2},{"policy":"safety"},{"policy":"liberties"},{"phase":3,"policy":""},
			{"vulnerableUntil":1000}]:
		frame.moderate.merge(change,true)
		var before := frame.duplicate(true)
		actor.present(frame,true)
		check(geometry(actor) != pose,"change shape with no motion or color "+str(change))
		check(frame == before,"read-only actor")
		pose = geometry(actor)
	check(actor.position == Vector3(72,4,0),"ground anchor")
	verdict(frame)
	kernel_verdict()

func geometry(actor: Node3D) -> Array:
	var pose := []
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		if mesh.is_visible_in_tree() and mesh.mesh:
			pose.append(mesh.global_transform)
	return pose

func fresh_court() -> Node3D:
	var view: Node3D = load("res://moderate_view.gd").new()
	root.add_child(view)
	return view

# Verdict telegraph: within budget, anticipation depends only on the forecast, and the drop plays only for a
# resolution (a transition that clears the forecast is not a verdict).
func verdict(frame: Dictionary):
	var court := fresh_court()
	var total := 0
	for mesh in court.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh:
			total += mesh.mesh.get_faces().size()/3
	check(total > 0 and total <= 2500,"Moderate within the 2,500-triangle boss budget: "+str(total))
	var line := {"shape":"line","charge":false,"radius":128,"dueTick":500,"originX":0,"originZ":0,"x":0,"z":-1024}
	var state := {"tick":470,"moderate":{"status":"active","phase":1,"policy":"","transitionUntil":0,"vulnerableFrom":0,
		"vulnerableUntil":0,"ready":440,"forecast":line}}
	var seen := fresh_court()
	for t in [441,499,450]:
		state.tick = t
		seen.present(state,false)
	state.tick = 470
	seen.present(state,false)
	var direct := fresh_court()
	direct.present(state,false)
	check(geometry(seen) == geometry(direct),"verdict anticipation depends only on the forecast")
	var rest := fresh_court()
	state.tick = 500
	state.moderate.merge({"forecast":{},"ready":440},true)
	rest.present(state,false)
	var resolved := fresh_court()
	state.tick = 499
	state.moderate.merge({"forecast":line,"ready":440},true)
	resolved.present(state,false)
	state.tick = 500
	state.moderate.merge({"forecast":{},"ready":605},true)
	resolved.present(state,false)
	check(resolved.court.position.y < rest.court.position.y - 0.1,"a resolved verdict drops the Court on its due tick")
	var changed := fresh_court()
	state.tick = 499
	state.moderate.merge({"forecast":line,"ready":440},true)
	changed.present(state,false)
	state.tick = 500
	state.moderate.merge({"forecast":{},"ready":440,"transitionUntil":590},true)
	changed.present(state,false)
	var still := fresh_court()
	still.present(state,false)
	check(changed.court.position.y >= still.court.position.y - 1e-5,"a phase change that clears the forecast is not a verdict")

# A verdict from the real kernel model, so the view's recovery timer follows moderate.gd. Phase two with the
# safety policy aims a disk, which needs no level geometry.
func kernel_verdict():
	var actor := {"id":"78","x":0,"y":0,"z":0,"surface":"plaza"}
	var player := {"x":256,"y":0,"z":0,"surface":"plaza"}
	var model: RefCounted = load("res://moderate.gd").new()
	model.reset("normal")
	model._state.phase = 2
	model._state.policy = "safety"
	var events := []
	model.step(100,player,actor,false,events)
	var due: int = model.snapshot().forecast.dueTick
	var view := fresh_court()
	var rest := fresh_court()
	for t in range(100,due):
		view.present({"tick":t,"moderate":model.snapshot()},false)
	var idle: Dictionary = model.snapshot()
	idle.forecast = {}
	model.step(due,player,actor,false,events)
	view.present({"tick":due,"moderate":model.snapshot()},false)
	rest.present({"tick":due,"moderate":idle},false)
	check(view.court.position.y < rest.court.position.y - 0.1,"kernel verdict drops the Court on its due tick")
