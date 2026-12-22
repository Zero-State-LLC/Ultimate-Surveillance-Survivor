extends RefCounted
## U-16 / M09 audio rules. One owner for what each district, surveillance fact and enemy sounds
## like, which facts duck the mix, and how intense the score is. Reads snapshots and events only.
## Recipes are rendered by synth.gd. See docs/audio-direction.md.

const DISTRICTS := ["Residential Wedge", "Transit Cut", "Civic Plaza", "Service Seam",
	"Grid Junction", "Authority Court", "Phoenix Steps"]
const ENEMIES := ["autonomousInformant", "interceptorDrone", "fogAnalyticsCloud", "sutroSignalWitch",
	"victorianVendor", "cableCarCorrelator", "relayWarden", "improperSearchDaemon", "algorithmicModerate"]
const DETECTION := ["hidden", "observed", "tracked", "hunted", "lockdown"]
const BANDS := [0, 200, 400, 700, 900, 1000]
const LOCKS := [400, 700, 900]
const BED_RATE := 16000
const BED_SECONDS := 8.0
const CUE_RATE := 22050
# Facts that duck everything else. Alerts, warnings and player harm stay on top.
const CRITICAL := ["warning", "arrivalWarning", "cameraContact", "alertEmitted", "alertDelivered",
	"detectionChanged", "daemonPhase", "moderatePhase", "death"]
const NEAR := 12*256
const BOSSES := ["daemon", "moderate"]

## True when this fact should duck music, ambience and routine effects.
static func critical(event: Dictionary, player_id) -> bool:
	var kind: String = event.get("eventType", "")
	if kind == "damage":
		return player_id != null and event.get("secondaryId") == player_id
	return kind in CRITICAL

## True the first time a presenter sees this fact. The shell presents the last accepted batch on
## every frame until the next move, and a choice may append to the same tick. Kernel facts carry
## their tick and ordinal, so they are ordered; `last` holds [tick, ordinal] and advances. A fact
## without an ordinal is not a kernel fact and is always new, as in the spatial presenter.
static func fresh(event: Dictionary, last: Array) -> bool:
	if not event.has("ordinal"):
		return true
	var at: int = event.get("tick", 0)
	var ordinal: int = event.ordinal
	if at < last[0] or (at == last[0] and ordinal <= last[1]):
		return false
	last[0] = at
	last[1] = ordinal
	return true

## 0..100. Pure function of the snapshot. Higher means more threat around the courier.
static func intensity(state: Dictionary) -> int:
	var contact: Dictionary = state.get("contact", {})
	var level: int = [0, 20, 40, 65, 85][maxi(0, DETECTION.find(contact.get("detection", "hidden")))]
	if contact.get("cameras", []).any(func(c): return c.get("contact", false)):
		level = maxi(level, 20) + 10
	var player: Dictionary = state.get("player", {})
	var pulse: Dictionary = state.get("pulse", {})
	var near := 0
	for enemy in pulse.get("enemies", []):
		if int(enemy.get("hp", 1)) <= 0:
			continue
		var dx := int(enemy.get("x", 0)) - int(player.get("x", 0))
		var dz := int(enemy.get("z", 0)) - int(player.get("z", 0))
		if dx*dx + dz*dz <= NEAR*NEAR:
			near += 1
	level += mini(30, 5*near)
	for boss in BOSSES:
		var actor: Dictionary = state.get(boss, {})
		if actor.get("status", "") == "active":
			level = maxi(level, 75) + 5*clampi(int(actor.get("phase", 1)), 1, 3)
	if state.get("extraction", {}).get("active", ""):
		level = maxi(level, 75)
	var hp: int = int(pulse.get("hp", 100))
	if hp <= 30:
		level += 10
	return clampi(level, 0, 100)

## Score layers: 0 calm bed, 1 adds rhythm, 2 adds the Court ostinato.
static func tier(level: int) -> int:
	return 0 if level < 20 else (1 if level < 60 else 2)

