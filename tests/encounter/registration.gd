extends SceneTree
## Check the authored field and Vendor placement assumptions against the seeded city.
const Contact := preload("res://contact.gd")
const Pulse := preload("res://pulse.gd")
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")


func _initialize():
	var checked := 0
	for seed_number in 100:
		var seed_text := str(seed_number) if seed_number < 99 else "18446744073709551615"
		var world := World.compile({"generatorVersion":Source.TUNING.generatorVersion,
			"arenaVersion":Source.TUNING.arenaVersion, "seed":seed_text, "mode":"standard",
			"sourceDigest":Source.SOURCE, "contentDigest":Source.CONTENT})
		if not world.ok or not registered(world.recipe):
			print("FAIL registration ", seed_text)
			quit(1)
			return
		checked += 1
	print("PASS registration ", checked)
	quit()


func registered(recipe: Dictionary) -> bool:
	var contact := Contact.new()
	var initial := contact.reset(recipe)
	if initial.cameras.size() != 14:
		return false
	for camera in initial.cameras:
		var pad: Dictionary = recipe.surfaces[int(camera.surface)-21]
		if pad.id != camera.surface or pad.y != camera.y or camera.field.is_empty():
			return false
		for rect in camera.field:
			if rect.x0 >= rect.x1 or rect.z0 >= rect.z1:
				return false
			for x in [rect.x0, rect.x1]:
				for z in [rect.z0, rect.z1]:
					if x < pad.x0 or x > pad.x1 or z < pad.z0 or z > pad.z1:
						return false
					if (x-camera.x)**2 + (z-camera.z)**2 > (14*256)**2:
						return false
			for wall in recipe.solids:
				if wall.surface == camera.surface and rect.x0 < wall.x1 and wall.x0 < rect.x1 \
						and rect.z0 < wall.z1 and wall.z0 < rect.z1:
					print("field overlaps solid ", camera.id," ",wall.id)
					return false
	var pulse := Pulse.new()
	pulse.reset(recipe)
	var start: Dictionary = recipe.slots[0]
	for enemy in pulse.snapshot().enemies:
		if (enemy.x-start.x)**2 + (enemy.z-start.z)**2 < (8*256)**2:
			return false
		for wall in recipe.solids:
			if enemy.surface == wall.surface and enemy.x+256 > wall.x0 and enemy.x-256 < wall.x1 \
					and enemy.z+256 > wall.z0 and enemy.z-256 < wall.z1:
				return false
	return true
