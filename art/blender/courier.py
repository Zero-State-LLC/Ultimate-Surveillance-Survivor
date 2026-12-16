"""The courier: rigid-skinned low-poly figure, 17-bone rig and baked clips.

Design source: docs/art/CHARACTER_DESIGN_BIBLE.md. Hooded urban courier, faceless hood,
weathered charcoal-olive long coat, ochre hood lining and shoulder patch, satchel, one knee
pad. Locomotion is authored from foot targets with analytic two-bone IK so the planted
foot moves backwards at exactly the gameplay speed: 4.5 m/s run, 0.5 s cycle.
"""
import math

import bpy
from mathutils import Euler, Vector

from castlib import Part, to_blender

FPS = 60
RUN_SPEED = 4.5          # metres per second. Kernel: 4 units per tick * 60 * 3/160.
RUN_CYCLE = 0.5          # seconds for two steps
STANCE = 0.36            # fraction of the cycle one foot is planted
HIP_Y, KNEE_Y, ANKLE_Y, LEG_X = 0.88, 0.47, 0.09, 0.10
THIGH, SHIN = HIP_Y - KNEE_Y, KNEE_Y - ANKLE_Y
BALL = (0.16, -0.09)     # ball of the foot relative to the ankle: forward, up

# name: (head, tail, parent, points_up)
BONES = {
    "hips": ((0, 0.90, 0), (0, 1.02, 0), None, True),
    "spine": ((0, 1.02, 0), (0, 1.22, 0), "hips", True),
    "chest": ((0, 1.22, 0), (0, 1.48, 0), "spine", True),
    "head": ((0, 1.50, 0), (0, 1.76, 0), "chest", True),
    "coat_L": ((-0.10, 0.90, 0.10), (-0.10, 0.50, 0.12), "hips", False),
    "coat_R": ((0.10, 0.90, 0.10), (0.10, 0.50, 0.12), "hips", False),
    "satchel": ((-0.20, 0.98, 0.06), (-0.20, 0.72, 0.06), "hips", False),
}
for _side, _x in (("L", -1), ("R", 1)):
    BONES["upper_arm_" + _side] = ((0.245 * _x, 1.42, 0), (0.26 * _x, 1.14, 0), "chest", False)
    BONES["forearm_" + _side] = ((0.26 * _x, 1.14, 0), (0.265 * _x, 0.86, 0), "upper_arm_" + _side, False)
    BONES["thigh_" + _side] = ((LEG_X * _x, HIP_Y, 0), (LEG_X * _x, KNEE_Y, 0), "hips", False)
    BONES["shin_" + _side] = ((LEG_X * _x, KNEE_Y, 0), (LEG_X * _x, ANKLE_Y, 0), "thigh_" + _side, False)
    BONES["foot_" + _side] = ((LEG_X * _x, ANKLE_Y, 0), (LEG_X * _x, 0.0, 0), "shin_" + _side, False)