## Score transposition by boss phase, in semitones. Phase 1 or no active boss stays home.
static func phase_shift(state: Dictionary) -> int:
	var shift := 0
	for boss in BOSSES:
		var actor: Dictionary = state.get(boss, {})
		if actor.get("status", "") == "active":
			shift = maxi(shift, clampi(int(actor.get("phase", 1)), 1, 3) - 1)
	return shift

## The camera whose tracking is audible: contact, active, highest confidence, stable ID tie-break.
static func tracker(state: Dictionary) -> Dictionary:
	var best := {}
	for camera in state.get("contact", {}).get("cameras", []):
		if not camera.get("contact", false) or camera.get("status", "active") != "active":
			continue
		var c := int(camera.get("confidence", 0))
		if best.is_empty() or c > int(best.get("confidence", 0)) or (c == int(best.get("confidence", 0)) and str(camera.id) < str(best.id)):
			best = camera
	return best

## Ticks between tracking clicks. 24 at first sight, 6 as the camera nears certainty.
static func track_interval(confidence: int) -> int:
	return 24 - roundi(18.0*clampf(confidence/1000.0, 0.0, 1.0))

## Exposure tension: level 0..1 grows with Exposure; pitch rises toward the next threshold.
static func tension(state: Dictionary) -> Dictionary:
	var contact: Dictionary = state.get("contact", {})
	var exposure := clampi(int(contact.get("exposure", 0)), 0, 1000)
	if contact.get("detection", "") == "lockdown" or exposure >= 900:
		return {"level":1.0, "pitch":1.08, "lockdown":true}
	if exposure < 40:
		return {"level":0.0, "pitch":1.0, "lockdown":false}
	var band := 0
	while exposure >= BANDS[band+1]:
		band += 1
	var within: float = float(exposure - BANDS[band])/(BANDS[band+1] - BANDS[band])
	return {"level":clampf(0.12 + 0.88*exposure/900.0, 0.0, 1.0), "pitch":0.94 + 0.12*within, "lockdown":false}

## Name of the cue for one fact, or "" when the presenter keeps its existing sound.
static func cue_key(event: Dictionary) -> String:
	var payload: Dictionary = event.get("payload", {})
	match event.get("eventType", ""):
		"cameraContact":
			return "acquire" if payload.get("contact", false) else "release"
		"alertEmitted":
			return "lock%d" % lock_level(int(payload.get("threshold", 400)))
		"alertDelivered":
			return "relay"
		"alertDropped":
			return "dropped"
		"detectionChanged":
			var rise := DETECTION.find(payload.get("to", "")) > DETECTION.find(payload.get("from", ""))
			return "escalate_" + payload.get("to", "") if rise and payload.get("to", "") in DETECTION else "recover"
		"nodeHit":
			return "nodeHit"
		"nodeSuppressed":
			return "suppressed"
		"nodeRestored":
			return "restored"
		"nodeDestroyed":
			return "destroyed"
		"tamperSpike":
			return "tamper"
		"networkBlackout":
			return "blackout"
		"transitPriority":
			return "priority"
		"warning":
			return "warn_" + payload.kind if payload.get("kind", "") in ENEMIES else ""
		"arrivalWarning":
			return "sig_" + payload.kind if payload.get("kind", "") in ENEMIES else ""
		"studyEnded":
			return {"death":"runLost", "lockdown":"runLockdown"}.get(payload.get("result", ""), "")
	return ""

## 1, 2 or 3 for the Confidence thresholds 400, 700 and 900.
static func lock_level(threshold: int) -> int:
	var level := 1
	for i in LOCKS.size():
		if threshold >= LOCKS[i]:
			level = i + 1
	return level

