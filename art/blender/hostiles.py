"""Corridor opponents and sensors as rigid part hierarchies.

Each root is the body mesh, named for the kernel kind. Children are the parts the presenter
animates (legs, rings, masts, pods), named `<kind>__<part>` with their pivot at the joint.
Game space, origin on the ground under the centre of the collision disc, forward is -Z.
Design intent per archetype: docs/art/CHARACTER_DESIGN_BIBLE.md.
"""
import math

from castlib import Part

HEIGHT = {"autonomousInformant": 1.7, "fogAnalyticsCloud": 1.7, "cableCarCorrelator": 1.7,
          "sutroSignalWitch": 2.5, "victorianVendor": 1.7, "improperSearchDaemon": 2.2,
          "algorithmicModerate": 2.8, "Camera": 0.8, "Mast": 2.4}


def _legs(col, root, kind, hip, knee, hock, toe, thick, color, foot_color="ink", width=0.1):
    """Two-segment walker legs. hip/knee/hock/toe are (x, y, z) for the right leg."""
    for side, sx in (("L", -1), ("R", 1)):
        m = lambda p: (p[0] * sx, p[1], p[2])
        thigh = Part(f"{kind}__leg_{side}")
        thigh.frustum(m(hip), m(knee), thick, thick * 0.8, color, 6)
        thigh.prism(m(hip), (thick * 2.3, thick * 2.0, thick * 2.3), "steel", 1.0, 0.5)
        thigh_obj = thigh.commit(col, m(hip), root)
        shin = Part(f"{kind}__shin_{side}")
        shin.frustum(m(knee), m(hock), thick * 0.75, thick * 0.6, "steel", 6)
        shin.prism(m(knee), (thick * 1.9, thick * 1.7, thick * 1.9), "brass", 1.0, 0.5)
        shin.frustum(m(hock), m(toe), thick * 0.62, thick * 0.5, color, 5)
        shin.box((toe[0] * sx, 0.03, toe[2] - width * 0.4), (width * 1.5, 0.06, width * 2.6), foot_color)
        shin.commit(col, m(knee), thigh_obj)


def informant(col):
    """Fast pursuer: narrow, pitched forward, all leg. Reads as a pointer aimed at you."""
    k = "autonomousInformant"
    b = Part(k)
    b.prism((0, 1.02, 0.02), (0.30, 0.34, 0.50), "navy", 0.8, 0.5, pitch=-0.42)
    b.prism((0, 1.10, 0.20), (0.24, 0.20, 0.22), "steel", 0.7, 0.5, pitch=-0.42)       # battery hump
    b.box((0, 0.92, -0.02), (0.34, 0.05, 0.44), "red", pitch=-0.42)                    # enforcement stripe
    b.prism((0, 1.26, -0.24), (0.20, 0.15, 0.26), "ink", 0.9, 0.5, pitch=-0.2)         # head
    b.box((0, 1.345, -0.27), (0.27, 0.022, 0.34), "bone", pitch=-0.2)                  # clipboard visor
    b.box((0, 1.25, -0.375), (0.13, 0.05, 0.02), "g_red", pitch=-0.2)                  # single lens
    b.frustum((0, 1.21, -0.36), (0, 1.17, -0.44), 0.035, 0.02, "steel", 5)             # snout sensor
    for sx in (-1, 1):
        b.box((0.17 * sx, 1.05, -0.05), (0.03, 0.16, 0.20), "bone", pitch=-0.42)       # form pads
        b.box((0.19 * sx, 1.08, -0.08), (0.012, 0.03, 0.05), "g_amber", pitch=-0.42)
    root = b.commit(col, (0, 0, 0))
    a = Part(k + "__antenna")
    a.frustum((0.08, 1.2, 0.26), (0.10, 1.82, 0.44), 0.012, 0.004, "ink", 4)
    a.box((0.10, 1.82, 0.44), (0.03, 0.03, 0.03), "g_red")
    a.commit(col, (0.08, 1.2, 0.26), root)
    _legs(col, root, k, (0.13, 0.93, 0.06), (0.15, 0.58, -0.14), (0.15, 0.27, 0.10), (0.15, 0.03, -0.06), 0.055, "navy", "ink", 0.07)
    return root


