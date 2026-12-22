extends RefCounted
## Launch direction is measured at street level, even when an elevated actor
## graphic or a flying projectile has moved since the attack committed.
const Source := preload("res://world_source.gd")
const DIRECTIONS := {"UP":"↑","DOWN":"↓","LEFT":"←","RIGHT":"→","NEAR":"NEAR"}

static func target(f: Dictionary, fallback: Vector3) -> Vector3:
	# Court disks and Bell pulses warn at the impact site.
	if f.get("kind") in ["improperSearchDaemon","algorithmicModerate"] and f.get("shape") in ["disk","ring"] and f.has("x"):
		return Vector3(f.x,f.get("y",0),f.z)/256.0
	if f.has("originX") and f.has("originZ"):
		return Vector3(f.originX,f.get("y",0),f.originZ)/256.0
	return fallback

static func direction(delta: Vector3, heading: Basis, attack: bool) -> String:
	var local := heading.inverse()*Vector3(delta.x,0,delta.z)
	# Movement uses a square footprint. Keep the cardinal direction on
	# the boundary. A one-unit separation is distinguishable there.
	if attack and maxf(absf(delta.x),absf(delta.z)) < float(Source.PLAN.clearance)-0.0001:
		return "NEAR"
	if is_zero_approx(local.x) and is_zero_approx(local.z):
		return ""
	if absf(local.x) >= absf(local.z):
		return "LEFT" if local.x < 0 else "RIGHT"
	return "UP" if local.z < 0 else "DOWN"