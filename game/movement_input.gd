extends RefCounted
## Shell gate for already mapped command frames. Empty output means no step.
var paused := false
var _resume_held := false
var _released := false
var _post_choice := false
var _dodge_held := false
var _cycle_held := false
var _options: Array = []


func pause():
	paused = true
	_released = false


func offer(ids: Array):
	_options = ids.duplicate()
	_released = false


func sample(c: Dictionary, focused := true, resume_pressed := false) -> Dictionary:
	var mapped := c.duplicate()
	mapped.dodge = c.dodge and not _dodge_held
	mapped.targetCycle = c.targetCycle and not _cycle_held
	_dodge_held = c.dodge
	_cycle_held = c.targetCycle
	var edge := resume_pressed and not _resume_held
	_resume_held = resume_pressed
	if not focused:
		pause()
		return {}
	var idle: bool = c.moveX == 0 and c.moveZ == 0 and not (c.dodge or c.targetCycle or c.interact)
	var neutral: bool = idle and c.choiceId == null and not resume_pressed
	if paused:
		if _released and edge and idle and c.choiceId == null:
			paused = false
		_released = neutral
		return {}
	if not _options.is_empty():
		if _released and idle and not resume_pressed and c.choiceId in _options:
			_options.clear()
			_post_choice = true
			_released = false
			return c.duplicate()
		_released = neutral
		return {}
	if _post_choice:
		_post_choice = not neutral
		return {}
	if c.choiceId != null:
		return {}
	return mapped