def cloud(col):
    """Pulse emitter: a hovering cluster. Soft outline above, one hard aperture below."""
    k = "fogAnalyticsCloud"
    b = Part(k)
    b.prism((0, 1.12, 0), (0.42, 0.26, 0.42), "navy", 0.75, 0.5)
    b.prism((0, 0.95, 0), (0.34, 0.10, 0.34), "ink", 1.25, 0.5)
    b.frustum((0, 0.90, 0), (0, 0.86, 0), 0.20, 0.23, "steel", 10)
    b.frustum((0, 0.862, 0), (0, 0.85, 0), 0.17, 0.17, "g_red", 10)                    # pulse aperture
    b.frustum((0, 1.25, 0), (0, 1.42, 0), 0.05, 0.03, "steel", 6)
    b.box((0, 1.44, 0), (0.06, 0.04, 0.06), "g_red")
    for i in range(3):
        ang = i * math.tau / 3 + 0.5
        p = (0.17 * math.cos(ang), 0.83, 0.17 * math.sin(ang))
        b.frustum(p, (p[0] * 1.25, 0.66, p[2] * 1.25), 0.03, 0.045, "slate", 5)        # vapour nozzles
    root = b.commit(col, (0, 0, 0))
    ring = Part(k + "__ring")
    for i in range(8):
        a0, a1 = i * math.tau / 8, (i + 1) * math.tau / 8
        ring.frustum((0.36 * math.cos(a0), 1.02, 0.36 * math.sin(a0)), (0.36 * math.cos(a1), 1.02, 0.36 * math.sin(a1)), 0.018, 0.018, "brass", 4, cap=False)
    for i in range(3):
        ang = i * math.tau / 3
        ring.box((0.39 * math.cos(ang), 1.02, 0.39 * math.sin(ang)), (0.05, 0.10, 0.05), "steel", yaw=-ang)
    ring.commit(col, (0, 1.02, 0), root)
    sizes = (0.34, 0.27, 0.31, 0.24, 0.33, 0.28)
    for i, s in enumerate(sizes):
        ang = i * math.tau / 6 + 0.26
        centre = (0.27 * math.cos(ang), 1.16 + 0.09 * (i % 2) + 0.05 * (i % 3), 0.27 * math.sin(ang))
        pod = Part(f"{k}__pod_{i}")
        pod.prism(centre, (s, s * 0.8, s), "fog", 0.62, 0.45)
        pod.prism((centre[0], centre[1] - s * 0.52, centre[2]), (s * 0.8, s * 0.26, s * 0.8), "slate", 1.25, 0.45)
        pod.box((centre[0] * 1.42, centre[1] - s * 0.1, centre[2] * 1.42), (0.05, 0.035, 0.05), "ink", yaw=-ang)
        pod.commit(col, centre, root)
    return root


def correlator(col):
    """Charger: a cable car on legs. Long axis is the threat axis; the ram and lamp mark the front."""
    k = "cableCarCorrelator"
    b = Part(k)
    b.box((0, 0.84, 0), (0.50, 0.26, 1.06), "maroon")
    b.box((0, 0.99, 0), (0.53, 0.035, 1.10), "brass")
    b.box((0, 1.12, 0), (0.47, 0.22, 1.00), "bone")
    for i in range(5):
        for sx in (-1, 1):
            b.box((0.238 * sx, 1.12, -0.40 + i * 0.2), (0.012, 0.16, 0.13), "ink")
    b.box((0, 1.12, -0.502), (0.32, 0.15, 0.012), "ink")
    b.box((0, 1.26, 0), (0.56, 0.05, 1.14), "navy")
    b.box((0, 1.325, 0), (0.30, 0.08, 0.86), "steel")                                   # clerestory
    b.box((0, 1.325, -0.435), (0.20, 0.045, 0.012), "g_amber")                          # destination blind
    b.frustum((0, 0.90, -0.535), (0, 0.90, -0.585), 0.075, 0.06, "brass", 8)
    b.frustum((0, 0.90, -0.586), (0, 0.90, -0.60), 0.055, 0.055, "g_amber", 8)          # headlamp
    for sx in (-1, 1):                                                                  # cow-catcher ram
        b.panel((0, 0.60, -0.80), (0.30 * sx, 0.60, -0.56), (0.27 * sx, 0.80, -0.54), (0, 0.78, -0.66), "steel", thickness=0.03)
        b.box((0.268 * sx, 0.84, 0), (0.012, 0.05, 1.0), "gold")
    b.box((0, 0.69, 0), (0.34, 0.07, 0.80), "ink")                                      # undercarriage
    b.frustum((0, 1.36, 0.30), (0, 1.50, 0.30), 0.02, 0.02, "ink", 4)                   # grip pole
    b.box((0, 1.51, 0.22), (0.03, 0.03, 0.22), "ink")
    root = b.commit(col, (0, 0, 0))
    bell = Part(k + "__bell")
    bell.frustum((0, 1.47, -0.30), (0, 1.39, -0.30), 0.035, 0.075, "gold", 7)
    bell.frustum((0, 1.50, -0.30), (0, 1.47, -0.30), 0.012, 0.012, "ink", 4)
    bell.commit(col, (0, 1.50, -0.30), root)
    _legs(col, root, k, (0.20, 0.70, 0.02), (0.24, 0.42, -0.16), (0.24, 0.20, 0.08), (0.24, 0.04, -0.02), 0.085, "ink", "ink", 0.11)
    return root


