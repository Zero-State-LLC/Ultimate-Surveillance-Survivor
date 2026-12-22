extends "../seam_records/practice.gd"
## R5-Practice · replay the verified prefix and require the same lethal suffix.
func shorter(pad:bool) -> bool:
	if not game.home.visible:return false
	if not pad:
		press(KEY_DOWN)
		press(KEY_DOWN)
	press(KEY_ENTER)
	press(KEY_ENTER)
	var route:Route=game.course
	if game.operation!="standard":return false
	var journal:Journal=game.journal
	var wire:=Tape.new(true)
	route.accepted.connect(wire.append)
	while not route.complete() and route.clock()<4000:
		if not advance(route):return false
	if route.clock()!=2852 or "Last warning" not in journal.status(pad):return false
	route.accepted.disconnect(wire.append)
	var code:=wire.encode()
	if not Playback.new().has_method("resume_warning"):return false
	var rec:=journal.last.duplicate(true)
	if Playback.resume_warning(rec,code.left(-1)):return false
	if Playback.resume_warning(rec,code,func():return true):return false
	rec.incident.hit.amount+=1
	if Playback.resume_warning(rec,code):return false
	var saved:=Archive.new().load()
	var levels:Array=game.mix.duplicate()
	if pad:
		game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	press(JOY_BUTTON_X if pad else KEY_F5,pad)
	if not journal.busy() or game.mix!=levels:return false
	while journal.busy():
		await process_frame
		game._physics_process(1.0/60)
	var trial:Route=game.course
	if not game.rehearsal or not game.gate.paused or journal.eligible or trial.clock()<2252 or trial.clock()>2492:return false
	if trial.state.player.dodgeTicks or trial.state.build.pending or trial.state.pulse.forecasts:return false
	print("Short replay ",trial.clock()," ",trial.kernel.digest())
	press(JOY_BUTTON_START if pad else KEY_ESCAPE,pad)
	if pad:
		var before:int=trial.state.player.x
		var alternate:=STEP.duplicate()
		alternate.moveX=127
		if not trial.move(alternate) or trial.state.player.x==before or trial.state.pulse.hp<=0:return false
		press(JOY_BUTTON_START,true)
		press(KEY_HOME)
		return game.home.visible and Archive.new().load()==saved
	while not trial.complete():
		if not advance(trial):return false
	if trial.kernel.digest()!=route.kernel.digest() or Archive.new().load()!=saved:return false
	press(KEY_HOME)
	return true

func _initialize():
	_run.call_deferred()

func _run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ok:=await shorter(false) and await shorter(true)
	print("PASS R5 last warning" if ok else "FAIL R5 last warning")
	await game.silence()
	quit(0 if ok else 1)