## Every one-shot recipe by cue name. Warnings share one alarm core plus an enemy signature.
static func cues() -> Dictionary:
	var table := {
		"acquire": _cue(0.3, [
			{"wave":"noise","len":0.12,"level":0.07,"lp":0.18,"decay":20,"seed":11},
			{"at":0.02,"len":0.09,"f":880,"f2":1320,"level":0.2,"decay":14},
			{"at":0.11,"len":0.15,"f":1320,"level":0.18,"decay":18}]),
		"release": _cue(0.3, [
			{"len":0.24,"f":1100,"f2":560,"level":0.17,"decay":9},
			{"wave":"noise","at":0.2,"len":0.05,"level":0.05,"lp":0.3,"seed":12}]),
		"track": _cue(0.05, [
			{"len":0.02,"f":2400,"level":0.16,"decay":160},
			{"wave":"noise","len":0.012,"level":0.05,"hp":0.6,"seed":13}]),
		"lock1": _cue(0.3, [{"wave":"pulse","len":0.06,"f":990,"level":0.16,"repeat":[2, 0.1]}]),
		"lock2": _cue(0.34, [{"wave":"pulse","len":0.05,"f":1180,"level":0.17,"repeat":[3, 0.075]}]),
		"lock3": _cue(0.42, [{"wave":"pulse","len":0.38,"f":1400,"level":0.17,"am":[18, 0.8]},
			{"len":0.38,"f":700,"level":0.08}]),
		"relay": _cue(0.24, [{"wave":"fm","len":0.04,"f":1600,"ratio":2.0,"index":1.5,"level":0.12,"repeat":[3, 0.055]},
			{"wave":"noise","len":0.2,"level":0.025,"hp":0.4,"seed":14}]),
		"dropped": _cue(0.2, [{"len":0.05,"f":1600,"level":0.13},
			{"wave":"noise","at":0.05,"len":0.1,"level":0.1,"lp":0.3,"decay":30,"seed":15}]),
		"escalate_observed": _cue(0.42, [{"wave":"tri","len":0.16,"f":220,"level":0.22},
			{"wave":"tri","at":0.16,"len":0.24,"f":293.66,"level":0.22,"decay":4}]),
		"escalate_tracked": _cue(0.5, [{"wave":"tri","len":0.13,"f":293.66,"level":0.2},
			{"wave":"tri","at":0.13,"len":0.13,"f":349.23,"level":0.2},
			{"wave":"tri","at":0.26,"len":0.22,"f":440,"level":0.2,"decay":4}]),
		"escalate_hunted": _cue(0.5, [{"wave":"saw","len":0.09,"f":293.66,"level":0.16,"lp":0.4},
			{"wave":"saw","at":0.09,"len":0.09,"f":369.99,"level":0.16,"lp":0.4},
			{"wave":"saw","at":0.18,"len":0.09,"f":440,"level":0.16,"lp":0.4},
			{"wave":"saw","at":0.27,"len":0.2,"f":587.33,"level":0.16,"lp":0.4,"decay":5}]),
		"escalate_lockdown": _cue(0.9, [{"wave":"saw","len":0.85,"f":311.13,"level":0.12,"lp":0.3,"attack":0.05},
			{"wave":"saw","len":0.85,"f":329.63,"level":0.12,"lp":0.3,"attack":0.05},
			{"len":0.85,"f":620,"f2":930,"level":0.12,"vib":[3, 0.5]}]),
		"recover": _cue(0.45, [{"len":0.2,"f":587.33,"level":0.13,"decay":6},
			{"at":0.18,"len":0.26,"f":440,"level":0.13,"decay":5}]),
		"nodeHit": _cue(0.16, [{"wave":"fm","len":0.14,"f":1250,"ratio":1.41,"index":3,"level":0.18,"decay":30}]),
		"suppressed": _cue(0.42, [{"wave":"noise","len":0.36,"level":0.12,"lp":0.35,"am":[30, 0.7],"seed":16},
			{"len":0.38,"f":900,"f2":180,"level":0.14,"decay":3}]),
		"restored": _cue(0.42, [{"len":0.36,"f":180,"f2":900,"level":0.14},
			{"wave":"noise","at":0.34,"len":0.04,"level":0.08,"hp":0.5,"seed":17}]),
		"destroyed": _cue(0.6, [{"wave":"noise","len":0.3,"level":0.3,"lp":0.55,"decay":12,"seed":18},
			{"len":0.18,"f":70,"f2":40,"level":0.3,"decay":10},
			{"at":0.04,"len":0.3,"f":3200,"level":0.05,"decay":14},
			{"at":0.09,"len":0.3,"f":4100,"level":0.04,"decay":16},
			{"at":0.15,"len":0.3,"f":5300,"level":0.035,"decay":18}]),
		"tamper": _cue(0.44, [{"wave":"saw","len":0.4,"f":110,"level":0.2,"am":[25, 0.8],"lp":0.5},
			{"wave":"noise","len":0.3,"level":0.06,"hp":0.3,"decay":8,"seed":19}]),
		"blackout": _cue(1.25, [{"wave":"saw","len":1.2,"f":220,"f2":38,"level":0.18,"lp":0.25,"decay":1.5},
			{"len":1.2,"f":60,"level":0.1,"decay":2.5}]),
		"priority": _cue(0.42, [
			{"wave":"fm","len":0.14,"f":1174.66,"ratio":2.41,"index":1.8,"level":0.18,"decay":12},
			{"wave":"fm","at":0.10,"len":0.18,"f":880.0,"ratio":2.41,"index":1.4,"level":0.15,"decay":10},
			{"len":0.16,"at":0.16,"f":520,"f2":210,"level":0.12,"decay":14}]),
		"runLost": _cue(1.6, [{"wave":"saw","len":0.5,"f":293.66,"level":0.12,"lp":0.25,"decay":2},
			{"wave":"saw","at":0.35,"len":0.5,"f":233.08,"level":0.12,"lp":0.25,"decay":2},
			{"wave":"saw","at":0.7,"len":0.85,"f":146.83,"level":0.14,"lp":0.2,"decay":1.5},
			{"at":0.7,"len":0.85,"f":1000,"level":0.03,"release":0.3}]),
		"runLockdown": _cue(1.4, [{"len":1.0,"f":930,"f2":310,"level":0.13,"vib":[4, 0.8]},
			{"wave":"noise","at":1.0,"len":0.3,"level":0.25,"lp":0.2,"decay":10,"seed":20},
			{"at":1.0,"len":0.35,"f":55,"level":0.3,"decay":8}]),
		"defeat": _cue(0.24, [{"wave":"noise","len":0.16,"level":0.12,"lp":0.4,"decay":20,"seed":21},
			{"wave":"tri","len":0.2,"f":330,"f2":140,"level":0.12,"decay":10}]),
	}
	for kind in ENEMIES:
		var signature: Array = SIGNATURES[kind]
		table["sig_" + kind] = _cue(0.6, signature)
		table["warn_" + kind] = _cue(0.6, ALARM + signature)
	return table