def witch(col):
    """Ranged caster: the tallest thing on the street. Mast is the tell; it leans before it fires."""
    k = "sutroSignalWitch"
    b = Part(k)
    b.prism((0, 0.62, 0), (0.68, 1.04, 0.62), "char", 0.36, 0.45)                       # poncho
    b.prism((0, 1.18, 0), (0.40, 0.14, 0.36), "navy", 0.8, 0.45)                        # shoulders
    for i in range(7):                                                                  # tattered hem
        ang = i * math.tau / 7 + 0.2
        c, s = math.cos(ang), math.sin(ang)
        drop = 0.05 + 0.09 * ((i * 5) % 3) / 2
        b.panel((0.30 * c - 0.07 * s, 0.14, 0.28 * s + 0.07 * c), (0.30 * c + 0.07 * s, 0.14, 0.28 * s - 0.07 * c),
                (0.33 * c + 0.05 * s, 0.14 - drop, 0.31 * s - 0.05 * c), (0.33 * c - 0.03 * s, 0.10 - drop, 0.31 * s + 0.03 * c), "ink", thickness=0.015)
    b.frustum((0, 0.02, 0), (0, 0.14, 0), 0.10, 0.16, "ink", 6)                         # hover skirt
    b.box((0, 0.95, -0.235), (0.05, 0.36, 0.02), "red")                                 # signal sash
    root = b.commit(col, (0, 0, 0))
    h = Part(k + "__head")
    h.prism((0, 1.36, -0.02), (0.22, 0.24, 0.22), "ink", 0.9, 0.5)
    h.prism((0, 1.38, 0.03), (0.32, 0.30, 0.34), "char", 0.7, 0.5)
    h.prism((0, 1.56, 0.06), (0.20, 0.10, 0.22), "navy", 0.3, 0.5)
    h.box((0, 1.38, -0.135), (0.035, 0.035, 0.02), "g_amber")
    h.commit(col, (0, 1.25, 0), root)
    m = Part(k + "__mast")
    m.lattice((0, 1.20, 0.20), (0, 2.42, 0.26), 0.075, 0.02, "red", "white", 6)
    for sx in (-1, 1):
        m.lattice((0.0, 1.55, 0.21), (0.36 * sx, 2.10, 0.24), 0.04, 0.015, "red", "white", 4)
        m.box((0.36 * sx, 2.12, 0.24), (0.035, 0.05, 0.035), "g_red")
        m.frustum((0, 1.95, 0.24), (0.30 * sx, 2.02, 0.24), 0.008, 0.008, "ink", 3, cap=False)
    m.box((0, 2.45, 0.26), (0.04, 0.07, 0.04), "g_red")
    m.box((0, 1.24, 0.22), (0.22, 0.12, 0.14), "steel")
    m.commit(col, (0, 1.20, 0.20), root)
    d = Part(k + "__dish")
    d.frustum((-0.27, 1.34, 0.0), (-0.27, 1.34, -0.07), 0.02, 0.13, "bone", 8)
    d.frustum((-0.27, 1.34, -0.07), (-0.27, 1.34, -0.15), 0.008, 0.008, "ink", 3)
    d.box((-0.27, 1.34, -0.155), (0.025, 0.025, 0.025), "g_amber")
    d.frustum((-0.27, 1.22, 0.0), (-0.27, 1.34, 0.0), 0.018, 0.018, "steel", 4)
    d.commit(col, (-0.27, 1.34, 0.0), root)
    return root