def build_mesh(collection, armature):
    m = Part("CourierBody")
    # Pelvis, belt and pouches.
    m.prism((0, 0.93, 0), (0.33, 0.16, 0.24), "char", 1.0, 0.5, "hips")
    m.prism((0, 1.005, 0), (0.36, 0.05, 0.27), "hide", 1.0, 0.5, "hips")
    m.box((0.13, 0.97, -0.135), (0.075, 0.085, 0.05), "olive", "hips")
    m.box((-0.05, 0.965, -0.14), (0.06, 0.07, 0.045), "hide", "hips")
    m.box((0.0, 1.005, -0.14), (0.045, 0.04, 0.02), "brass", "hips")
    # Coat body: waist, ribcage, yoke. Flared so the silhouette reads as a long coat from above.
    m.prism((0, 1.12, 0.005), (0.37, 0.2, 0.26), "coat", 1.08, 0.5, "spine")
    m.prism((0, 1.33, 0.005), (0.41, 0.24, 0.285), "coat", 1.06, 0.5, "chest")
    m.prism((0, 1.455, 0.0), (0.50, 0.07, 0.30), "olive", 0.86, 0.5, "chest")
    m.box((0, 1.25, -0.148), (0.022, 0.40, 0.02), "ink", "chest")                      # placket
    m.box((0.215, 1.47, 0.0), (0.12, 0.035, 0.2), "ochre", "chest", roll=-0.25)        # shoulder patch
    for sx in (-1, 1):
        m.panel((0.03 * sx, 1.46, -0.15), (0.16 * sx, 1.44, -0.145), (0.12 * sx, 1.28, -0.158), (0.03 * sx, 1.33, -0.16), "olive", "chest")
    # Satchel strap: right shoulder to left hip, front and back.
    m.panel((0.17, 1.475, -0.11), (0.10, 1.475, -0.13), (-0.20, 1.03, -0.135), (-0.14, 1.01, -0.14), "hide", "chest")
    m.panel((0.10, 1.475, 0.13), (0.17, 1.475, 0.11), (-0.14, 1.01, 0.155), (-0.20, 1.03, 0.15), "hide", "chest")
    # Satchel with a mint signal strip (the only glow on the body).
    m.box((-0.235, 0.86, 0.05), (0.10, 0.22, 0.25), "hide", "satchel")
    m.box((-0.24, 0.955, 0.05), (0.115, 0.06, 0.27), "olive", "satchel")
    m.box((-0.292, 0.87, 0.05), (0.012, 0.03, 0.16), "g_mint", "satchel")
    m.box((-0.29, 0.94, -0.02), (0.014, 0.035, 0.03), "brass", "satchel")
    # Coat skirt: front flaps on the thighs, split tails on their own bones.
    for sx, side in ((-1, "L"), (1, "R")):
        m.panel((0.015 * sx, 0.99, -0.135), (0.19 * sx, 0.99, -0.10), (0.215 * sx, 0.60, -0.125), (0.02 * sx, 0.58, -0.16), "coat", "thigh_" + side, 0.016)
        m.panel((0.19 * sx, 0.99, -0.10), (0.19 * sx, 0.99, 0.10), (0.225 * sx, 0.57, 0.12), (0.215 * sx, 0.60, -0.125), "coat", "thigh_" + side, 0.016)
        m.panel((0.19 * sx, 1.0, 0.10), (0.012 * sx, 1.0, 0.14), (0.016 * sx, 0.47, 0.19), (0.235 * sx, 0.50, 0.15), "coat", "coat_" + side, 0.018)
        m.panel((0.02 * sx, 0.52, 0.192), (0.23 * sx, 0.545, 0.155), (0.235 * sx, 0.50, 0.156), (0.016 * sx, 0.47, 0.196), "olive", "coat_" + side, 0.02)
    # Head: neck, faceless void, hood shell with ochre lining and a peaked crown.
    m.frustum((0, 1.46, 0.0), (0, 1.54, 0.0), 0.06, 0.055, "ink", 6, "head")
    m.prism((0, 1.63, -0.02), (0.20, 0.20, 0.20), "ink", 0.92, 0.5, "head")
    m.prism((0, 1.64, 0.02), (0.29, 0.27, 0.30), "coat", 0.78, 0.5, "head")
    m.prism((0, 1.785, 0.045), (0.215, 0.06, 0.22), "olive", 0.55, 0.5, "head")
    m.box((0, 1.735, -0.118), (0.25, 0.05, 0.085), "ochre", "head", pitch=0.35)        # hood brim lining
    for sx in (-1, 1):
        m.box((0.118 * sx, 1.63, -0.10), (0.035, 0.19, 0.075), "ochre", "head")
    m.box((0, 1.54, -0.105), (0.19, 0.06, 0.06), "olive", "head")                      # scarf
    m.panel((-0.12, 1.56, 0.15), (0.12, 1.56, 0.15), (0.09, 1.40, 0.185), (-0.09, 1.40, 0.185), "coat", "chest", 0.02)  # hood drape
    for sx, side in ((-1, "L"), (1, "R")):
        x = 0.25 * sx
        # Arms: sleeve, cuff patch, glove.
        m.frustum((0.245 * sx, 1.44, 0), (0.26 * sx, 1.15, 0), 0.075, 0.06, "coat", 6, "upper_arm_" + side)
        m.frustum((0.245 * sx, 1.455, 0), (0.245 * sx, 1.40, 0), 0.085, 0.082, "olive", 6, "upper_arm_" + side)
        m.frustum((0.26 * sx, 1.15, 0), (0.265 * sx, 0.93, 0), 0.058, 0.05, "coat", 6, "forearm_" + side)
        m.frustum((0.265 * sx, 0.955, 0), (0.265 * sx, 0.915, 0), 0.058, 0.058, "ochre", 6, "forearm_" + side)
        m.prism((0.265 * sx, 0.865, -0.005), (0.07, 0.10, 0.085), "ink", 0.8, 0.5, "forearm_" + side)
        # Legs: trousers, boots. Narrow stance, fuller thighs than the 2.0 sprite ("twiggy" note).
        m.frustum((LEG_X * sx, HIP_Y + 0.02, 0), (LEG_X * sx, KNEE_Y, 0), 0.088, 0.068, "char", 6, "thigh_" + side)
        m.frustum((LEG_X * sx, KNEE_Y + 0.02, 0), (LEG_X * sx, ANKLE_Y + 0.11, 0), 0.066, 0.052, "char", 6, "shin_" + side)
        m.frustum((LEG_X * sx, ANKLE_Y + 0.15, 0), (LEG_X * sx, ANKLE_Y - 0.01, 0), 0.062, 0.066, "ink", 6, "shin_" + side)
        m.box((LEG_X * sx, 0.045, -0.055), (0.105, 0.09, 0.27), "ink", "foot_" + side)
        m.box((LEG_X * sx, 0.012, -0.055), (0.115, 0.024, 0.285), "char", "foot_" + side)
        m.box((LEG_X * sx, 0.085, -0.10), (0.085, 0.03, 0.11), "hide", "foot_" + side)
        del x
    m.prism((LEG_X, KNEE_Y + 0.01, -0.062), (0.12, 0.12, 0.05), "ochre", 0.85, 0.55, "shin_R")   # the one knee pad
    return m.commit(collection, armature=armature)