# The shared attack-warning core: two rising pings, as before, so every warning still reads as one.
const ALARM := [{"len":0.12,"f":640,"f2":700,"level":0.16,"decay":10},
	{"at":0.13,"len":0.14,"f":640,"f2":720,"level":0.16,"decay":10}]
# One timbre per threat, so archetypes are distinct by ear (M04 enemy identity).
const SIGNATURES := {
	"fogAnalyticsCloud": [{"wave":"noise","len":0.55,"level":0.22,"lp":0.07,"attack":0.18,"decay":3,"seed":31},
		{"len":0.5,"f":150,"level":0.1,"attack":0.15,"decay":3}],
	"cableCarCorrelator": [{"wave":"fm","len":0.55,"f":520,"ratio":2.76,"index":5,"level":0.13,"decay":5},
		{"wave":"noise","len":0.5,"level":0.2,"lp":0.03,"decay":3,"seed":32}],
	"sutroSignalWitch": [{"len":0.5,"f":1046.5,"f2":1396.9,"level":0.12,"vib":[7, 0.6],"attack":0.04,"decay":2}],
	"victorianVendor": [{"len":0.05,"f":300,"f2":180,"level":0.22,"decay":60,"repeat":[2, 0.11]},
		{"at":0.25,"len":0.2,"f":1800,"f2":2400,"level":0.07,"decay":6}],
	"autonomousInformant": [{"wave":"pulse","len":0.012,"f":2000,"level":0.12,"repeat":[6, 0.035]},
		{"wave":"saw","len":0.3,"f":90,"level":0.12,"lp":0.12,"decay":5}],
	"interceptorDrone": [{"wave":"saw","len":0.45,"f":170,"f2":215,"level":0.16,"am":[45, 0.7],"lp":0.35}],
	"relayWarden": [{"len":0.5,"f":70,"level":0.26,"am":[6, 0.8]},
		{"len":0.5,"f":140,"level":0.1,"am":[6, 0.8]}],
	"improperSearchDaemon": [{"wave":"fm","len":0.55,"f":110,"ratio":3.5,"index":8,"level":0.13,"decay":3},
		{"wave":"noise","len":0.03,"level":0.12,"hp":0.4,"repeat":[3, 0.08],"seed":33}],
	"algorithmicModerate": [{"len":0.08,"f":90,"f2":45,"level":0.28,"decay":30},
		{"wave":"saw","len":0.55,"f":73.42,"level":0.14,"lp":0.12,"attack":0.08,"decay":2},
		{"wave":"saw","len":0.55,"f":110,"level":0.1,"lp":0.12,"attack":0.08,"decay":2}],
}