def vendor(col):
    """Area denial: a walking kiosk. Widest silhouette, slowest gait, drawer is the tell."""
    k = "victorianVendor"
    b = Part(k)
    b.box((0, 0.80, 0), (0.74, 0.66, 0.60), "slate")
    b.box((0, 0.50, 0), (0.78, 0.07, 0.64), "teal")
    b.box((0, 1.10, 0), (0.78, 0.06, 0.64), "teal")
    for sx in (-1, 1):
        b.box((0.36 * sx, 0.80, -0.29), (0.05, 0.60, 0.05), "bone")                    # corner pilasters
        b.box((0.375 * sx, 0.82, 0.02), (0.012, 0.34, 0.36), "ink")                    # side shutters
    b.box((0, 0.93, -0.305), (0.56, 0.24, 0.012), "ink")                                # serving hatch
    b.box((0, 0.79, -0.34), (0.62, 0.035, 0.10), "brass")                               # counter
    b.box((0, 1.19, 0), (0.66, 0.12, 0.52), "navy")                                     # roof box
    b.box((0, 1.28, 0), (0.50, 0.06, 0.36), "steel")
    b.box((0, 1.24, -0.262), (0.34, 0.07, 0.012), "g_amber")                            # fascia sign
    b.frustum((0.22, 1.31, 0.10), (0.22, 1.50, 0.10), 0.03, 0.02, "ink", 5)             # flue
    for i in range(3):
        b.box((-0.2 + i * 0.2, 0.97, -0.312), (0.10, 0.03, 0.012), "g_red")             # receipt slots
    root = b.commit(col, (0, 0, 0))
    a = Part(k + "__awning")
    for i in range(6):
        x0, x1 = -0.42 + i * 0.14, -0.42 + (i + 1) * 0.14
        a.panel((x0, 1.13, -0.30), (x1, 1.13, -0.30), (x1, 0.99, -0.62), (x0, 0.99, -0.62), "maroon" if i % 2 else "bone", thickness=0.02)
        a.panel((x0, 0.99, -0.62), (x1, 0.99, -0.62), (x1, 0.93, -0.62), (x0, 0.93, -0.62), "bone" if i % 2 else "maroon", thickness=0.02)
    a.commit(col, (0, 1.13, -0.30), root)
    d = Part(k + "__drawer")
    d.box((0, 0.63, -0.27), (0.50, 0.16, 0.14), "navy")
    d.box((0, 0.63, -0.345), (0.20, 0.03, 0.02), "brass")
    d.box((0, 0.69, -0.342), (0.42, 0.018, 0.012), "g_red")
    d.commit(col, (0, 0.63, -0.27), root)
    _legs(col, root, k, (0.24, 0.48, 0.0), (0.27, 0.28, -0.10), (0.27, 0.14, 0.05), (0.27, 0.04, -0.02), 0.095, "ink", "ink", 0.12)
    return root