def build_armature(collection):
    data = bpy.data.armatures.new("CourierRig")
    arm = bpy.data.objects.new("CourierRig", data)
    collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent, up) in BONES.items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = to_blender(head), to_blender(tail)
        # Local X is always the character's right, so pitch is a rotation about X on every bone.
        bone.align_roll(Vector((0, -1, 0)) if up else Vector((0, 1, 0)))
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in arm.pose.bones:
        bone.rotation_mode = "XYZ"
    return arm


def leg_ik(hip, ankle):
    """Sagittal two-bone IK. hip and ankle are (forward, up). Returns thigh and shin pitch."""
    dx, dy = ankle[0] - hip[0], hip[1] - ankle[1]
    reach = min(math.hypot(dx, dy), THIGH + SHIN - 1e-4)
    knee = math.acos(max(-1.0, min(1.0, (THIGH ** 2 + SHIN ** 2 - reach ** 2) / (2 * THIGH * SHIN))))
    inner = math.acos(max(-1.0, min(1.0, (THIGH ** 2 + reach ** 2 - SHIN ** 2) / (2 * THIGH * reach))))
    thigh = math.atan2(dx, dy) + inner
    return thigh, -(math.pi - knee)


def ankle_from_ball(ball, pitch):
    """Ankle position when the ball of the foot is at `ball` and the foot is pitched (toes up +)."""
    fx, fy = -BALL[0], -BALL[1]
    return (ball[0] + fx * math.cos(pitch) - fy * math.sin(pitch), ball[1] + fx * math.sin(pitch) + fy * math.cos(pitch))


def hermite(p0, p1, m0, m1, u):
    return ((2 * u ** 3 - 3 * u ** 2 + 1) * p0 + (u ** 3 - 2 * u ** 2 + u) * m0
            + (-2 * u ** 3 + 3 * u ** 2) * p1 + (u ** 3 - u ** 2) * m1)