static func _cue(seconds: float, parts: Array) -> Dictionary:
	return {"seconds":seconds, "rate":CUE_RATE, "parts":parts}

static func _bed(parts: Array, seconds := BED_SECONDS) -> Dictionary:
	return {"seconds":seconds, "rate":BED_RATE, "loop":true, "parts":parts}

## Seamless district bed, or {} for a district without a profile.
static func bed(district: String) -> Dictionary:
	match district:
		"Residential Wedge": # dusk wind, window units, crickets, a far chime
			return _bed([{"wave":"noise","bed":true,"level":0.2,"lp":0.02,"am":[0.25, 0.4],"seed":41},
				{"bed":true,"f":60,"level":0.04}, {"bed":true,"f":120,"level":0.025},
				{"wave":"pulse","at":0.4,"len":0.035,"f":4400,"level":0.018,"repeat":[3, 0.06]},
				{"wave":"pulse","at":3.1,"len":0.035,"f":4600,"level":0.016,"repeat":[3, 0.06]},
				{"wave":"pulse","at":5.9,"len":0.035,"f":4400,"level":0.018,"repeat":[4, 0.06]},
				{"at":2.1,"len":1.6,"f":1568,"level":0.018,"decay":2.5},
				{"at":5.3,"len":1.6,"f":2093,"level":0.014,"decay":2.5}])
		"Transit Cut": # rail rumble, overhead line hum, distant joints
			return _bed([{"wave":"noise","bed":true,"level":0.3,"lp":0.012,"am":[0.125, 0.5],"seed":42},
				{"wave":"saw","bed":true,"f":100,"level":0.03,"lp":0.05}, {"bed":true,"f":150,"level":0.015},
				{"len":0.06,"f":140,"f2":90,"level":0.06,"decay":50,"repeat":[2, 0.18]},
				{"at":4.0,"len":0.06,"f":140,"f2":90,"level":0.05,"decay":50,"repeat":[2, 0.18]}])
		"Civic Plaza": # open air, murmur, fountain, pigeons
			return _bed([{"wave":"noise","bed":true,"level":0.12,"lp":0.08,"hp":0.02,"seed":43},
				{"wave":"noise","bed":true,"level":0.08,"lp":0.12,"hp":0.03,"am":[1.75, 0.35],"seed":44},
				{"wave":"noise","bed":true,"level":0.025,"hp":0.5,"am":[3.5, 0.5],"seed":45},
				{"at":1.7,"len":0.25,"f":520,"f2":440,"level":0.03,"vib":[9, 0.8],"decay":5},
				{"at":6.1,"len":0.25,"f":500,"f2":430,"level":0.025,"vib":[9, 0.8],"decay":5}])
		"Service Seam": # drizzle, ventilation, pipe drips
			return _bed([{"wave":"noise","bed":true,"level":0.08,"hp":0.35,"lp":0.6,"seed":46},
				{"wave":"noise","bed":true,"level":0.2,"lp":0.01,"seed":47},
				{"bed":true,"f":87,"level":0.05,"am":[0.5, 0.3]},
				{"at":0.6,"len":0.05,"f":1900,"f2":1500,"level":0.05,"decay":70},
				{"at":2.9,"len":0.05,"f":1700,"f2":1350,"level":0.04,"decay":70},
				{"at":4.4,"len":0.05,"f":2100,"f2":1650,"level":0.045,"decay":70},
				{"at":6.8,"len":0.05,"f":1800,"f2":1400,"level":0.04,"decay":70}])
		"Grid Junction": # transformer hum with beating, room tone, crackle
			return _bed([{"wave":"saw","bed":true,"f":100,"level":0.045,"lp":0.08,"am":[0.75, 0.3]},
				{"bed":true,"f":50,"level":0.06}, {"bed":true,"f":150.5,"level":0.02},
				{"wave":"noise","bed":true,"level":0.12,"lp":0.01,"seed":48},
				{"wave":"noise","at":1.3,"len":0.02,"level":0.05,"hp":0.7,"repeat":[2, 0.06],"seed":49},
				{"wave":"noise","at":4.9,"len":0.02,"level":0.04,"hp":0.7,"repeat":[3, 0.07],"seed":50}])
		"Authority Court": # hall drone on D and A, air, a slow metal swell
			return _bed([{"bed":true,"f":73.42,"level":0.06,"am":[0.125, 0.3]},
				{"bed":true,"f":110,"level":0.04}, {"bed":true,"f":146.83,"level":0.02},
				{"wave":"noise","bed":true,"level":0.12,"lp":0.03,"seed":51},
				{"wave":"fm","at":3.0,"len":3.5,"f":220,"ratio":1.5,"index":1.5,"level":0.025,"attack":1.0,"decay":0.8}])
		"Phoenix Steps": # water lapping, spray, gulls, a far horn
			return _bed([{"wave":"noise","bed":true,"level":0.28,"lp":0.04,"am":[0.375, 0.6],"seed":52},
				{"wave":"noise","bed":true,"level":0.04,"hp":0.3,"lp":0.5,"am":[0.375, 0.5],"seed":53},
				{"at":2.4,"len":0.35,"f":1700,"f2":1200,"level":0.03,"vib":[12, 0.5],"decay":4},
				{"at":2.9,"len":0.3,"f":1600,"f2":1150,"level":0.025,"vib":[12, 0.5],"decay":4},
				{"wave":"saw","at":5.0,"len":2.2,"f":69,"level":0.06,"lp":0.06,"attack":0.4,"decay":0.5}])
	return {}

