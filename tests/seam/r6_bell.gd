extends SceneTree
## A05 A09. Two late rings and both inclusive edges, at an offset center.
const View:=preload("res://signals.gd")
func _initialize():
	var view:=View.new()
	var failed:=false
	var f:={"surface":"25","x":700,"z":1200,"radius":1024,"innerRadius":256,"dueTick":6173}
	for row in [[561,1,7,"Protected"],[786,11,0,"Impact"],[771,10,0,"Impact"],[652,1,0,"Impact"],[652,1,1,"Impact"],[652,45,0,"Move outward"],
			[255,1,0,"Inside"],[256,60,0,"Move to"],[1024,60,0,"Move outward"],[1025,1,0,"Outside"]]:
		view.state={"tick":6173-row[1],"strips":[],"pulse":{},"player":{"surface":"25","x":700+row[0],"z":1200,
			"invulnerableTicks":row[2],"cooldownTicks":25,"dodgeTicks":0}}
		var action:String=view._ring_action(f)
		if row[3] not in action:
			print("FAIL ",row," got ",action)
			failed=true
	var info:=preload("res://overlay.gd")
	var disk:=PackedVector2Array()
	for i in 64:disk.append(Vector2(960,540)+Vector2(146,96)*Vector2.from_angle(TAU*i/64))
	for big in [false,true]:
		var used:Array[Rect2]=[]
		for i in 3:
			var mark:=info.disk_badge(disk,Vector2(960,540),Vector2(960,540),big,used)
			if not mark.has_area() or used.size()!=i+1:failed=true
			for j in i:
				if used[j].intersects(mark):failed=true
		var field:=Rect2(0,0,134,70)
		var size:=Vector2(376,62) if big else Vector2(162,43)
		var slots:Array[Rect2]=[Rect2(-500,-500,500,2000),Rect2(134,-500,500,2000)]
		if info._street_slot(Rect2(Vector2.ZERO,size),field,slots).has_area():failed=true
		size.x=132 if big else 76
		if not field.encloses(info._street_slot(Rect2(Vector2.ZERO,size),field,slots)):failed=true
	view.free()
	if not failed:print("PASS R6 Bell")
	quit(1 if failed else 0)
