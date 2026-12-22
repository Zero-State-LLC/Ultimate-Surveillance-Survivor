extends SceneTree
## P3 SDK-A08. Feed the actual accepted-input departure through all three selected presenters.
## Unmodified expected state and ordered-event digests are the tests/archive/receipt.gd oracle.
const Route := preload("res://route.gd")
const Receipt := preload("res://receipt.gd")
const Departure := preload("res://departure.gd")
const Actor := preload("res://sdk_actor.gd")
const Runner := preload("res://courier.gd")
const Horde := preload("res://horde_mesh.gd")
const Court := preload("res://moderate_view.gd")

func _initialize():
	run.call_deferred()

func run():
	var route := Route.new()
	var tape := Departure.new()
	var receipt := Receipt.new()
	if not route.extraction("20261212", "chorus", "assist") or not receipt.begin(route.state, "2026-12-13"):
		quit(1)
		return
	var runner := Runner.new()
	var horde := Horde.new()
	var boss := Court.new()
	for model in [runner, horde, boss]:
		root.add_child(model)
	var player := Actor.template()
	for path in OS.get_cmdline_user_args():
		var cooked := Actor.cook_glb(path, "head")
		if not cooked.ok:
			printerr("FAIL ", cooked.error)
			quit(1)
			return
		player.parts = cooked.parts
	runner.bind_skin(player)
	horde.bind_skin(Actor.template("enemy"))
	horde.reset(route.world.recipe)
	boss.bind_skin(Actor.template("boss"))
	runner.mark_occluder(boss)
	var boss_ticks := 0
	var vendor_ticks := 0
	var salvos := 0
	for frame in 12500:
		if route.complete():
			break
		if not tape.advance(route, "phoenixSteps"):
			printerr("FAIL Invalid accepted input at ", frame)
			quit(1)
			return
		var state := route.state
		var events := route.events
		var p: Dictionary = state.player
		var at := Vector3(p.x, p.y, p.z)/256.0
		var reduced := frame%360 > 180
		var saved := var_to_bytes([state, events]) if frame%23 == 0 or events else PackedByteArray()
		runner.consume(events)
		horde.consume(events)
		runner.presentation(state, reduced)
		runner.pose(at, Vector3.UP, state.tick)
		horde.present(state, {}, reduced, reduced, "performance" if reduced else "high", at + Vector3(7,25,14))
		if horde.stats().archetype_counts[0]:
			vendor_ticks += 1
		if state.get("moderate", {}).get("status") == "active":
			boss.present(state, reduced)
			boss_ticks += 1
		for event in events:
			if event.eventType == "warning" and event.payload.get("kind") == "victorianVendor":
				salvos += 1
		if (saved and saved != var_to_bytes([state, events])) or not receipt.observe(state, events):
			printerr("FAIL Projection affected the accepted evidence at ", frame)
			quit(1)
			return
	var record := receipt.finish(route.kernel.digest())
	print("SDK projection | vendor ticks ", vendor_ticks, " | vendor warnings ", salvos, " | boss ticks ", boss_ticks)
	print("SDK projection | ", record.get("durationTicks"), " | ", record.get("stateDigest"), " | ", record.get("eventsDigest"))
	if not boss_ticks or not vendor_ticks or not salvos or record.get("outcome") != "extracted" or record.durationTicks != 12164 \
			or record.eventsDigest != "6ce81f6227c3317acfc4a0617e3e0c3c2318996dad24273afbe094fa38536746" \
			or record.stateDigest != "4653bc29bf7a3fb7fd3735d868faec84ecd90026b1335e49ecf58239aeeb634c":
		printerr("FAIL Archive oracle mismatch")
		quit(1)
		return
	print("PASS SDK projection")
	quit(0)
