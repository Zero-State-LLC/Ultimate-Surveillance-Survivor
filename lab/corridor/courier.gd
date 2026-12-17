extends RefCounted
## The courier: rigid-skinned low-poly figure, 17-bone skeleton and clips, generated at load.
##
## Design source: docs/art/CHARACTER_DESIGN_BIBLE.md. Hooded urban courier, faceless hood,
## weathered charcoal-olive long coat, ochre hood lining and shoulder patch, satchel, one knee
## pad. Locomotion is authored from foot targets with analytic two-bone IK so the planted foot
## moves backwards at exactly the gameplay speed: 4.5 m/s run, 0.5 s cycle.
##
## Bones rest unrotated in game space (X right, Y up, forward -Z). A pose is pitch (forward +),
## yaw (left +) and roll (right +) per bone.
const Part := preload("res://parts.gd")

const FPS := 60
const RUN_SPEED := 4.5      # metres per second. Kernel: 4 units per tick * 60 * 3/160.
const RUN_CYCLE := 0.5      # seconds for two steps
const STANCE := 0.36        # fraction of the cycle one foot is planted
const FRONT := 0.38         # where the ball of the foot lands, ahead of the root
const HIP_Y := 0.88
const KNEE_Y := 0.47
const ANKLE_Y := 0.09
const LEG_X := 0.10
const THIGH := HIP_Y - KNEE_Y
const SHIN := KNEE_Y - ANKLE_Y
const BALL := Vector2(0.16, -0.09)   # ball of the foot relative to the ankle: forward, up