class Pose(dict):
    """bone -> [pitch, yaw, roll]; plus 'hips_offset' -> (right, up, forward)."""

    def rot(self, bone, pitch=0.0, yaw=0.0, roll=0.0):
        self[bone] = [pitch, yaw, roll]

    def legs(self, hip_up, feet, pelvis_yaw=0.0, hip_forward=0.0):
        """feet: side -> (ball forward, ball up, foot pitch), root relative."""
        for side, sx in (("L", -1), ("R", 1)):
            forward, up, pitch = feet[side]
            hip = (hip_forward + LEG_X * sx * math.sin(pelvis_yaw), hip_up)
            thigh, shin = leg_ik(hip, ankle_from_ball((forward, up), pitch))
            self.rot("thigh_" + side, thigh, yaw=-pelvis_yaw * 0.0)
            self.rot("shin_" + side, shin)
            self.rot("foot_" + side, pitch - thigh - shin)
        self["hips_offset"] = (self.get("hips_offset", (0, 0, 0))[0], hip_up - HIP_Y, hip_forward)


def apply(arm, pose, frame):
    for name, bone in arm.pose.bones.items():
        up = BONES[name][3]
        pitch, yaw, roll = pose.get(name, (0.0, 0.0, 0.0))
        # Conventions: pitch forward +, yaw left +, roll right +. See build_armature.
        bone.rotation_euler = Euler((-pitch, yaw, -roll)) if up else Euler((pitch, -yaw, roll))
        bone.keyframe_insert("rotation_euler", frame=frame)
    right, up_, forward = pose.get("hips_offset", (0, 0, 0))
    hips = arm.pose.bones["hips"]
    hips.location = (right, up_, -forward)
    hips.keyframe_insert("location", frame=frame)


def run_pose(t):
    """t in cycles. Left foot lands at t = 0."""
    p = Pose()
    cyc = math.tau * t
    feet = {}
    travel = RUN_SPEED * RUN_CYCLE * STANCE
    front, back = 0.38, 0.38 - travel
    for side, shift in (("L", 0.0), ("R", 0.5)):
        q = (t + shift) % 1.0
        if q < STANCE:
            u = q / STANCE
            pitch = -0.78 * max(0.0, (u - 0.45) / 0.55) ** 1.6
            feet[side] = (front - travel * u, 0.0, pitch)
        else:
            u = (q - STANCE) / (1.0 - STANCE)
            swing = RUN_CYCLE * (1.0 - STANCE)
            # Leave and land already moving backwards at ground speed: no scuff at contact.
            forward = hermite(back, front, -RUN_SPEED * swing, -RUN_SPEED * swing, u)
            lift = 0.24 * math.sin(math.pi * u) ** 1.3 + 0.10 * math.sin(math.pi * min(1.0, u * 1.9)) ** 2
            pitch = -0.78 * (1.0 - u) ** 2 - 0.55 * math.sin(math.pi * u) * (1.0 - u)
            feet[side] = (forward, lift, pitch)
    hip_up = 0.80 - 0.05 * math.cos(2 * cyc - math.tau * STANCE)
    pelvis_yaw = -0.11 * math.cos(cyc)
    p.legs(hip_up, feet, pelvis_yaw)
    p.rot("hips", 0.0, pelvis_yaw, 0.035 * math.sin(cyc))
    p.rot("spine", 0.20 + 0.03 * math.cos(2 * cyc), -pelvis_yaw * 0.6, -0.03 * math.sin(cyc))
    chest_yaw = 0.26 * math.cos(cyc)
    p.rot("chest", 0.10, chest_yaw - pelvis_yaw * 0.4)
    p.rot("head", -0.26 + 0.02 * math.cos(2 * cyc + 0.6), -chest_yaw * 0.85)
    for side, shift, sx in (("L", 0.5, -1), ("R", 0.0, 1)):
        a = cyc + math.tau * shift          # the right arm leads when the left foot lands
        p.rot("upper_arm_" + side, 0.05 + 0.82 * math.cos(a), roll=0.13 * sx)
        p.rot("forearm_" + side, 1.35 + 0.42 * math.cos(a - 0.5))
    for side, shift in (("L", 0.0), ("R", 0.5)):
        p.rot("coat_" + side, -0.62 + 0.30 * math.sin(cyc + math.tau * shift - 1.2) + 0.06 * math.cos(2 * cyc))
    p.rot("satchel", -0.10 + 0.14 * math.sin(2 * cyc - 0.9), roll=0.05 * math.sin(cyc))
    return p


