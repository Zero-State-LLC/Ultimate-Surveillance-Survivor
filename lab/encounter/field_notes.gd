extends RefCounted
## Read-only English projections for the frozen 001–003 tuning.
## The encounter remains the sole owner of offers, effects and eligibility.
const Study := preload("res://encounter.gd")
const Motion := Study.Movement

# One achievable way to earn the single slot. An ordinary Chorus root has
# just one echo. The third hit needs a separate Ricochet recipient.
static func sync_hint(selection: Dictionary) -> String:
	match Study.Arsenal.LOADOUTS[selection.kit]:
		"civicPulse":
			return "Sync   •   Land the third hit on the same foe."
		"chorus":
			if selection.get("mode","patrol") == "patrol":
				return "Group alerted foes to land your echo."
			return "Sync   •   With Ricochet Pulse, hit 3 foes in one shot."
		"afterimage":
			return "Sync   •   Break contact or dodge 3 m through a shot."
		"arcLoom":
			return "Sync   •   Suppress a Relay or hit 3 foes in one shot."
	return ""


static func seconds(ticks: int) -> String:
	return ("%.2f" % (float(ticks) / Motion.HZ)).trim_suffix("0").trim_suffix("0").trim_suffix(".")

static func interval(label: String, current: int, proposed: int) -> String:
	return "%s   %s → %s s" % [label,seconds(current),seconds(proposed)]

static func offer(state: Dictionary, id: String) -> Array:
	var build: Dictionary = state.build
	var perks: Array = build.get("perks",[])
	var pulse: Dictionary = state.get("pulse",{})
	var spec: String = build.get("specialization","")
	var suppression: int = state.get("nodes",{}).get("suppressionTicks",
		Study.Nodes.JAMMER_TICKS if id == "deadAir" else Study.Nodes.BASE_TICKS)
	var clear_time := 30 if spec == "shortMemory" else 60
	var recovery := 12 if "fieldDiscipline" in perks else 0
	var dodge := 12 if "quickRecovery" in perks else 0
	match id:
		"signalJammer":
			return [interval("Suppression",suppression,Study.Nodes.JAMMER_TICKS),
				"Shut a Camera, then cross while its shutter is down."]
		"ricochetPulse":
			if state.get("identity",{}).get("loadout") == "chorus":
				return ["Bounce targets   0 → 1","Kill near two alerted foes. A bounce and an echo can earn Sync."]
			return ["Bounce targets   0 → 1","Hit a Camera beside an alerted patrol."]
		"ghostStep":
			return [interval("Concealment",0,30),
				"Dodge across a field. Damage protection still lasts about %s s." % seconds(Motion.INVULNERABLE)]
		"deadAir":
			return [interval("Suppression",suppression,Study.Nodes.JAMMER_TICKS + 60),
				"Dodge just before a Fog pulse reaches you."]
		"shortMemory":
			return [interval("Recovery delay",clear_time-recovery,30-recovery),
				"Step behind cover between reports to shed Exposure."]
		"longWire":
			return ["Bounce reach   5 → 8 m","Use the nearer target to reach a distant pursuer."]
		"closedCircuit":
			if state.get("identity",{}).get("loadout") == "chorus":
				return ["Enemy trigger   Kill → Hit","Hit a foe near two alerted foes to earn Sync without a kill."]
			return ["Enemy trigger   Kill → Hit","Hit a surviving enemy beside an alerted patrol."]
		"longFade":
			return [interval("Concealment",30,48),"Dodge around a corner and leave a decoy behind."]
		"slipstream":
			return [interval("Clean dodge",Motion.COOLDOWN-dodge,54-dodge),
				"Clear the last live field unharmed to dodge again sooner."]
		"vitality","heal":
			var hp: int = pulse.get("hp",100)
			var cap: int = pulse.get("maxHp",100)
			var next_cap := cap + (20 if id == "vitality" else 0)
			var gain := mini(20,next_cap-hp)
			var action := "Take a bigger health reserve into the next fight." if id == "vitality" else (
				"Recover before the next crossing." if gain else "Already at full health. Healing adds nothing here.")
			return ["HP   %d/%d → %d/%d" % [hp,cap,hp+gain,next_cap],action]
		"quickRecovery":
			if spec == "slipstream":
				return [interval("Clean dodge",54,42),"Dodge out of sight, then dodge a second attack sooner."]
			return [interval("Dodge cooldown",Motion.COOLDOWN,Motion.COOLDOWN-12),
				"Get ready for the next charge sooner."]
		"fieldDiscipline":
			return [interval("Recovery delay",clear_time,maxi(18,clear_time-12)),
				"Use a shorter gap between Cameras to lose Exposure."]
		"kineticCadence":
			var gap := 26 if state.get("identity",{}).get("loadout") == "afterimage" else Study.Pulse.CADENCE
			return [interval("Shot interval",gap,maxi(18,gap-3)),"Fit more shots into a brief opening."]
		"breachGuard":
			return ["Hits blocked   0 → 1","Finish a core contract, then push through one hit." if state.has("contracts")
				else "Clear a Workshop checkpoint, then push through one hit."]
		"tacticalReserve":
			return ["Healing per clear   0 → 12 HP max","Finish a core contract to recover before moving on." if state.has("contracts")
				else "Clear a Workshop checkpoint to recover before moving on."]
	return ["",""]

## Pattern density follows Detection State, weapon effects use Exposure.
## Lockdown may remain latched after the score falls. Never promise a safe interval.
static func pressure(state: Dictionary) -> Array:
	if state.get("identity",{}).get("rulesetVersion") != Study.Density.VERSIONS_DENSITY.rulesetVersion:
		return []
	var exposure: int = state.contact.exposure
	var locked: bool = state.contact.detection == "lockdown"
	var threshold := 400 if exposure < 400 else (
		Study.Contact.HUNTED if exposure < Study.Contact.HUNTED else Study.Contact.LOCKDOWN)
	var now := "Exposure %d   •   %s" % [exposure,_effect(state,exposure,locked)]
	if locked and exposure >= Study.Contact.HUNTED:
		return [now,"Lockdown persists. Below 400, new volleys stop."]
	return [now,"At %d   •   %s" % [threshold,_effect(state,threshold,locked or threshold == Study.Contact.LOCKDOWN)]]

static func _effect(state: Dictionary, score: int, locked: bool) -> String:
	var tier := Study.Density.exposure_tier(score)
	var risk := "No new volleys"
	if tier:
		risk = "Rings or walls" if tier == 1 else "Rings, walls or spirals"
		if locked:
			risk = "Ring ×12, wall ×7 or spiral ×10"
	var branch: String = state.get("build",{}).get("branch","")
	var effect := "Base weapon"
	match state.identity.loadout:
		"civicPulse":
			var nodes: Dictionary = state.get("nodes",{})
			var offline := int(nodes.get("totalCameras",0))-int(nodes.get("activeCameras",0))
			if tier or offline >= 2:
				effect = "Focus/Sync pierces up to %d" % (1+maxi(1,tier))
		"afterimage":
			if tier or branch == "ghostStep":
				effect = "Prime creates a %d m decoy" % (3+tier+int(branch == "ghostStep"))
		"arcLoom":
			if tier or branch == "ricochetPulse":
				effect = "Mark up to %d nearby" % (tier+int(branch == "ricochetPulse"))
		"chorus":
			var count := tier+int(branch == "signalJammer")
			if count:
				effect = "Up to %d extra echoes" % count if count > 1 else "Up to 1 extra echo"
	return "%s   •   %s" % [risk,effect]
