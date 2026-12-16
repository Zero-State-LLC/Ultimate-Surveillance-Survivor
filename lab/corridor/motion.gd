extends RefCounted
## Movement signatures for the corridor opponents. Pure presentation: reads snapshot facts,
## writes node transforms and two instance shader parameters. Time is simulation ticks.
##
## Each archetype has one thing it does that no other does, so role reads from motion alone:
## Informant scuttles, Cloud breathes, Correlator stomps then rams, Witch glides and leans her
## mast, Vendor waddles and opens a drawer, Daemon spins its drawers, Moderate tips the scales.

const GAIT := {
	# kind: [metres per two-step cycle, thigh swing, knee flex, body bob, body roll]
	"autonomousInformant": [1.55, 0.62, 0.85, 0.035, 0.03],
	"cableCarCorrelator": [1.05, 0.40, 0.55, 0.045, 0.035],
	"victorianVendor": [0.62, 0.34, 0.45, 0.03, 0.075],
}
const HOVER := {"fogAnalyticsCloud": 0.07, "sutroSignalWitch": 0.035, "improperSearchDaemon": 0.0, "algorithmicModerate": 0.0}
const TURN := {"autonomousInformant": 14.0, "cableCarCorrelator": 5.0, "victorianVendor": 4.0,
	"fogAnalyticsCloud": 6.0, "sutroSignalWitch": 7.0, "improperSearchDaemon": 5.0, "algorithmicModerate": 3.0}

static func adopt(root: MeshInstance3D, e: Dictionary, models) -> Dictionary:
	var parts := {}
	var rest := {}
	for child in root.find_children("*", "Node3D", true, false):
		parts[String(child.name)] = child
		rest[String(child.name)] = (child as Node3D).transform
	var meshes: Array[MeshInstance3D] = models.dress(root, "hostile")
	return {"root": root, "kind": e.kind, "parts": parts, "rest": rest, "meshes": meshes,
		"stride": 0.0, "yaw": NAN, "hp": e.hp, "flash": 0.0, "state": "", "since": 0.0,
		"spin": 0.0, "age": 0.0, "tell": 0.0, "kick": 0.0, "base_y": 0.0}

static func _part(a: Dictionary, label: String) -> Node3D:
	return a.parts.get(label)

