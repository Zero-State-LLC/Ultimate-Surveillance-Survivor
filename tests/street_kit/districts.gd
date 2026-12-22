extends SceneTree
## CS-1A A04 A14. Room signs and wire clearances on both presets.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const City := preload("res://city.gd")
const Evening := preload("res://evening.gd")
var failed := false

func _initialize():
	run.call_deferred()

func run():
	var world := World.compile({"seed":"20261212","mode":"standard",
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT,
		"arenaVersion":Source.TUNING.arenaVersion,"generatorVersion":Source.TUNING.generatorVersion})
	var city := City.new()
	root.add_child(city)
	if not world.ok or not city.reset(world.recipe,1):
		print("FAIL admission")
		quit(1)
		return
	var before: Dictionary = world.recipe.duplicate(true)
	var notices := {1:"THE CITY SEES FOR YOU",2:"PUBLIC SPACE / PRIVATE SIGNAL",
		3:"NO LOITERING",4:"ALWAYS OFFLINE",5:"REBUILD AUTHORITY",6:"GOLD IN PEACE / DATA IN WAR"}
	for index in notices:
		var pad: Dictionary = before.surfaces[index]
		var hub := Vector3(pad.x,pad.y,pad.z)/256.0
		for quality in ["performance","high"]:
			var frame := {"tick":4600,"gates":["open"],"player":{"surface":pad.id,"x":pad.x,"y":pad.y,"z":pad.z}}
			var saved := frame.duplicate(true)
			city.present(frame,[],quality)
			Evening.present(city,frame.tick,false)
			var found := false
			for sign in city.find_children("*","Label3D",true,false):
				var local: Vector3 = sign.global_position-hub
				if sign.is_visible_in_tree() and sign.text.replace("\n"," ")==notices[index] and local.length()<32:
					found = true
			if not found or frame != saved:
				print("FAIL unexpected notice or simulation change near ",pad.id," ",quality)
				failed = true
			if index==6:
				var spire := false
				for model in city.find_children("*","MeshInstance3D",true,false):
					var box: AABB = model.global_transform * model.get_aabb()
					box.position -= hub
					if box.end.z < -30 and box.end.y > 10 and absf(box.get_center().x) < 25:
						spire = true
				if not spire:
					print("FAIL missing distant spire")
					failed = true
	if world.recipe != before or not city.find_children("*","CollisionObject3D",true,false).is_empty():
		print("FAIL modified recipe or presentation collision")
		failed = true
	city.free()
	if not failed:
		print("PASS street kit districts")
	quit(int(failed))
