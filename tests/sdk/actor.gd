extends SceneTree
## P3 SDK-A06/A07. Published character roles must stay on their allowed presentation slot.
const Actor := preload("res://sdk_actor.gd")

var failures := 0

func expect(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func _initialize():
	for role in ["player", "enemy", "boss"]:
		var decl := Actor.template(role)
		var original := var_to_bytes(decl)
		expect(Actor.check(decl).ok and decl.role == role, role + " starter")
		expect(var_to_bytes(decl) == original, "Validation preserves the editable declaration")
		for key in ["role", "binding", "rig", "shape", "palette", "parts"]:
			var bad := decl.duplicate(true)
			bad[key] = null
			expect(not Actor.check(bad).ok, role + " wrong type " + key)
			bad.erase(key)
			expect(not Actor.check(bad).ok, role + " missing " + key)
		decl["damage"] = 200
		expect(not Actor.check(decl).ok, "Cosmetics cannot specify damage")
	var swapped := Actor.template()
	swapped.rig = "vendor-1"
	expect(not Actor.check(swapped).ok, "Cross-rig binding")
	swapped = Actor.template("enemy")
	swapped.binding = "algorithmicModerate"
	expect(not Actor.check(swapped).ok, "Cross-role binding")
	swapped = Actor.template("boss")
	swapped.parts = [{}]
	expect(not Actor.check(swapped).ok, "Accessories are for the courier")
	print("SDK actor roles | failures ", failures)
	quit(1 if failures else 0)