## name: [head, parent, points up]. Order is bone index order; parents come first.
const BONES := {
	"hips": [Vector3(0, 0.90, 0), "", true],
	"spine": [Vector3(0, 1.02, 0), "hips", true],
	"chest": [Vector3(0, 1.22, 0), "spine", true],
	"head": [Vector3(0, 1.50, 0), "chest", true],
	"coat_L": [Vector3(-0.10, 0.90, 0.10), "hips", false],
	"coat_R": [Vector3(0.10, 0.90, 0.10), "hips", false],
	"satchel": [Vector3(-0.20, 0.98, 0.06), "hips", false],
	"upper_arm_L": [Vector3(-0.245, 1.42, 0), "chest", false],
	"forearm_L": [Vector3(-0.26, 1.14, 0), "upper_arm_L", false],
	"thigh_L": [Vector3(-LEG_X, HIP_Y, 0), "hips", false],
	"shin_L": [Vector3(-LEG_X, KNEE_Y, 0), "thigh_L", false],
	"foot_L": [Vector3(-LEG_X, ANKLE_Y, 0), "shin_L", false],
	"upper_arm_R": [Vector3(0.245, 1.42, 0), "chest", false],
	"forearm_R": [Vector3(0.26, 1.14, 0), "upper_arm_R", false],
	"thigh_R": [Vector3(LEG_X, HIP_Y, 0), "hips", false],
	"shin_R": [Vector3(LEG_X, KNEE_Y, 0), "thigh_R", false],
	"foot_R": [Vector3(LEG_X, ANKLE_Y, 0), "shin_R", false],
}
## name: [seconds, loops]
const CLIPS := {"idle": [3.0, true], "run": [RUN_CYCLE, true], "dodge": [0.2, false],
	"hurt": [0.3, false], "fire": [0.25, false], "defeat": [1.1, false], "complete": [1.0, false]}

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func body() -> Part:
	var m := Part.new()
	# Pelvis, belt and pouches.
	m.prism(_v(0, 0.93, 0), _v(0.33, 0.16, 0.24), "char", 1.0, 0.5, "hips")
	m.prism(_v(0, 1.005, 0), _v(0.36, 0.05, 0.27), "hide", 1.0, 0.5, "hips")
	m.box(_v(0.13, 0.97, -0.135), _v(0.075, 0.085, 0.05), "olive", "hips")
	m.box(_v(-0.05, 0.965, -0.14), _v(0.06, 0.07, 0.045), "hide", "hips")
	m.box(_v(0.0, 1.005, -0.14), _v(0.045, 0.04, 0.02), "brass", "hips")
	# Coat body: waist, ribcage, yoke. Flared so the silhouette reads as a long coat from above.
	m.prism(_v(0, 1.12, 0.005), _v(0.37, 0.2, 0.26), "coat", 1.08, 0.5, "spine")
	m.prism(_v(0, 1.33, 0.005), _v(0.41, 0.24, 0.285), "coat", 1.06, 0.5, "chest")
	m.prism(_v(0, 1.455, 0.0), _v(0.50, 0.07, 0.30), "olive", 0.86, 0.5, "chest")
	m.box(_v(0, 1.25, -0.148), _v(0.022, 0.40, 0.02), "ink", "chest")                    # placket
	m.box(_v(0.215, 1.47, 0.0), _v(0.12, 0.035, 0.2), "ochre", "chest", 0.0, 0.0, -0.25) # shoulder patch
	for sx in [-1.0, 1.0]:
		m.panel(_v(0.03 * sx, 1.46, -0.15), _v(0.16 * sx, 1.44, -0.145), _v(0.12 * sx, 1.28, -0.158), _v(0.03 * sx, 1.33, -0.16), "olive", "chest")
	# Satchel strap: right shoulder to left hip, front and back.
	m.panel(_v(0.17, 1.475, -0.11), _v(0.10, 1.475, -0.13), _v(-0.20, 1.03, -0.135), _v(-0.14, 1.01, -0.14), "hide", "chest")
	m.panel(_v(0.10, 1.475, 0.13), _v(0.17, 1.475, 0.11), _v(-0.14, 1.01, 0.155), _v(-0.20, 1.03, 0.15), "hide", "chest")
	# Satchel with a mint signal strip (the only glow on the body).
	m.box(_v(-0.235, 0.86, 0.05), _v(0.10, 0.22, 0.25), "hide", "satchel")
	m.box(_v(-0.24, 0.955, 0.05), _v(0.115, 0.06, 0.27), "olive", "satchel")
	m.box(_v(-0.292, 0.87, 0.05), _v(0.012, 0.03, 0.16), "g_mint", "satchel")
	m.box(_v(-0.29, 0.94, -0.02), _v(0.014, 0.035, 0.03), "brass", "satchel")
	# Coat skirt: front flaps on the thighs, split tails on their own bones.
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		m.panel(_v(0.015 * sx, 0.99, -0.135), _v(0.19 * sx, 0.99, -0.10), _v(0.215 * sx, 0.60, -0.125), _v(0.02 * sx, 0.58, -0.16), "coat", "thigh_" + side, 0.016)
		m.panel(_v(0.19 * sx, 0.99, -0.10), _v(0.19 * sx, 0.99, 0.10), _v(0.225 * sx, 0.57, 0.12), _v(0.215 * sx, 0.60, -0.125), "coat", "thigh_" + side, 0.016)
		m.panel(_v(0.19 * sx, 1.0, 0.10), _v(0.012 * sx, 1.0, 0.14), _v(0.016 * sx, 0.47, 0.19), _v(0.235 * sx, 0.50, 0.15), "coat", "coat_" + side, 0.018)
		m.panel(_v(0.02 * sx, 0.52, 0.192), _v(0.23 * sx, 0.545, 0.155), _v(0.235 * sx, 0.50, 0.156), _v(0.016 * sx, 0.47, 0.196), "olive", "coat_" + side, 0.02)
	# Head: neck, faceless void, hood shell with ochre lining and a peaked crown.
	m.frustum(_v(0, 1.46, 0.0), _v(0, 1.54, 0.0), 0.06, 0.055, "ink", 6, "head")
	m.prism(_v(0, 1.63, -0.02), _v(0.20, 0.20, 0.20), "ink", 0.92, 0.5, "head")
	m.prism(_v(0, 1.64, 0.02), _v(0.29, 0.27, 0.30), "coat", 0.78, 0.5, "head")
	m.prism(_v(0, 1.785, 0.045), _v(0.215, 0.06, 0.22), "olive", 0.55, 0.5, "head")
	m.box(_v(0, 1.735, -0.118), _v(0.25, 0.05, 0.085), "ochre", "head", 0.35)            # hood brim lining
	for sx in [-1.0, 1.0]:
		m.box(_v(0.118 * sx, 1.63, -0.10), _v(0.035, 0.19, 0.075), "ochre", "head")
	m.box(_v(0, 1.54, -0.105), _v(0.19, 0.06, 0.06), "olive", "head")                    # scarf
	m.panel(_v(-0.12, 1.56, 0.15), _v(0.12, 1.56, 0.15), _v(0.09, 1.40, 0.185), _v(-0.09, 1.40, 0.185), "coat", "chest", 0.02)  # hood drape
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		# Arms: sleeve, cuff patch, glove.
		m.frustum(_v(0.245 * sx, 1.44, 0), _v(0.26 * sx, 1.15, 0), 0.075, 0.06, "coat", 6, "upper_arm_" + side)
		m.frustum(_v(0.245 * sx, 1.455, 0), _v(0.245 * sx, 1.40, 0), 0.085, 0.082, "olive", 6, "upper_arm_" + side)
		m.frustum(_v(0.26 * sx, 1.15, 0), _v(0.265 * sx, 0.93, 0), 0.058, 0.05, "coat", 6, "forearm_" + side)
		m.frustum(_v(0.265 * sx, 0.955, 0), _v(0.265 * sx, 0.915, 0), 0.058, 0.058, "ochre", 6, "forearm_" + side)
		m.prism(_v(0.265 * sx, 0.865, -0.005), _v(0.07, 0.10, 0.085), "ink", 0.8, 0.5, "forearm_" + side)
		# Legs: trousers, boots. Narrow stance, fuller thighs than the 2.0 sprite ("twiggy" note).
		m.frustum(_v(LEG_X * sx, HIP_Y + 0.02, 0), _v(LEG_X * sx, KNEE_Y, 0), 0.088, 0.068, "char", 6, "thigh_" + side)
		m.frustum(_v(LEG_X * sx, KNEE_Y + 0.02, 0), _v(LEG_X * sx, ANKLE_Y + 0.11, 0), 0.066, 0.052, "char", 6, "shin_" + side)
		m.frustum(_v(LEG_X * sx, ANKLE_Y + 0.15, 0), _v(LEG_X * sx, ANKLE_Y - 0.01, 0), 0.062, 0.066, "ink", 6, "shin_" + side)
		m.box(_v(LEG_X * sx, 0.045, -0.055), _v(0.105, 0.09, 0.27), "ink", "foot_" + side)
		m.box(_v(LEG_X * sx, 0.012, -0.055), _v(0.115, 0.024, 0.285), "char", "foot_" + side)
		m.box(_v(LEG_X * sx, 0.085, -0.10), _v(0.085, 0.03, 0.11), "hide", "foot_" + side)
	m.prism(_v(LEG_X, KNEE_Y + 0.01, -0.062), _v(0.12, 0.12, 0.05), "ochre", 0.85, 0.55, "shin_R")   # the one knee pad
	return m

