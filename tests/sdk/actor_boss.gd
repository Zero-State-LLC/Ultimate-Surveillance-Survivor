extends SceneTree
## P3 SDK-A06/A08. The Moderate's authoritative policy still controls the actual beam and lamps.
const Moderate := preload("res://moderate_view.gd")
const Actor := preload("res://sdk_actor.gd")
var failures := 0

func expect(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func _initialize():
	var model := Moderate.new()
	root.add_child(model)
	if not model.has_method("bind_skin"):
		printerr("FAIL The Moderate has no creator binding")
		quit(1)
		return
	var original := model.enamel.albedo_color
	var count := model.find_children("*", "MeshInstance3D", true, false).size()
	var decl := Actor.template("boss")
	model.bind_skin(decl)
	var decorated := model.find_children("*", "MeshInstance3D", true, false)
	expect(model.enamel.albedo_color != original and decorated.size() > count, "Alter enamel and add trim")
	var triangles := 0
	for part in decorated:
		triangles += part.mesh.get_faces().size()/3
	expect(triangles < 2500, "Boss triangles")
	var state := {"tick": 39, "moderate": {"transitionUntil": 40, "phase": 2, "policy": "liberties",
		"vulnerableFrom": 42, "vulnerableUntil": 50, "forecast": {"dueTick": 41}}}
	var before := var_to_bytes(state)
	model.present(state, false)
	expect(model.signal_light.albedo_color == Color("ffb648") and is_zero_approx(model.beam.rotation.z), "Transition gold")
	expect(before == var_to_bytes(state), "Read-only boss pose")
	state.tick = 40
	model.present(state, true)
	expect(model.signal_light.albedo_color == Color("ef4b47") and model.beam.rotation.z > 0.20, "No early vulnerability cue")
	state.tick = 42
	state.moderate.phase = 3
	state.moderate.forecast = {}
	model.present(state, false)
	expect(model.signal_light.albedo_color == Color("39c8d8") and model.rays[5].visible, "Window opens and phase rays stay visible")
	state.tick = 50
	model.present(state, false)
	expect(model.signal_light.albedo_color == Color("ef4b47"), "Window closes exactly")
	model.bind_skin({})
	expect(model.enamel.albedo_color == original and model.find_children("*", "MeshInstance3D", true, false).size() == count, "Stock restoration")
	print("SDK Moderate | triangles ", triangles, " | failures ", failures)
	quit(1 if failures else 0)
