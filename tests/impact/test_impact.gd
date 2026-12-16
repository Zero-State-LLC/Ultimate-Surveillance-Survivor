extends SceneTree
## U-16 A02/A05/A14. Observe projected geometry and public actor poses.
const Impact := preload("res://impact.gd")
var fx := Impact.new()
var failures := 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func _initialize():
	call_deferred("run")

func run():
	root.add_child(fx)
	var model := Node3D.new()
	root.add_child(model)
	var actors := {"125":model}
	var state := {"tick":10,"player":{"id":"124","x":0,"y":0,"z":0,"dodgeTicks":0},
		"pulse":{"enemies":[{"id":"125","x":1280,"y":0,"z":0}],"sync":false,"projectiles":[]}}
	var hit := {"tick":10,"eventType":"damage","primaryId":"124","secondaryId":"125",
		"payload":{"kind":"arcLoom","id":"133","sync":false,"secondary":false,"amount":7}}
	var before: Dictionary = state.duplicate(true)
	before.tick = 9
	var saved := var_to_bytes([before,state,hit])
	fx.consume(before,state,[hit])
	fx.present(state,actors,false,false)
	check(model.basis.y.x > 0.01,"The target recoils away from the player")
	var pose := model.transform
	fx.present(state,actors,false,false)
	check(model.transform.is_equal_approx(pose),"Pause or capture does not accumulate recoil")
	fx.present(state,actors,true,false)
	check(model.transform.is_equal_approx(Transform3D.IDENTITY),"Reduced motion clears recoil immediately")
	check(saved == var_to_bytes([before,state,hit]),"Presenting never changes the event or snapshots")
	fx.reset()
	var moving := before.duplicate(true)
	moving.pulse.projectiles = [{"id":"133","x":1280,"z":-160,"vx":0,"vz":9216}]
	model.rotation.y = PI/2
	fx.consume(moving,state,[hit])
	fx.present(state,actors,false,false)
	check(model.basis.y.z > 0.01 and is_zero_approx(model.basis.y.x),
		"Recoil follows incoming travel even if the shooter moved and the target turned")
	fx.reset()
	var linked := state.duplicate(true)
	linked.pulse.enemies.append({"id":"126","x":1280,"y":0,"z":512})
	var arc := hit.duplicate(true)
	arc.secondaryId = "126"
	arc.payload.secondary = true
	arc.payload.amount = 3
	var previous := linked.duplicate(true)
	previous.tick -= 1
	fx.consume(previous,linked,[hit,arc])
	fx.present(linked,{"126":model},false,false)
	check(model.basis.y.z > 0.01 and is_zero_approx(model.basis.y.x),
		"Secondary arc recoil points away from the first target")
	fx.reset()
	var gone := state.duplicate(true)
	gone.pulse.enemies = []
	var defeat := {"tick":10,"eventType":"defeated","primaryId":"124","secondaryId":"125"}
	fx.consume(before,gone,[hit,defeat])
	fx.present(gone,{},false,false)
	var blast := bounds()
	check(blast.has_volume() and absf(blast.get_center().x-5.0)<0.4,
		"A retired target leaves a burst at its final known position")
	fx.present(gone,{},false,true)
	check(bounds().size.length() < blast.size.length(),"Reduced flashes shrinks the impact")
	fx.present(gone,{},true,true)
	var mark := bounds()
	gone.tick = 21
	fx.present(gone,{},true,true)
	check(mark.has_volume() and bounds().is_equal_approx(mark),"Reduced defeat mark stays still")
	gone.tick = 42
	fx.present(gone,{},false,false)
	check(not bounds().has_volume(),"Skipped frames do not keep an expired impact")

	fx.reset()
	state.player.dodgeTicks = 14
	for i in 13:
		var last := state.duplicate(true)
		state.tick += 1
		state.player.x += 48
		state.player.dodgeTicks -= 1
		fx.consume(last,state,[])
	fx.present(state,{},true,true)
	check(bounds().has_volume() and bounds().size.x<1.5,"Reduced dodge cue stays with the player")
	var final_dodge_tick := state.duplicate(true)
	state.tick += 1
	state.player.dodgeTicks = 0
	fx.consume(final_dodge_tick,state,[])
	fx.present(state,{},false,false)
	var trail := bounds()
	check(is_zero_approx(trail.position.x) and is_equal_approx(trail.end.x,2.4375),
		"The wake spans exactly the completed dodge travel after the fins disappear")
	fx.reset()
	check(not bounds().has_volume(),"Retry clears the last frame")
	print("Impact failures ",failures)
	quit(1 if failures else 0)

func bounds() -> AABB:
	var result := AABB()
	for node: VisualInstance3D in fx.find_children("*","VisualInstance3D",true,false):
		if node.visible:
			var box := node.transform * node.get_aabb()
			result = result.merge(box) if result.has_volume() else box
	return result
