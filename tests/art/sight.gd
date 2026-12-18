extends SceneTree
## #24 A03 A14. Reproduce the moving Cable Car in Civic Plaza at tick 3600.
func _initialize():
	check.call_deferred()

func check():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.shooting = true
	game.contracts = true
	game.kit = 1
	game.difficulty = 0
	if not game.reset():
		quit(1)
		return
	var tape := preload("res://journey.gd").new()
	while game.course.clock()<3600:
		if not tape.advance(game.course):
			quit(1)
			return
	var frame: Dictionary = game.course.state
	var digest: String = game.course.kernel.digest()
	var saved := frame.duplicate(true)
	var ok := true
	for reduced in [true,false]:
		game.reduced = reduced
		game.quality = "performance" if reduced else "high"
		game._show_state()
		var actor = game.city._actor
		var total := 0
		var marked := 0
		var max_enemy_parts := 0
		for enemy in game.vendors.values():
			var meshes: Array = enemy.find_children("*","MeshInstance3D",true,false)
			max_enemy_parts = maxi(max_enemy_parts, meshes.size())
			for mesh in meshes:
				var paint = mesh.get_active_material(0)
				if (paint is StandardMaterial3D and paint.stencil_flags==BaseMaterial3D.STENCIL_FLAG_WRITE
						and paint.stencil_reference==1):
					marked+=1
		ok = ok and marked>0 and max_enemy_parts>=22
		# Preserve courier reveal stencil mask across all MultiMesh VAT enemy archetypes too.
		var vat_marked := 0
		for mat in game.horde.vat.materials:
			if mat is ShaderMaterial and mat.shader and "stencil_mode write, compare_always, 1;" in mat.shader.code:
				vat_marked += 1
		ok = ok and vat_marked == game.horde.vat.materials.size() and vat_marked > 0
		for part in actor.find_children("*","MeshInstance3D",true,false):
			if part.mesh is TorusMesh:
				continue
			total+=1
			var mask = part.material_overlay
			if (not mask is StandardMaterial3D or mask.stencil_mode!=BaseMaterial3D.STENCIL_MODE_CUSTOM
					or mask.stencil_flags!=BaseMaterial3D.STENCIL_FLAG_READ
					or mask.stencil_compare!=BaseMaterial3D.STENCIL_COMPARE_EQUAL
					or mask.stencil_reference!=1 or part.material_override.stencil_flags!=0):
				ok = false
		ok = ok and total>20
		game.course.state = saved.duplicate(true)
		game.course.state.pulse.enemies = []
		game._show_state()
		for part in actor.find_children("*","MeshInstance3D",true,false):
			ok = ok and part.material_overlay==null
		game.course.state = frame
	ok = ok and frame==saved and game.course.kernel.digest()==digest
	await game.silence()
	print("PASS courier sight" if ok else "FAIL courier sight")
	quit(0 if ok else 1)
