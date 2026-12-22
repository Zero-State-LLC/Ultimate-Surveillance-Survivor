extends "launch.gd"
## A04 A14 A15. One cutaway pass at the actual eye, preserving the old study.
func _run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	var city=game.city
	var ok:bool=city.get_method_argument_count("present")==4
	var count:=0
	if ok:
		for pad in game.course.world.recipe.surfaces:
			for dz in [-12,0,9]:
				for dx in [-8,0,15]:
					var frame:Dictionary=game.course.state.duplicate(true)
					frame.player.merge({"x":pad.x+dx*256,"z":pad.z+dz*256,"surface":pad.id,"y":pad.y},true)
					var report:Dictionary=city.present(frame,[],game.quality,game.VIEW)
					var feet:=Vector3(frame.player.x,frame.player.y,frame.player.z)/256.0
					var first:=[]
					for box in city._solids:first.append(box.transform)
					if report.cutaways!=game.cut_sightline(city,feet,feet+game.VIEW):ok=false
					var pos:=0
					for box in city._solids:
						if first[pos]!=box.transform:ok=false
						pos+=1
					count+=1
	print("PASS R6 single eye " if ok and count>=63 else "FAIL R6 single eye ",count)
	await game.silence()
	quit(0 if ok and count>=63 else 1)
