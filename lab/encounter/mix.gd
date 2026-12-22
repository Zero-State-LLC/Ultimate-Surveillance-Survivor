extends RefCounted
## U-16 / M09 mix. Buses are created at runtime through AudioServer, never in project settings.
## Player levels (Master, Effects, Music) stay on each voice. Buses carry only the dynamic mix:
## critical facts duck ambience and routine effects. Alerts and music are never bus-ducked
## (the score ducks its own voices), so a warning is never masked.
const MUSIC := &"USS Music"
const AMBIENCE := &"USS Ambience"
const EFFECTS := &"USS Effects"
const ALERTS := &"USS Alerts"
const BUSES := [MUSIC, AMBIENCE, EFFECTS, ALERTS]
const DUCK_DB := {AMBIENCE: -10.0, EFFECTS: -6.0}
const HOLD := 0.74 # seconds a critical fact holds the duck
const FADE := 0.32 # the last part of the hold releases linearly

## Idempotent. Adds any missing bus, each sending to Master at 0 dB.
static func ensure():
	for name in BUSES:
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, name)
			AudioServer.set_bus_send(index, &"Master")
			AudioServer.set_bus_volume_db(index, 0.0)

## 0..1 duck depth for the time left on a hold.
static func depth(remaining: float) -> float:
	return clampf(remaining/FADE, 0.0, 1.0)

## Apply a duck depth to one duckable bus. Other buses are left untouched.
static func duck(bus: StringName, amount: float):
	var index := AudioServer.get_bus_index(bus)
	if index >= 0 and DUCK_DB.has(bus):
		var db: float = DUCK_DB[bus]*clampf(amount, 0.0, 1.0)
		if not is_equal_approx(AudioServer.get_bus_volume_db(index), db):
			AudioServer.set_bus_volume_db(index, db)

## Current layout, for tests and evidence.
static func layout() -> Dictionary:
	var result := {}
	for name in BUSES:
		var index := AudioServer.get_bus_index(name)
		if index >= 0:
			result[name] = {"send":AudioServer.get_bus_send(index), "db":AudioServer.get_bus_volume_db(index)}
	return result
