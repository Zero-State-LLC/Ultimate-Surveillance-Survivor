extends SceneTree
const Kit := preload("res://sdk_kit.gd")
var errors := 0

func expect(v: bool, why: String):
	if not v:
		errors += 1
		print("FAIL ",why)

func _initialize():
	var catalog := {}
	for kind in ["harbor","player","enemy","boss"]:
		var project := Kit.template(kind)
		var path: String = "user://"+kind+".usskit"
		var result := Kit.pack(project,path)
		expect(result.ok,kind+" export")
		if not result.ok:
			print(result)
			quit(1)
			return
		var read := Kit.read(path)
		expect(read.ok and read.project==project and result.sha256==read.sha256,"round trip")
		catalog[result.sha256] = project
		var damaged := project.duplicate(true)
		damaged.manifest.name = "Changed"
		expect(Kit.Wire.write_file(path,{"project":damaged,"sha256":result.sha256}),"write test input")
		expect(not Kit.read(path).ok,"detect stale checksum")
		expect(Kit.pack(project,path).ok,"restore")
	var keys := catalog.keys()
	var lock := Kit.resolve(catalog,keys)
	keys.reverse()
	var other := Kit.resolve(catalog,keys)
	expect(lock.ok and other.ok and lock.lock == other.lock,"install order")
	var city: Dictionary = catalog[keys[-1]].duplicate(true)
	city.declaration.districts[0].name = "Island"
	var alt := Kit.resolve({Kit.sha(city):city},[Kit.sha(city)])
	expect(alt.ok and alt.lock.authority==lock.lock.authority and alt.lock.presentation!=lock.lock.presentation,"cosmetic separation")
	var player: Dictionary = catalog[keys[2]]
	var paired: Dictionary = catalog[keys[-1]].duplicate(true)
	paired.manifest.dependencies = [Kit.pin(player)]
	var incomplete := {Kit.sha(paired):paired}
	expect(not Kit.resolve(incomplete,incomplete.keys()).ok,"missing dependency")
	incomplete[Kit.sha(player)] = player
	var together := Kit.resolve(incomplete,[Kit.sha(paired)])
	expect(together.ok and together.lock.packages.size()==2 and together.slots.player==player.declaration,"automatic exact dependency")
	var different := player.duplicate(true)
	different.manifest.version = "1.1.0"
	incomplete[Kit.sha(different)] = different
	expect(not Kit.resolve(incomplete,incomplete.keys()).ok,"conflicting revisions")
	paired.manifest.dependencies[0].sha256="0".repeat(64)
	expect(not Kit.resolve({Kit.sha(paired):paired,Kit.sha(player):player},[Kit.sha(paired)]).ok,"missing exact bytes")
	if not errors:
		print("PASS SDK packages ", JSON.stringify(lock.lock))
	quit(int(errors>0))
