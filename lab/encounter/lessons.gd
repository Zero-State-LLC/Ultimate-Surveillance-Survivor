extends RefCounted
## U-19. Guidance never consumes an input or waits for a required demonstration.
var controls := preload("res://bindings.gd").new()
var _tick := -1
var _seen := false
var _dodged := false
var _break_until := 0
var _spent_until := 0
var _branch_until := 0


func observe(state: Dictionary, events: Array) -> void:
	if state.tick==0 or state.tick<_tick:
		_seen = false
		_dodged = false
		_break_until = 0
		_spent_until = 0
		_branch_until = 0
	_tick = state.tick
	var visible: bool = state.contact.cameras.any(func(camera): return camera.contact)
	if _seen and not visible:
		_break_until = _tick+150
	_seen = visible
	for event in events:
		match event.eventType:
			"dodgeStarted":
				_dodged = true
			"syncSpent":
				_spent_until = _tick+150
			"choicePicked":
				if event.payload.id==state.build.branch:
					_branch_until = _tick+210


func hint(state: Dictionary, pad: bool) -> String:
	var dodge := controls.label("dodge",pad)
	var hold := controls.label("interact",pad)
	if state.terminal=="extracted":
		return "Extraction complete. Try a full operation."
	if state.terminal=="lockdown":
		return "Lockdown at %d Exposure.\nBreak camera contact earlier." % state.contact.exposure
	if state.terminal:
		return "Out of HP. Retry to practice your dodge."
	if state.build.pending:
		return "Release controls. Time is paused.\n"+("D-pad up/down to choose. A confirms." if pad else "Up/down to choose. Enter confirms.")
	if state.extraction.active:
		return "Stay inside the extraction ring.\nLeaving resets your hold."
	if state.extraction.routes:
		return "Extraction is open.\nEnter an exit ring and hold your ground."
	if state.tick==0:
		var keys := controls.movement(false)
		return ("Left stick" if pad else keys)+" to move. You fire automatically.\nTry the Camera field just above you."
	if _seen:
		var escape := "Move out of the field."
		if state.player.cooldownTicks<=1:
			escape = "Aim out of the field and tap "+dodge+" to dodge."
		return "Camera contact raises Exposure.\n"+escape
	if state.tick<_break_until:
		return "Contact broken. Stay clear of fields\nto let Exposure recover."
	if state.pulse.sync:
		return "Sync ready for up to 3 seconds.\nYour next enemy shot spends it."
	if state.tick<_spent_until:
		return "Sync spent on an automatic shot.\nOne charge powers one shot."
	if state.tick<_branch_until:
		match state.build.branch:
			"signalJammer":
				return "Your Jammer can earn Sync.\nBlock 12 Exposure to power a shot."
			"ghostStep":
				return "Ghost Step can earn Sync.\nDodge a shot without taking damage."
			"ricochetPulse":
				return "Ricochet can earn Sync.\nDamage a node to power a shot."
	var jobs: Dictionary = state.contracts
	match jobs.core:
		"cache":
			if jobs.hold:
				return "Stay in the Cache for 4 seconds.\nYour first upgrade comes next."
			if not _dodged:
				return "Move toward the Cache.\nTap "+dodge+" while moving to dodge."
			return "Follow the Cache marker.\nStay in its ring for 4 seconds."
		"pulse":
			if not jobs.waves:
				return "Enter the Pulse zone in Civic Plaza.\nSide jobs are optional."
			if not _dodged:
				return "Watch for attack warnings.\nMove sideways and tap "+dodge+" to dodge."
			return "Clear three waves in Civic Plaza.\nKeep moving while you fire."
		"disrupt":
			if jobs.hold:
				return "Relay suppressed.\nKeep it offline for 2 seconds."
			return "Stand beside the marked relay.\nHold "+hold+" for 1 second to suppress it."
	if "daemon" not in state.gates:
		return "Face the Daemon at Grid Junction.\nDodge out of marked danger zones."
	return "Defeat Moderate to open extraction.\nStep sideways to avoid the charge."