## Short soft chime on entering a district, distinct per district. Visual twin: district name.
static func chime(district: String) -> Dictionary:
	var i := DISTRICTS.find(district)
	if i < 0:
		return {}
	var root: float = [392.0, 349.23, 440.0, 329.63, 466.16, 293.66, 523.25][i]
	return _cue(1.0, [{"len":0.8,"f":root,"level":0.07,"decay":4},
		{"at":0.12,"len":0.8,"f":root*1.5,"level":0.05,"decay":4}])

## Continuous surveillance layers: Exposure tension and the Lockdown siren (steady when reduced).
static func layers() -> Dictionary:
	return {
		"tension": {"seconds":4.0, "rate":BED_RATE, "loop":true, "parts":[
			{"wave":"saw","bed":true,"f":110,"level":0.09,"lp":0.05},
			{"wave":"saw","bed":true,"f":110.5,"level":0.09,"lp":0.05},
			{"bed":true,"f":220,"level":0.04,"am":[0.5, 0.5]},
			{"wave":"noise","bed":true,"level":0.05,"lp":0.02,"seed":61}]},
		"siren": {"seconds":4.0, "rate":BED_RATE, "loop":true, "parts":[
			{"bed":true,"f":620,"level":0.12,"vib":[0.5, 4.0]},
			{"bed":true,"f":1240,"level":0.03,"vib":[0.5, 4.0]}]},
		"sirenSteady": {"seconds":4.0, "rate":BED_RATE, "loop":true, "parts":[
			{"bed":true,"f":620,"level":0.1}, {"bed":true,"f":827,"level":0.06}]},
	}