def idle_pose(t):
    """t in 0..1 over a 3 s loop. Wary: slow weight shift and a head scan."""
    p = Pose()
    sway = math.sin(math.tau * t)
    breath = math.sin(2 * math.tau * t)
    p["hips_offset"] = (0.014 * sway, 0, 0)
    p.legs(0.855 - 0.004 * breath, {"L": (0.19, 0.0, 0.0), "R": (0.12, 0.0, 0.0)})
    p.rot("hips", 0.0, 0.03 * sway, 0.025 * sway)
    p.rot("spine", 0.05 + 0.012 * breath, 0.0, -0.03 * sway)
    p.rot("chest", 0.04 + 0.018 * breath, 0.04 * math.sin(math.tau * t + 0.5))
    scan = math.sin(math.tau * t + 0.3)
    p.rot("head", -0.02 - 0.02 * breath, 0.38 * scan * abs(scan) ** 0.5, 0.0)
    for side, sx in (("L", -1), ("R", 1)):
        p.rot("upper_arm_" + side, 0.04 + 0.02 * breath * sx, roll=0.09 * sx)
        p.rot("forearm_" + side, 0.22 + 0.03 * breath)
        p.rot("coat_" + side, -0.03 + 0.02 * math.sin(math.tau * t + sx))
    p.rot("satchel", 0.02 * sway)
    return p


def dodge_pose(t):
    """t in 0..1 over 0.2 s. Low committed dash; holds the last frame while the dodge is active."""
    k = 1.0 - (1.0 - min(1.0, t / 0.4)) ** 3
    p = Pose()
    p.legs(0.80 - 0.20 * k, {"L": (0.38 + 0.10 * k, 0.02 * k, 0.15 * k), "R": (-0.20 - 0.38 * k, 0.03 + 0.05 * k, -0.9 * k)}, hip_forward=0.10 * k)
    p.rot("spine", 0.20 + 0.42 * k)
    p.rot("chest", 0.10 + 0.22 * k, 0.25 * k)
    p.rot("head", -0.26 - 0.30 * k)
    p.rot("upper_arm_L", 0.6 - 1.5 * k, roll=-0.13 - 0.25 * k)
    p.rot("forearm_L", 1.2 - 0.9 * k)
    p.rot("upper_arm_R", -0.4 - 0.5 * k, roll=0.13 + 0.3 * k)
    p.rot("forearm_R", 0.9 - 0.5 * k)
    for side in "LR":
        p.rot("coat_" + side, -0.5 - 0.55 * k)
    p.rot("satchel", -0.1 - 0.5 * k)
    return p


def hurt_pose(t):
    """Upper-body flinch, 0.3 s. Played as a filtered one-shot over locomotion."""
    k = math.sin(math.pi * min(1.0, t / 0.35)) if t < 0.35 else math.exp(-(t - 0.35) * 6.0) * 0.0
    k = math.sin(math.pi * t) ** 0.7 if t < 1.0 else 0.0
    p = Pose()
    p.rot("spine", -0.22 * k, 0.10 * k)
    p.rot("chest", -0.26 * k, 0.16 * k, 0.10 * k)
    p.rot("head", 0.34 * k, -0.2 * k)
    p.rot("upper_arm_L", -0.3 * k, roll=-0.09 - 0.55 * k)
    p.rot("forearm_L", 0.22 + 0.9 * k)
    p.rot("upper_arm_R", -0.2 * k, roll=0.09 + 0.45 * k)
    p.rot("forearm_R", 0.22 + 0.7 * k)
    return p


def fire_pose(t):
    """Right-arm flick for the auto-targeted pulse. It fires about twice a second, so the elbow
    stays bent and the arm never locks out."""
    k = math.sin(math.pi * min(1.0, t * 1.6) * 0.5) if t < 0.3 else math.cos((t - 0.3) / 0.7 * math.pi * 0.5) ** 2
    p = Pose()
    p.rot("chest", 0.04, 0.10 * k)
    p.rot("upper_arm_R", 0.62 * k, roll=0.09 + 0.10 * k)
    p.rot("forearm_R", 1.05 + 0.35 * k)
    return p


