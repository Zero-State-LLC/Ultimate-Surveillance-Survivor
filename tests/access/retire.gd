extends SceneTree
## U-16 A02/A03/A05/A14. Consume ordered facts while muted, including frozen choices.
var audio := preload("res://spatial.gd").new()
var state := {"tick":10,"player":{"id":"1","x":0,"z":0},"pulse":{"enemies":[]}}
var failed := false

func _initialize():
	_run.call_deferred()

func expect(events: Array, expected: String):
	var original := var_to_bytes([state,events])
	audio.present(state,state,events)
	if audio.caption() != expected or var_to_bytes([state,events]) != original:
		print("FAIL expected ",expected," got ",audio.caption()," for ",events)
		failed = true

func _run():
	root.add_child(audio)
	audio.toggle()
	var offer := {"eventType":"choiceOffered","tick":10,"ordinal":2}
	var pick := {"eventType":"choicePicked","tick":10,"ordinal":3}
	expect([offer],"CHOOSE")
	expect([pick],"UPGRADED")
	expect([offer,pick],"UPGRADED")
	var next_offer := {"eventType":"choiceOffered","tick":10,"ordinal":4}
	expect([next_offer],"CHOOSE  /  UPGRADED")
	expect([{"eventType":"choicePicked","tick":10,"ordinal":5}],"UPGRADED")

	# A respite clears the reservation without an arrivalCancelled fact.
	for outcome in ["arrivalCancelled","reinforcement",""]:
		audio.reset()
		var slot := {"id":"93","x":1024,"z":0}
		state.director = {"pending":slot}
		expect([{"eventType":"arrivalWarning","primaryId":"93","payload":slot}],"ARRIVAL RIGHT")
		state.tick += 1
		state.player.x = 1280
		expect([],"ARRIVAL LEFT")
		state.player.x = 0
		state.director.pending = {}
		expect([{"eventType":outcome,"primaryId":"93","payload":slot}] if outcome else [],"")

	audio.reset()
	state.contact = {"cameras":[{"id":"7","x":256,"z":0},{"id":"8","x":-256,"z":0}]}
	var seen := {"eventType":"cameraContact","primaryId":"7","payload":{"contact":true}}
	var lost := {"eventType":"cameraContact","primaryId":"7","payload":{"contact":false}}
	expect([seen],"CONTACT RIGHT")
	expect([lost],"LOST RIGHT")
	expect([seen],"CONTACT RIGHT")
	lost.primaryId = "8"
	expect([lost],"LOST LEFT  /  CONTACT RIGHT")

	audio.reset()
	state.pulse.enemies = [{"id":"4","x":256,"z":0}]
	var line := {"id":"5","shape":"line","originX":256,"originZ":0}
	state.pulse.forecasts = [line]
	expect([{"eventType":"warning","primaryId":"4","payload":line}],"LINE RIGHT")
	state.tick += 10
	state.player.x = 512
	expect([],"LINE LEFT")
	var hit := {"eventType":"damage","primaryId":"4","secondaryId":"1","payload":{"amount":7}}
	state.pulse.forecasts = []
	expect([hit],"HURT 7 LEFT")
	state.player.x = 0
	expect([],"HURT 7 LEFT")

	audio.shutdown()
	audio.free()
	if not failed:
		print("PASS caption retirement")
	quit(int(failed))
