extends SceneTree
## Run only against a fresh staging directory with a known original Blender sample.
const Kit := preload("res://sdk_kit.gd")

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2)
		return
	var folder: String = args[0]
	var notices := FileAccess.open(folder.path_join("Godot-notices.json"),FileAccess.WRITE)
	notices.store_string(JSON.stringify({"engine":Engine.get_license_text(),"components":Engine.get_copyright_info(),"licenses":Engine.get_license_info()},"  "))
	notices.close()
	for kind in ["harbor","compact","standard","player","enemy","boss"]:
		var p := Kit.template(kind)
		p.manifest.author="USS Creator SDK"
		var name: String = p.manifest.name
		if kind=="player":
			var part := Kit.Actor.cook_glb(args[1],"head")
			if not part.ok:
				print("FAIL ", Kit.diagnostic(part))
				quit(1)
				return
			p.declaration.parts=part.parts
			p.manifest.source="Breakwater cap / original Blender 5.3 mesh / harbor_cap.py"
		var draft := folder.path_join("Templates").path_join(name+".json")
		if not Kit.save_project(p,draft):
			quit(1)
			return
		var restored := Kit.load_project(draft)
		if not restored.ok or restored.project!=p:
			quit(1)
			return
		if kind in ["compact","standard"]:
			continue
		var path := folder.path_join("Kits").path_join(name+".usskit")
		var r := Kit.pack(p,path)
		if not r.ok:
			print("FAIL ",Kit.diagnostic(r))
			quit(1)
			return
		print("KIT ",r.slot," ",r.sha256," ",FileAccess.get_sha256(path))
	print("PASS SDK examples")
	quit()