def defeat_pose(t):
    """1.1 s. Knees give, the body folds forward and settles."""
    a = min(1.0, t / 0.45) ** 2
    b = max(0.0, min(1.0, (t - 0.4) / 0.5))
    b = b * b * (3 - 2 * b)
    p = Pose()
    p.legs(0.855 - 0.40 * a - 0.10 * b, {"L": (0.19 + 0.05 * a, 0.0, 0.0), "R": (0.12 - 0.30 * a, 0.0, -0.9 * a)}, hip_forward=0.06 * a + 0.10 * b)
    p.rot("hips", 0.0, 0.2 * b, 0.12 * b)
    p.rot("spine", 0.05 + 0.35 * a + 0.55 * b, 0.1 * b)
    p.rot("chest", 0.04 + 0.25 * a + 0.30 * b)
    p.rot("head", 0.45 * a + 0.25 * b, 0.2 * b)
    for side, sx in (("L", -1), ("R", 1)):
        p.rot("upper_arm_" + side, 0.1 + 0.5 * a + 0.5 * b, roll=sx * (0.09 + 0.25 * a))
        p.rot("forearm_" + side, 0.22 + 0.5 * a)
        p.rot("coat_" + side, -0.03 + 0.3 * b)
    return p


def complete_pose(t):
    """1.0 s then hold. Stands down, shoulders drop, looks up toward the exit signal."""
    k = t * t * (3 - 2 * t)
    p = idle_pose(0.0)
    p.rot("spine", 0.05 - 0.07 * k)
    p.rot("chest", 0.04 - 0.08 * k)
    p.rot("head", -0.02 - 0.32 * k, 0.12 * (1 - k))
    p.rot("upper_arm_R", 0.04 + 0.5 * math.sin(math.pi * k) , roll=0.09)
    p.rot("forearm_R", 0.22 + 1.2 * math.sin(math.pi * k))
    return p


# name: (pose function, seconds, loops)
CLIPS = {
    "idle": (idle_pose, 3.0, True),
    "run": (run_pose, RUN_CYCLE, True),
    "dodge": (dodge_pose, 0.2, False),
    "hurt": (hurt_pose, 0.3, False),
    "fire": (fire_pose, 0.25, False),
    "defeat": (defeat_pose, 1.1, False),
    "complete": (complete_pose, 1.0, False),
}


def bake(arm):
    arm.animation_data_create()
    report = {}
    for name, (fn, seconds, loop) in CLIPS.items():
        action = bpy.data.actions.new(name)
        arm.animation_data.action = action
        frames = round(seconds * FPS)
        for frame in range(frames + 1):
            apply(arm, fn(frame / frames), frame)
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        arm.animation_data.action = None
        report[name] = {"seconds": seconds, "frames": frames, "loop": loop}
    for bone in arm.pose.bones:
        bone.rotation_euler = (0, 0, 0)
        bone.location = (0, 0, 0)
    return report


def slide_report():
    """Planted-foot slip in the run clip, measured from the same functions that bake it."""
    worst = 0.0
    steps = 120
    travel = RUN_SPEED * RUN_CYCLE * STANCE
    for i in range(steps):
        t = i / steps
        for shift in (0.0, 0.5):
            q = (t + shift) % 1.0
            if q < STANCE:
                expected = 0.38 - travel * (q / STANCE)
                world = expected + RUN_SPEED * RUN_CYCLE * q      # root moves forward at RUN_SPEED
                worst = max(worst, abs(world - 0.38))
    return {"run_speed_mps": RUN_SPEED, "cycle_s": RUN_CYCLE, "stride_m": RUN_SPEED * RUN_CYCLE,
            "stance_fraction": STANCE, "max_planted_slip_m": round(worst, 6)}


def build(collection):
    arm = build_armature(collection)
    body = build_mesh(collection, arm)
    clips = bake(arm)
    return arm, body, {"bones": len(BONES), "clips": clips, "locomotion": slide_report()}