## Sagittal two-bone IK. hip and ankle are (forward, up). Returns thigh and shin pitch.
static func leg_ik(hip: Vector2, ankle: Vector2) -> Vector2:
	var dx := ankle.x - hip.x
	var dy := hip.y - ankle.y
	var reach := minf(Vector2(dx, dy).length(), THIGH + SHIN - 1e-4)
	var knee := acos(clampf((THIGH * THIGH + SHIN * SHIN - reach * reach) / (2 * THIGH * SHIN), -1.0, 1.0))
	var inner := acos(clampf((THIGH * THIGH + reach * reach - SHIN * SHIN) / (2 * THIGH * reach), -1.0, 1.0))
	return Vector2(atan2(dx, dy) + inner, -(PI - knee))

## Ankle position when the ball of the foot is at `ball` and the foot is pitched (toes up +).
static func ankle_from_ball(ball: Vector2, pitch: float) -> Vector2:
	var f := -BALL
	return Vector2(ball.x + f.x * cos(pitch) - f.y * sin(pitch), ball.y + f.x * sin(pitch) + f.y * cos(pitch))

static func hermite(p0: float, p1: float, m0: float, m1: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * p0 + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * p1 + (u3 - u2) * m1

## A pose is bone -> Vector3(pitch, yaw, roll), plus "hips_offset" -> (right, up, forward).
static func _rot(p: Dictionary, bone: String, pitch := 0.0, yaw := 0.0, roll := 0.0) -> void:
	p[bone] = Vector3(pitch, yaw, roll)

## feet: side -> Vector3(ball forward, ball up, foot pitch), root relative.
static func _legs(p: Dictionary, hip_up: float, feet: Dictionary, pelvis_yaw := 0.0, hip_forward := 0.0) -> void:
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var foot: Vector3 = feet[side]
		var hip := Vector2(hip_forward + LEG_X * sx * sin(pelvis_yaw), hip_up)
		var bend := leg_ik(hip, ankle_from_ball(Vector2(foot.x, foot.y), foot.z))
		_rot(p, "thigh_" + side, bend.x)
		_rot(p, "shin_" + side, bend.y)
		_rot(p, "foot_" + side, foot.z - bend.x - bend.y)
	var side_shift: float = p.get("hips_offset", Vector3.ZERO).x
	p["hips_offset"] = Vector3(side_shift, hip_up - HIP_Y, hip_forward)

## Where the ball of one foot is during the run, root relative: (forward, up, foot pitch).
## q is that foot's own phase, 0 at landing.
static func run_foot(q: float) -> Vector3:
	var travel := RUN_SPEED * RUN_CYCLE * STANCE
	var back := FRONT - travel
	if q < STANCE:
		var planted := q / STANCE
		return Vector3(FRONT - travel * planted, 0.0, -0.78 * pow(maxf(0.0, (planted - 0.45) / 0.55), 1.6))
	var u := (q - STANCE) / (1.0 - STANCE)
	var swing := RUN_CYCLE * (1.0 - STANCE)
	# Leave and land already moving backwards at ground speed: no scuff at contact.
	var forward := hermite(back, FRONT, -RUN_SPEED * swing, -RUN_SPEED * swing, u)
	var lift := 0.24 * pow(maxf(0.0, sin(PI * u)), 1.3) + 0.10 * pow(sin(PI * minf(1.0, u * 1.9)), 2.0)
	var pitch := -0.78 * (1.0 - u) * (1.0 - u) - 0.55 * sin(PI * u) * (1.0 - u)
	return Vector3(forward, lift, pitch)

## t in cycles. Left foot lands at t = 0.
static func run_pose(t: float) -> Dictionary:
	var p := {}
	var cyc := TAU * t
	var feet := {"L": run_foot(fposmod(t, 1.0)), "R": run_foot(fposmod(t + 0.5, 1.0))}
	var hip_up := 0.80 - 0.05 * cos(2 * cyc - TAU * STANCE)
	var pelvis_yaw := -0.11 * cos(cyc)
	_legs(p, hip_up, feet, pelvis_yaw)
	_rot(p, "hips", 0.0, pelvis_yaw, 0.035 * sin(cyc))
	_rot(p, "spine", 0.20 + 0.03 * cos(2 * cyc), -pelvis_yaw * 0.6, -0.03 * sin(cyc))
	var chest_yaw := 0.26 * cos(cyc)
	_rot(p, "chest", 0.10, chest_yaw - pelvis_yaw * 0.4)
	_rot(p, "head", -0.26 + 0.02 * cos(2 * cyc + 0.6), -chest_yaw * 0.85)
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		var a := cyc + (PI if side == "L" else 0.0)      # the right arm leads when the left foot lands
		_rot(p, "upper_arm_" + side, 0.05 + 0.82 * cos(a), 0.0, 0.13 * sx)
		_rot(p, "forearm_" + side, 1.35 + 0.42 * cos(a - 0.5))
		var lag := cyc + (0.0 if side == "L" else PI) - 1.2
		_rot(p, "coat_" + side, -0.62 + 0.30 * sin(lag) + 0.06 * cos(2 * cyc))
	_rot(p, "satchel", -0.10 + 0.14 * sin(2 * cyc - 0.9), 0.0, 0.05 * sin(cyc))
	return p

## t in 0..1 over a 3 s loop. Wary: slow weight shift and a head scan.
static func idle_pose(t: float) -> Dictionary:
	var p := {}
	var sway := sin(TAU * t)
	var breath := sin(2 * TAU * t)
	p["hips_offset"] = Vector3(0.014 * sway, 0, 0)
	_legs(p, 0.855 - 0.004 * breath, {"L": Vector3(0.19, 0, 0), "R": Vector3(0.12, 0, 0)})
	_rot(p, "hips", 0.0, 0.03 * sway, 0.025 * sway)
	_rot(p, "spine", 0.05 + 0.012 * breath, 0.0, -0.03 * sway)
	_rot(p, "chest", 0.04 + 0.018 * breath, 0.04 * sin(TAU * t + 0.5))
	var scan := sin(TAU * t + 0.3)
	_rot(p, "head", -0.02 - 0.02 * breath, 0.38 * scan * sqrt(absf(scan)), 0.0)
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		_rot(p, "upper_arm_" + side, 0.04 + 0.02 * breath * sx, 0.0, 0.09 * sx)
		_rot(p, "forearm_" + side, 0.22 + 0.03 * breath)
		_rot(p, "coat_" + side, -0.03 + 0.02 * sin(TAU * t + sx))
	_rot(p, "satchel", 0.02 * sway)
	return p

## t in 0..1 over 0.2 s. Low committed dash; holds the last frame while the dodge is active.
static func dodge_pose(t: float) -> Dictionary:
	var k := 1.0 - pow(1.0 - minf(1.0, t / 0.4), 3.0)
	var p := {}
	_legs(p, 0.80 - 0.20 * k, {"L": Vector3(0.38 + 0.10 * k, 0.02 * k, 0.15 * k),
		"R": Vector3(-0.20 - 0.38 * k, 0.03 + 0.05 * k, -0.9 * k)}, 0.0, 0.10 * k)
	_rot(p, "spine", 0.20 + 0.42 * k)
	_rot(p, "chest", 0.10 + 0.22 * k, 0.25 * k)
	_rot(p, "head", -0.26 - 0.30 * k)
	_rot(p, "upper_arm_L", 0.6 - 1.5 * k, 0.0, -0.13 - 0.25 * k)
	_rot(p, "forearm_L", 1.2 - 0.9 * k)
	_rot(p, "upper_arm_R", -0.4 - 0.5 * k, 0.0, 0.13 + 0.3 * k)
	_rot(p, "forearm_R", 0.9 - 0.5 * k)
	for side in ["L", "R"]:
		_rot(p, "coat_" + side, -0.5 - 0.55 * k)
	_rot(p, "satchel", -0.1 - 0.5 * k)
	return p

## Upper-body flinch, 0.3 s. Played as a filtered one-shot over locomotion.
static func hurt_pose(t: float) -> Dictionary:
	var k := pow(maxf(0.0, sin(PI * t)), 0.7) if t < 1.0 else 0.0
	var p := {}
	_rot(p, "spine", -0.22 * k, 0.10 * k)
	_rot(p, "chest", -0.26 * k, 0.16 * k, 0.10 * k)
	_rot(p, "head", 0.34 * k, -0.2 * k)
	_rot(p, "upper_arm_L", -0.3 * k, 0.0, -0.09 - 0.55 * k)
	_rot(p, "forearm_L", 0.22 + 0.9 * k)
	_rot(p, "upper_arm_R", -0.2 * k, 0.0, 0.09 + 0.45 * k)
	_rot(p, "forearm_R", 0.22 + 0.7 * k)
	return p

## Right-arm flick for the auto-targeted pulse. It fires about twice a second, so the elbow
## stays bent and the arm never locks out.
static func fire_pose(t: float) -> Dictionary:
	var k := sin(PI * minf(1.0, t * 1.6) * 0.5) if t < 0.3 else pow(cos((t - 0.3) / 0.7 * PI * 0.5), 2.0)
	var p := {}
	_rot(p, "chest", 0.04, 0.10 * k)
	_rot(p, "upper_arm_R", 0.62 * k, 0.0, 0.09 + 0.10 * k)
	_rot(p, "forearm_R", 1.05 + 0.35 * k)
	return p

## 1.1 s. Knees give, the body folds forward and settles.
static func defeat_pose(t: float) -> Dictionary:
	var a := pow(minf(1.0, t / 0.45), 2.0)
	var b := smoothstep(0.0, 1.0, (t - 0.4) / 0.5)
	var p := {}
	_legs(p, 0.855 - 0.40 * a - 0.10 * b, {"L": Vector3(0.19 + 0.05 * a, 0, 0),
		"R": Vector3(0.12 - 0.30 * a, 0, -0.9 * a)}, 0.0, 0.06 * a + 0.10 * b)
	_rot(p, "hips", 0.0, 0.2 * b, 0.12 * b)
	_rot(p, "spine", 0.05 + 0.35 * a + 0.55 * b, 0.1 * b)
	_rot(p, "chest", 0.04 + 0.25 * a + 0.30 * b)
	_rot(p, "head", 0.45 * a + 0.25 * b, 0.2 * b)
	for side in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		_rot(p, "upper_arm_" + side, 0.1 + 0.5 * a + 0.5 * b, 0.0, sx * (0.09 + 0.25 * a))
		_rot(p, "forearm_" + side, 0.22 + 0.5 * a)
		_rot(p, "coat_" + side, -0.03 + 0.3 * b)
	return p

## 1.0 s then hold. Stands down, shoulders drop, looks up toward the exit signal.
static func complete_pose(t: float) -> Dictionary:
	var k := t * t * (3 - 2 * t)
	var p := idle_pose(0.0)
	_rot(p, "spine", 0.05 - 0.07 * k)
	_rot(p, "chest", 0.04 - 0.08 * k)
	_rot(p, "head", -0.02 - 0.32 * k, 0.12 * (1 - k))
	_rot(p, "upper_arm_R", 0.04 + 0.5 * sin(PI * k), 0.0, 0.09)
	_rot(p, "forearm_R", 0.22 + 1.2 * sin(PI * k))
	return p

static func pose(clip: String, t: float) -> Dictionary:
	match clip:
		"idle": return idle_pose(t)
		"run": return run_pose(t)
		"dodge": return dodge_pose(t)
		"hurt": return hurt_pose(t)
		"fire": return fire_pose(t)
		"defeat": return defeat_pose(t)
		"complete": return complete_pose(t)
	return {}

## Bone rotation for one pose entry. Limbs hang down, so their forward pitch turns the other way.
static func turn(bone: String, angles: Vector3) -> Quaternion:
	var pitch := -angles.x if BONES[bone][2] else angles.x
	return (Basis(Vector3.BACK, -angles.z) * Basis(Vector3.UP, angles.y) * Basis(Vector3.RIGHT, pitch)).get_rotation_quaternion()

static func _rest(bone: String) -> Vector3:
	var parent: String = BONES[bone][1]
	return BONES[bone][0] - (BONES[parent][0] if parent != "" else Vector3.ZERO)

static func _clip(label: String) -> Animation:
	var seconds: float = CLIPS[label][0]
	var clip := Animation.new()
	clip.length = seconds
	clip.loop_mode = Animation.LOOP_LINEAR if CLIPS[label][1] else Animation.LOOP_NONE
	var tracks := {}
	for bone in BONES:
		tracks[bone] = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(tracks[bone], NodePath("Skeleton:" + bone))
	var shift := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(shift, NodePath("Skeleton:hips"))
	var frames := roundi(seconds * FPS)
	for frame in frames + 1:
		var at := float(frame) / FPS
		var p := pose(label, float(frame) / frames)
		for bone in BONES:
			clip.rotation_track_insert_key(tracks[bone], at, turn(bone, p.get(bone, Vector3.ZERO)))
		var offset: Vector3 = p.get("hips_offset", Vector3.ZERO)
		clip.position_track_insert_key(shift, at, _rest("hips") + Vector3(offset.x, offset.y, -offset.z))
	return clip

## Figure > Skeleton > CourierBody, with an AnimationPlayer holding the clips.
static func build() -> Node3D:
	var figure := Node3D.new()
	figure.name = "Figure"
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton"
	var index := {}
	for bone in BONES:
		index[bone] = skeleton.add_bone(bone)
		var parent: String = BONES[bone][1]
		if parent != "":
			skeleton.set_bone_parent(index[bone], index[parent])
		skeleton.set_bone_rest(index[bone], Transform3D(Basis.IDENTITY, _rest(bone)))
	skeleton.reset_bone_poses()
	figure.add_child(skeleton)
	var mesh := MeshInstance3D.new()
	mesh.name = "CourierBody"
	mesh.mesh = body().build(Vector3.ZERO, index)
	mesh.skin = skeleton.create_skin_from_rest_transforms()
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	var library := AnimationLibrary.new()
	for label in CLIPS:
		library.add_animation(label, _clip(label))
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	figure.add_child(player)
	player.add_animation_library("", library)
	return figure
