extends RefCounted
## Commands have explicit output files. Operate on local data only.
const Kit := preload("res://sdk_kit.gd")
const Wire := preload("res://sdk_wire.gd")

static func run(a: PackedStringArray) -> Dictionary:
	if a.size()==2 and a[1]=="doctor":
		var engine := Engine.get_version_info()
		var game := OS.get_executable_path().get_base_dir().path_join("CivicPulse.exe")
		return {"ok":engine.major==4 and engine.minor==7 and engine.patch==2,
			"sdk":"0.1","engine":engine.string,"release":OS.has_feature("release"),
			"playtest":FileAccess.file_exists(game),"templates":Kit.NAMES.keys(),"limit":Wire.LIMIT}
	if a.size()==4 and a[1]=="new":
		var project := Kit.template(a[2])
		if project and Kit.save_project(project,a[3]):
			return Kit.check(project)
		return Wire.fail("template","new","Select an available template and writable .json destination.")
	if a.size()>=3 and a[1] in ["validate","pack","cook"]:
		var r := Kit.read(a[2]) if a[2].get_extension().to_lower()=="usskit" else Kit.load_project(a[2])
		if not r.ok:
			return r
		if a[1]=="validate" and a.size()==3:
			return Kit.check(r.project)
		if a[1]=="pack" and a.size()==4:
			var saved := Kit.pack(r.project,a[3])
			saved.erase("project")
			return saved
		if a[1]=="cook" and a.size()==6:
			if r.project.declaration.get("role")!="player":
				return Wire.fail("role","cook","Choose a player workspace and set its source credit.")
			var cooked := Kit.Actor.cook_glb(a[3],a[4])
			if not cooked.ok:
				return cooked
			r.project.declaration.parts=cooked.parts
			var checked := Kit.check(r.project)
			if not checked.ok:
				return checked
			if Kit.save_project(r.project,a[5]):
				return checked
			return Wire.fail("write","cook","Choose a writable .json destination.")
	return Wire.fail("usage","sdk","Use doctor, new KIND OUT.json, validate FILE, pack FILE OUT.usskit or cook PLAYER.json PART.glb SOCKET OUT.json.")

static func execute(tree: SceneTree, args: PackedStringArray):
	var r := run(args)
	print("USS_SDK ", JSON.stringify(r))
	tree.quit(0 if r.ok else 2)
