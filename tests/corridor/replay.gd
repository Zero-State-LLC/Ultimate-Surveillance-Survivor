extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var script = load("res://adapter.gd") if ResourceLoader.exists("res://adapter.gd") else null
	if not script or not script.can_instantiate():
		print("FAIL oracle adapter unavailable")
		quit(1)
		return
	var session = script.new()
	var violation: String = verify(session, args[0], args[1])
	print("PASS oracle admission" if violation.is_empty() else "FAIL " + violation)
	quit(0 if violation.is_empty() else 1)

func verify(session, oracle: String, tape: String) -> String:
	if session.start("") != "oracle_path" or session.start("relative.pck") != "oracle_path":
		return "required absolute pack path"
	if session.start(tape) != "oracle_integrity":
		return "required pinned pack before mount"
	if session.start(oracle) != "":
		return "verified oracle refused"
	var s: Dictionary = session.snapshot()
	if s.tick != 0 or s.seed != -8287381782512239048 or s.outcome != "running" or s.weapon != "civicPulse":
		return "unexpected initial state"
	if not session.has_method("replay"):
		return "replay unavailable"
	if session.replay(oracle) != "tape_integrity" or session.replay(tape) != "":
		return "pinned route admission"
	for run in 3:
		var problem := traverse(session, run + 1)
		if not problem.is_empty():
			return problem
		session.reset()
	return ""

# WF-05 case 0 from the archived replays.json at SS-godot 5cde476.
const PREFIXES := {
	2563: "94d2e4e484a30f9e74b9cfb0e9c3fded12fb8994c768b8ec2eb01edef920d29f",
	5505: "982da3facd06aa0f08adc7c3843615b5adc664ec7847e76a718acfd7ee355ff4"
}

func traverse(session, run: int) -> String:
	var stream := HashingContext.new()
	stream.start(HashingContext.HASH_SHA256)
	var count := 0
	var contact := 0
	var hit := 0
	var warning := 0
	for tick in range(1, 16398):
		var events: Array = session.step()
		if not events.is_empty():
			stream.update(JSON.stringify(events).to_utf8_buffer())
			count += events.size()
		var s: Dictionary = session.snapshot()
		if s.tick != tick:
			return "discontinuous at %d" % tick
		if PREFIXES.has(tick) != bool(s.pending) or (s.pending and session.digest() != PREFIXES[tick]):
			return "choice prefix at %d" % tick
		if not contact and s.cameras.any(func(c): return c.contact):
			contact = tick
			print("contact ", tick, " ", s.pos)
		if not hit and s.hp < s.max_hp:
			hit = tick
		if not warning and s.enemies.any(func(e): return e.get("state") == "telegraph"):
			warning = tick
	var digest: String = session.digest()
	var ordered := stream.finish().hex_encode()
	var end: Dictionary = session.snapshot()
	print(JSON.stringify({"run":run,"ticks":end.tick,"events":count,"first_contact":contact,"first_hit":hit,
		"first_warning":warning,"ordered":ordered,"state":digest,"outcome":end.outcome,"hp":end.hp}))
	if digest != "c86cea61745c52b1923b816591601af3a2276da512cdd8e0a600e41bd1d6e1ac":
		return "terminal digest"
	if ordered != "9ef0a435c272a96bf056cb55c2f45fc748c01d01ebde9d0a3c9aaa421637ef08" or count != 3483:
		return "ordered events"
	if end.hp != 66 or end.outcome != "success" or end.destroyed != 0:
		return "endpoint"
	if not session.step().is_empty() or session.digest() != digest:
		return "terminal mutated"
	return ""