def daemon(col):
    """Elite: a filing column that searches without a warrant. Six query drawers orbit the body."""
    k = "improperSearchDaemon"
    b = Part(k)
    b.prism((0, 0.16, 0), (0.86, 0.28, 0.86), "ink", 0.82, 0.5)                         # tread skirt
    b.prism((0, 0.36, 0), (0.60, 0.12, 0.60), "steel", 1.0, 0.5)
    b.prism((0, 0.98, 0), (0.56, 1.12, 0.56), "navy", 1.12, 0.5)                        # column
    for i in range(8):                                                                  # fluting
        ang = i * math.tau / 8 + math.tau / 16
        b.box((0.305 * math.cos(ang), 0.98, 0.305 * math.sin(ang)), (0.03, 1.0, 0.07), "steel", yaw=-ang)
    b.prism((0, 1.60, 0), (0.70, 0.12, 0.70), "brass", 0.9, 0.5)
    b.prism((0, 1.76, 0), (0.48, 0.22, 0.48), "ink", 0.85, 0.5)                         # head block
    b.box((0, 1.76, -0.225), (0.34, 0.07, 0.02), "g_red")                           # gaze slit
    for sx in (-1, 1):
        b.box((0.235 * sx, 1.76, 0), (0.02, 0.10, 0.20), "g_red")
    root = b.commit(col, (0, 0, 0))
    ring = Part(k + "__ring")
    for i in range(6):
        ang = i * math.tau / 6
        c, s = math.cos(ang), math.sin(ang)
        ring.box((0.56 * c, 1.0, 0.56 * s), (0.20, 0.30, 0.26), "slate", yaw=-ang + math.pi / 2)
        ring.box((0.68 * c, 1.0, 0.68 * s), (0.02, 0.24, 0.20), "bone", yaw=-ang + math.pi / 2 + math.pi / 2)
        ring.box((0.70 * c, 1.05, 0.70 * s), (0.06, 0.06, 0.06), "g_red", yaw=-ang)
        ring.box((0.70 * c, 0.92, 0.70 * s), (0.03, 0.03, 0.10), "brass", yaw=-ang + math.pi / 2)
        ring.frustum((0.34 * c, 1.0, 0.34 * s), (0.47 * c, 1.0, 0.47 * s), 0.03, 0.03, "ink", 4, cap=False)
    ring.commit(col, (0, 1.0, 0), root)
    crown = Part(k + "__crown")
    crown.prism((0, 1.98, 0), (0.40, 0.14, 0.40), "maroon", 1.0, 0.5)                   # warrant stamp
    crown.prism((0, 1.90, 0), (0.44, 0.03, 0.44), "g_red", 1.0, 0.5)
    crown.frustum((0, 2.05, 0), (0, 2.22, 0), 0.05, 0.05, "brass", 6)
    crown.prism((0, 2.25, 0), (0.18, 0.07, 0.18), "brass", 0.8, 0.5)
    crown.commit(col, (0, 1.90, 0), root)
    return root


def moderate(col):
    """Boss: a civic podium that weighs you. Pylons orbit, the scales tip toward the active policy."""
    k = "algorithmicModerate"
    b = Part(k)
    b.prism((0, 0.14, 0), (1.06, 0.28, 1.06), "ink", 0.9, 0.6)
    b.prism((0, 0.42, 0), (0.92, 0.28, 0.92), "stone", 0.92, 0.6)
    b.prism((0, 1.10, 0), (0.74, 1.10, 0.74), "navy", 0.86, 0.6)
    for i in range(12):                                                                 # Deco fluting
        ang = i * math.tau / 12
        if i % 3 == 0:
            continue
        b.box((0.36 * math.cos(ang), 1.08, 0.36 * math.sin(ang)), (0.035, 0.96, 0.06), "stone", yaw=-ang)
    b.prism((0, 1.70, 0), (0.80, 0.10, 0.80), "gold", 0.92, 0.6)
    b.prism((0, 1.86, 0), (0.60, 0.22, 0.60), "stone", 0.8, 0.6)
    b.prism((0, 2.05, 0), (0.40, 0.16, 0.40), "navy", 0.7, 0.6)
    b.frustum((0, 2.13, 0), (0, 2.40, 0), 0.05, 0.04, "gold", 6)
    # Insignia: a diamond between two bars, front and back.
    for sz in (-1, 1):
        z = 0.345 * sz
        b.box((0, 1.20, z), (0.18, 0.18, 0.02), "g_gold", roll=math.pi / 4)
        b.box((0, 1.42, z), (0.34, 0.03, 0.02), "g_gold")
        b.box((0, 0.98, z), (0.34, 0.03, 0.02), "g_gold")
        b.box((0, 0.62, z * 1.02), (0.50, 0.05, 0.02), "gold")
    b.box((0, 1.88, -0.285), (0.30, 0.05, 0.02), "g_red")                               # verdict slit
    root = b.commit(col, (0, 0, 0))
    pylons = Part(k + "__pylons")
    for i in range(6):
        ang = i * math.tau / 6 + math.tau / 12
        c, s = math.cos(ang), math.sin(ang)
        pylons.prism((0.80 * c, 0.86, 0.80 * s), (0.20, 1.16, 0.20), "navy", 0.6, 0.5)
        pylons.prism((0.80 * c, 0.24, 0.80 * s), (0.26, 0.10, 0.26), "ink", 1.0, 0.5)
        pylons.prism((0.80 * c, 1.49, 0.80 * s), (0.14, 0.10, 0.14), "gold", 0.3, 0.5)
        pylons.box((0.895 * c, 0.95, 0.895 * s), (0.02, 0.62, 0.04), "g_gold", yaw=-ang)
        pylons.frustum((0.40 * c, 0.50, 0.40 * s), (0.72 * c, 0.50, 0.72 * s), 0.025, 0.025, "ink", 4, cap=False)
    pylons.commit(col, (0, 0.6, 0), root)
    scales = Part(k + "__scales")
    scales.box((0, 2.40, 0), (1.30, 0.04, 0.05), "gold")
    scales.prism((0, 2.43, 0), (0.10, 0.08, 0.10), "gold", 0.5, 0.5)
    for sx in (-1, 1):
        for dz in (-0.08, 0.08):
            scales.frustum((0.63 * sx, 2.40, 0), (0.63 * sx + 0.0, 2.14, dz), 0.006, 0.006, "ink", 3, cap=False)
        scales.frustum((0.63 * sx, 2.14, 0), (0.63 * sx, 2.10, 0), 0.15, 0.08, "gold", 8)
        scales.frustum((0.63 * sx, 2.142, 0), (0.63 * sx, 2.15, 0), 0.11, 0.11, "g_gold" if sx > 0 else "g_red", 8)
    scales.commit(col, (0, 2.40, 0), root)
    return root