static func drive(a: Dictionary, e: Dictionary, s: Dictionary, here: Vector3, heading: float, ticks: int) -> void:
	var root: MeshInstance3D = a.root
	var snap := ticks <= 0 or ticks > 30 or is_nan(a.yaw)
	var dt := 0.0 if snap else ticks / 60.0
	var kind: String = a.kind
	var t: float = s.tick / 60.0 + e.id * 0.37
	var moved: float = 0.0 if snap else Vector2(here.x - root.position.x, here.z - root.position.z).length()
	a.stride += moved
	a.age += dt
	if e.state != a.state:
		a.kick = 1.0 if a.state == "telegraph" else a.kick
		a.state = e.state
		a.since = 0.0
	a.since += dt
	if e.hp < a.hp:
		a.flash = 1.0
	a.hp = e.hp
	a.flash = maxf(0.0, a.flash - dt / 0.14)
	a.kick = maxf(0.0, a.kick - dt / 0.35)
	# Telegraph progress. Durations vary per attack; the tell ramps over the first 0.6 s and holds.
	var telling: bool = e.state == "telegraph"
	a.tell = move_toward(a.tell, 1.0 if telling else 0.0, dt / (0.6 if telling else 0.2)) if not snap else (1.0 if telling else 0.0)
	var tell: float = a.tell
	a.yaw = heading if snap else lerp_angle(a.yaw, heading, 1.0 - exp(-dt * TURN.get(kind, 8.0)))
	var grow: float = minf(1.0, 0.55 + a.age / 0.25 * 0.45) if not snap else 1.0
	root.scale = Vector3.ONE * grow
	var y: float = 0.0
	var pitch: float = 0.0
	var roll: float = 0.0
	var fast: bool = e.state == "charge" or e.state == "dash"
	if GAIT.has(kind):
		var g: Array = GAIT[kind]
		var cycle: float = a.stride / (g[0] * (2.2 if fast else 1.0)) * TAU
		var swing: float = g[1] * (1.25 if fast else 1.0)
		var planted: float = 1.0 if e.moving else 0.0
		for side in [["L", 0.0], ["R", PI]]:
			var leg := _part(a, "leg_" + side[0])
			var shin := _part(a, "shin_" + side[0])
			if leg == null or shin == null:
				continue
			var phase: float = cycle + side[1]
			leg.rotation.x = (swing * sin(phase) - 0.3 * tell) * planted + 0.25 * tell
			shin.rotation.x = -(g[2] * maxf(0.0, cos(phase)) * planted + 0.5 * tell)
		y = absf(sin(cycle)) * g[3] * (1.0 if e.moving else 0.0) - 0.10 * tell
		roll = sin(cycle) * g[4] * (1.0 if e.moving else 0.0)
	else:
		y = sin(t * 1.7) * HOVER.get(kind, 0.0)
	match kind:
		"autonomousInformant":
			pitch = -0.10 if e.moving else 0.04 * sin(t * 2.3)
			var whip := _part(a, "antenna")
			if whip:
				whip.rotation.x = (0.35 if e.moving else 0.0) + 0.08 * sin(t * 9.0)
				whip.rotation.z = 0.06 * sin(t * 6.1)
			if not e.moving and not e.aware:
				a.yaw += 0.35 * sin(t * 0.9) * dt      # idle scan
		"fogAnalyticsCloud":
			a.spin += dt * (1.1 + 7.0 * tell)
			var ring := _part(a, "ring")
			if ring:
				ring.rotation.y = a.spin
			for i in 6:
				var pod := _part(a, "pod_%d" % i)
				if pod == null:
					continue
				var home: Vector3 = a.rest["pod_%d" % i].origin
				var out := Vector3(home.x, 0, home.z).normalized()
				var breathe: float = 0.035 * sin(t * 1.9 + i * 1.1)
				# Inhale through the telegraph, burst outward on release.
				pod.position = home + out * (breathe - 0.12 * tell + 0.22 * a.kick) + Vector3.UP * (0.03 * sin(t * 2.4 + i) + 0.05 * a.kick)
				pod.scale = Vector3.ONE * (1.0 - 0.10 * tell + 0.12 * a.kick)
		"cableCarCorrelator":
			# Rears back on the telegraph, drops its nose for the ram, sags while it recovers.
			pitch = 0.16 * tell - (0.16 if e.state == "charge" else 0.0) + (0.07 * minf(1.0, a.since * 3.0) if e.state == "recover" else 0.0)
			var bell := _part(a, "bell")
			if bell:
				bell.rotation.z = sin(t * 38.0) * 0.5 * tell + sin(a.stride * 6.0) * 0.12
		"sutroSignalWitch":
			roll = 0.05 * sin(t * 1.3)
			pitch = -0.05 if e.moving else 0.0
			var mast := _part(a, "mast")
			if mast:
				mast.rotation.x = 0.10 - 0.42 * tell + 0.30 * a.kick
				mast.rotation.z = 0.04 * sin(t * 2.1)
			var dish := _part(a, "dish")
			if dish:
				a.spin += dt * 1.6 * (1.0 - tell)
				dish.rotation.y = lerp_angle(a.spin, 0.0, tell)
			var head := _part(a, "head")
			if head:
				head.rotation.x = -0.18 * tell
				head.rotation.y = 0.25 * sin(t * 0.8) * (1.0 - tell)
		"victorianVendor":
			var drawer := _part(a, "drawer")
			if drawer:
				drawer.position = a.rest["drawer"].origin + Vector3(0, 0, -0.16 * tell + 0.05 * a.kick)
			var awning := _part(a, "awning")
			if awning:
				awning.rotation.x = 0.10 * sin(t * 19.0) * tell + 0.04 * sin(a.stride * 9.0) - 0.25 * a.kick
		"improperSearchDaemon":
			var query: bool = telling and e.attack == "query"
			var wind: bool = telling and e.attack == "dash"
			a.spin += dt * (0.7 + (6.5 * tell if query else 0.0) + (3.0 if fast else 0.0))
			var ring := _part(a, "ring")
			if ring:
				ring.rotation.y = a.spin
				var reach: float = 1.0 + (0.22 * tell if query else 0.0) + 0.15 * a.kick
				ring.scale = Vector3(reach, 1.0, reach)
			var crown := _part(a, "crown")
			if crown:
				# The stamp lifts as the dash winds up and slams down when it commits.
				crown.position = a.rest["crown"].origin + Vector3.UP * ((0.30 * tell if wind else 0.0) - 0.06 * a.kick)
			pitch = (0.10 * tell if wind else 0.0) - (0.18 if fast else 0.0) + (0.06 if e.state == "recover" else 0.0)
			y = 0.02 * sin(t * 30.0) * (1.0 if e.moving else 0.0)       # tread rumble
		"algorithmicModerate":
			a.spin += dt * (0.35 + 1.6 * tell + (3.0 if e.state == "phaseTransition" else 0.0))
			var pylons := _part(a, "pylons")
			if pylons:
				pylons.rotation.y = a.spin
				pylons.position = a.rest["pylons"].origin + Vector3.UP * (0.10 * tell - (0.25 * minf(1.0, a.since * 2.0) if e.state == "phaseTransition" else 0.0))
			var scales := _part(a, "scales")
			if scales:
				var lean: float = {"publicSafety": -0.22, "civilLiberties": 0.22, "temporarySafeguard": -0.34, "independentReview": 0.0}.get(e.phase, 0.0)
				var swing: float = sin(t * 1.1) * 0.05 + sin(t * 7.0) * 0.30 * (1.0 if e.state == "phaseTransition" else 0.0)
				scales.rotation.z = lerp_angle(scales.rotation.z, lean + swing, 1.0 if snap else 1.0 - exp(-dt * 3.0))
				scales.rotation.y = 0.3 * sin(t * 0.5)
	a.base_y = y
	root.position = Vector3(here.x, y, here.z)
	root.rotation = Vector3(pitch, a.yaw, roll)
	# Threat is carried by emissive level: aware machines burn brighter, telegraphs pulse.
	var flare: float = 0.75 if not e.aware else 1.25
	if telling:
		flare = 1.5 + 2.2 * tell * (0.75 + 0.25 * sin(t * 26.0))
	flare += 2.0 * a.kick
	for mesh in a.meshes:
		mesh.set_instance_shader_parameter("flare", flare)
		mesh.set_instance_shader_parameter("flash", a.flash)