def camera(col):
    """Municipal box camera. Pivot is the yoke; the housing is pre-pitched to look down the street."""
    c = Part("Camera")
    pitch = -0.32
    c.box((0, 0, -0.07), (0.30, 0.25, 0.62), "navy", pitch=pitch)
    c.box((0, 0.10, -0.10), (0.36, 0.035, 0.74), "bone", pitch=pitch)                    # sunshield
    c.box((0, -0.115, -0.05), (0.26, 0.03, 0.40), "red", pitch=pitch)                     # civic stripe
    c.frustum((0, -0.10, -0.36), (0, -0.14, -0.47), 0.10, 0.115, "ink", 8)
    c.frustum((0, -0.142, -0.475), (0, -0.147, -0.49), 0.075, 0.075, "g_red", 8)          # lens
    for sx in (-1, 1):
        c.box((0.165 * sx, 0.0, -0.02), (0.03, 0.12, 0.30), "steel", pitch=pitch)
        c.box((0.185 * sx, 0.03, 0.10), (0.02, 0.03, 0.03), "g_amber", pitch=pitch)
    c.frustum((0, 0.02, 0.26), (0, -0.20, 0.30), 0.02, 0.02, "ink", 4)                    # cable
    c.box((0, -0.19, 0.06), (0.12, 0.10, 0.12), "steel")                                  # yoke
    return c.commit(col, (0, 0, 0))


def mast(col):
    """Sensor pole: plinth, junction box, service ladder rungs, crossarm."""
    m = Part("Mast")
    m.prism((0, 0.13, 0), (0.42, 0.26, 0.42), "ink", 0.8, 0.45)
    m.prism((0, 0.30, 0), (0.24, 0.10, 0.24), "brass", 0.9, 0.45)
    m.frustum((0, 0.34, 0), (0, 2.02, 0), 0.07, 0.05, "steel", 8)
    m.box((0, 0.95, 0.10), (0.20, 0.30, 0.12), "navy")
    m.box((0, 1.02, 0.165), (0.10, 0.04, 0.012), "g_amber")
    for i in range(4):
        m.box((0, 1.25 + i * 0.16, 0), (0.22, 0.02, 0.03), "ink")
    m.box((0, 1.98, -0.05), (0.30, 0.06, 0.20), "navy")
    m.prism((0, 2.06, 0), (0.16, 0.12, 0.16), "ink", 0.7, 0.45)
    m.box((0, 0.62, -0.075), (0.11, 0.16, 0.012), "bone")                                 # notice plate
    return m.commit(col, (0, 0, 0))


BUILDERS = {"autonomousInformant": informant, "fogAnalyticsCloud": cloud, "cableCarCorrelator": correlator,
            "sutroSignalWitch": witch, "victorianVendor": vendor, "improperSearchDaemon": daemon,
            "algorithmicModerate": moderate, "Camera": camera, "Mast": mast}


def build(collection):
    return {name: fn(collection) for name, fn in BUILDERS.items()}
