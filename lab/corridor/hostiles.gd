extends RefCounted
## Corridor opponents and sensors as rigid part hierarchies, generated at load.
##
## Each root is the body mesh, named for the kernel kind. Children are the parts motion.gd
## animates (legs, rings, masts, pods), with their pivot at the joint. Origin is on the ground
## under the centre of the collision disc and forward is -Z.
## Design intent per archetype: docs/art/CHARACTER_DESIGN_BIBLE.md.
const Part := preload("res://parts.gd")

const KINDS := ["autonomousInformant", "fogAnalyticsCloud", "cableCarCorrelator", "sutroSignalWitch",
	"victorianVendor", "improperSearchDaemon", "algorithmicModerate", "Camera", "Mast"]

static func build(kind: String) -> MeshInstance3D:
	match kind:
		"autonomousInformant": return _informant()
		"fogAnalyticsCloud": return _cloud()
		"cableCarCorrelator": return _correlator()
		"sutroSignalWitch": return _witch()
		"victorianVendor": return _vendor()
		"improperSearchDaemon": return _daemon()
		"algorithmicModerate": return _moderate()
		"Camera": return _camera()
		"Mast": return _mast()
	return null

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## pivot and under are in the root's space; under is the parent's pivot.
static func _node(label: String, part: Part, pivot := Vector3.ZERO, parent: Node3D = null,
		under := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = part.build(pivot)
	node.position = pivot - under
	if parent:
		parent.add_child(node)
	return node

## Two-segment walker legs. hip, knee, hock and toe are for the right leg.
static func _legs(root: Node3D, hip: Vector3, knee: Vector3, hock: Vector3, toe: Vector3,
		thick: float, color: String, foot_color := "ink", width := 0.1) -> void:
	for side in ["L", "R"]:
		var m := Vector3(-1.0 if side == "L" else 1.0, 1, 1)
		var thigh := Part.new()
		thigh.frustum(hip * m, knee * m, thick, thick * 0.8, color, 6)
		thigh.prism(hip * m, _v(thick * 2.3, thick * 2.0, thick * 2.3), "steel", 1.0, 0.5)
		var upper := _node("leg_" + side, thigh, hip * m, root)
		var shin := Part.new()
		shin.frustum(knee * m, hock * m, thick * 0.75, thick * 0.6, "steel", 6)
		shin.prism(knee * m, _v(thick * 1.9, thick * 1.7, thick * 1.9), "brass", 1.0, 0.5)
		shin.frustum(hock * m, toe * m, thick * 0.62, thick * 0.5, color, 5)
		shin.box(_v(toe.x * m.x, 0.03, toe.z - width * 0.4), _v(width * 1.5, 0.06, width * 2.6), foot_color)
		_node("shin_" + side, shin, knee * m, upper, hip * m)

## Fast pursuer: narrow, pitched forward, all leg. Reads as a pointer aimed at you.
static func _informant() -> MeshInstance3D:
	var b := Part.new()
	b.prism(_v(0, 1.02, 0.02), _v(0.30, 0.34, 0.50), "navy", 0.8, 0.5, "", -0.42)
	b.prism(_v(0, 1.10, 0.20), _v(0.24, 0.20, 0.22), "steel", 0.7, 0.5, "", -0.42)       # battery hump
	b.box(_v(0, 0.92, -0.02), _v(0.34, 0.05, 0.44), "red", "", -0.42)                    # enforcement stripe
	b.prism(_v(0, 1.26, -0.24), _v(0.20, 0.15, 0.26), "ink", 0.9, 0.5, "", -0.2)         # head
	b.box(_v(0, 1.345, -0.27), _v(0.27, 0.022, 0.34), "bone", "", -0.2)                  # clipboard visor
	b.box(_v(0, 1.25, -0.375), _v(0.13, 0.05, 0.02), "g_red", "", -0.2)                  # single lens
	b.frustum(_v(0, 1.21, -0.36), _v(0, 1.17, -0.44), 0.035, 0.02, "steel", 5)           # snout sensor
	for sx in [-1.0, 1.0]:
		b.box(_v(0.17 * sx, 1.05, -0.05), _v(0.03, 0.16, 0.20), "bone", "", -0.42)       # form pads
		b.box(_v(0.19 * sx, 1.08, -0.08), _v(0.012, 0.03, 0.05), "g_amber", "", -0.42)
	var root := _node("autonomousInformant", b)
	var a := Part.new()
	a.frustum(_v(0.08, 1.2, 0.26), _v(0.10, 1.82, 0.44), 0.012, 0.004, "ink", 4)
	a.box(_v(0.10, 1.82, 0.44), _v(0.03, 0.03, 0.03), "g_red")
	_node("antenna", a, _v(0.08, 1.2, 0.26), root)
	_legs(root, _v(0.13, 0.93, 0.06), _v(0.15, 0.58, -0.14), _v(0.15, 0.27, 0.10), _v(0.15, 0.03, -0.06), 0.055, "navy", "ink", 0.07)
	return root

## Pulse emitter: a hovering cluster. Soft outline above, one hard aperture below.
static func _cloud() -> MeshInstance3D:
	var b := Part.new()
	b.prism(_v(0, 1.12, 0), _v(0.42, 0.26, 0.42), "navy", 0.75, 0.5)
	b.prism(_v(0, 0.95, 0), _v(0.34, 0.10, 0.34), "ink", 1.25, 0.5)
	b.frustum(_v(0, 0.90, 0), _v(0, 0.86, 0), 0.20, 0.23, "steel", 10)
	b.frustum(_v(0, 0.862, 0), _v(0, 0.85, 0), 0.17, 0.17, "g_red", 10)                  # pulse aperture
	b.frustum(_v(0, 1.25, 0), _v(0, 1.42, 0), 0.05, 0.03, "steel", 6)
	b.box(_v(0, 1.44, 0), _v(0.06, 0.04, 0.06), "g_red")
	for i in 3:
		var ang := i * TAU / 3 + 0.5
		var p := _v(0.17 * cos(ang), 0.83, 0.17 * sin(ang))
		b.frustum(p, _v(p.x * 1.25, 0.66, p.z * 1.25), 0.03, 0.045, "slate", 5)          # vapour nozzles
	var root := _node("fogAnalyticsCloud", b)
	var ring := Part.new()
	for i in 8:
		var a0 := i * TAU / 8
		var a1 := (i + 1) * TAU / 8
		ring.frustum(_v(0.36 * cos(a0), 1.02, 0.36 * sin(a0)), _v(0.36 * cos(a1), 1.02, 0.36 * sin(a1)), 0.018, 0.018, "brass", 4, "", false)
	for i in 3:
		var ang := i * TAU / 3
		ring.box(_v(0.39 * cos(ang), 1.02, 0.39 * sin(ang)), _v(0.05, 0.10, 0.05), "steel", "", 0.0, -ang)
	_node("ring", ring, _v(0, 1.02, 0), root)
	var sizes := [0.34, 0.27, 0.31, 0.24, 0.33, 0.28]
	for i in sizes.size():
		var s: float = sizes[i]
		var ang := i * TAU / 6 + 0.26
		var centre := _v(0.27 * cos(ang), 1.16 + 0.09 * (i % 2) + 0.05 * (i % 3), 0.27 * sin(ang))
		var pod := Part.new()
		pod.prism(centre, _v(s, s * 0.8, s), "fog", 0.62, 0.45)
		pod.prism(_v(centre.x, centre.y - s * 0.52, centre.z), _v(s * 0.8, s * 0.26, s * 0.8), "slate", 1.25, 0.45)
		pod.box(_v(centre.x * 1.42, centre.y - s * 0.1, centre.z * 1.42), _v(0.05, 0.035, 0.05), "ink", "", 0.0, -ang)
		_node("pod_%d" % i, pod, centre, root)
	return root

## Charger: a cable car on legs. Long axis is the threat axis; ram and lamp mark the front.
static func _correlator() -> MeshInstance3D:
	var b := Part.new()
	b.box(_v(0, 0.84, 0), _v(0.50, 0.26, 1.06), "maroon")
	b.box(_v(0, 0.99, 0), _v(0.53, 0.035, 1.10), "brass")
	b.box(_v(0, 1.12, 0), _v(0.47, 0.22, 1.00), "bone")
	for i in 5:
		for sx in [-1.0, 1.0]:
			b.box(_v(0.238 * sx, 1.12, -0.40 + i * 0.2), _v(0.012, 0.16, 0.13), "ink")
	b.box(_v(0, 1.12, -0.502), _v(0.32, 0.15, 0.012), "ink")
	b.box(_v(0, 1.26, 0), _v(0.56, 0.05, 1.14), "navy")
	b.box(_v(0, 1.325, 0), _v(0.30, 0.08, 0.86), "steel")                                # clerestory
	b.box(_v(0, 1.325, -0.435), _v(0.20, 0.045, 0.012), "g_amber")                       # destination blind
	b.frustum(_v(0, 0.90, -0.535), _v(0, 0.90, -0.585), 0.075, 0.06, "brass", 8)
	b.frustum(_v(0, 0.90, -0.586), _v(0, 0.90, -0.60), 0.055, 0.055, "g_amber", 8)       # headlamp
	for sx in [-1.0, 1.0]:                                                               # cow-catcher ram
		b.panel(_v(0, 0.60, -0.80), _v(0.30 * sx, 0.60, -0.56), _v(0.27 * sx, 0.80, -0.54), _v(0, 0.78, -0.66), "steel", "", 0.03)
		b.box(_v(0.268 * sx, 0.84, 0), _v(0.012, 0.05, 1.0), "gold")
	b.box(_v(0, 0.69, 0), _v(0.34, 0.07, 0.80), "ink")                                   # undercarriage
	b.frustum(_v(0, 1.36, 0.30), _v(0, 1.50, 0.30), 0.02, 0.02, "ink", 4)                # grip pole
	b.box(_v(0, 1.51, 0.22), _v(0.03, 0.03, 0.22), "ink")
	var root := _node("cableCarCorrelator", b)
	var bell := Part.new()
	bell.frustum(_v(0, 1.47, -0.30), _v(0, 1.39, -0.30), 0.035, 0.075, "gold", 7)
	bell.frustum(_v(0, 1.50, -0.30), _v(0, 1.47, -0.30), 0.012, 0.012, "ink", 4)
	_node("bell", bell, _v(0, 1.50, -0.30), root)
	_legs(root, _v(0.20, 0.70, 0.02), _v(0.24, 0.42, -0.16), _v(0.24, 0.20, 0.08), _v(0.24, 0.04, -0.02), 0.085, "ink", "ink", 0.11)
	return root

## Ranged caster: the tallest thing on the street. The mast is the tell; it leans before it fires.
static func _witch() -> MeshInstance3D:
	var b := Part.new()
	b.prism(_v(0, 0.62, 0), _v(0.68, 1.04, 0.62), "char", 0.36, 0.45)                    # poncho
	b.prism(_v(0, 1.18, 0), _v(0.40, 0.14, 0.36), "navy", 0.8, 0.45)                     # shoulders
	for i in 7:                                                                          # tattered hem
		var ang := i * TAU / 7 + 0.2
		var c := cos(ang)
		var s := sin(ang)
		var drop := 0.05 + 0.09 * ((i * 5) % 3) / 2.0
		b.panel(_v(0.30 * c - 0.07 * s, 0.14, 0.28 * s + 0.07 * c), _v(0.30 * c + 0.07 * s, 0.14, 0.28 * s - 0.07 * c),
			_v(0.33 * c + 0.05 * s, 0.14 - drop, 0.31 * s - 0.05 * c), _v(0.33 * c - 0.03 * s, 0.10 - drop, 0.31 * s + 0.03 * c), "ink", "", 0.015)
	b.frustum(_v(0, 0.02, 0), _v(0, 0.14, 0), 0.10, 0.16, "ink", 6)                      # hover skirt
	b.box(_v(0, 0.95, -0.235), _v(0.05, 0.36, 0.02), "red")                              # signal sash
	var root := _node("sutroSignalWitch", b)
	var h := Part.new()
	h.prism(_v(0, 1.36, -0.02), _v(0.22, 0.24, 0.22), "ink", 0.9, 0.5)
	h.prism(_v(0, 1.38, 0.03), _v(0.32, 0.30, 0.34), "char", 0.7, 0.5)
	h.prism(_v(0, 1.56, 0.06), _v(0.20, 0.10, 0.22), "navy", 0.3, 0.5)
	h.box(_v(0, 1.38, -0.135), _v(0.035, 0.035, 0.02), "g_amber")
	_node("head", h, _v(0, 1.25, 0), root)
	var m := Part.new()
	m.lattice(_v(0, 1.20, 0.20), _v(0, 2.42, 0.26), 0.075, 0.02, "red", "white", 6)
	for sx in [-1.0, 1.0]:
		m.lattice(_v(0.0, 1.55, 0.21), _v(0.36 * sx, 2.10, 0.24), 0.04, 0.015, "red", "white", 4)
		m.box(_v(0.36 * sx, 2.12, 0.24), _v(0.035, 0.05, 0.035), "g_red")
		m.frustum(_v(0, 1.95, 0.24), _v(0.30 * sx, 2.02, 0.24), 0.008, 0.008, "ink", 3, "", false)
	m.box(_v(0, 2.45, 0.26), _v(0.04, 0.07, 0.04), "g_red")
	m.box(_v(0, 1.24, 0.22), _v(0.22, 0.12, 0.14), "steel")
	_node("mast", m, _v(0, 1.20, 0.20), root)
	var d := Part.new()
	d.frustum(_v(-0.27, 1.34, 0.0), _v(-0.27, 1.34, -0.07), 0.02, 0.13, "bone", 8)
	d.frustum(_v(-0.27, 1.34, -0.07), _v(-0.27, 1.34, -0.15), 0.008, 0.008, "ink", 3)
	d.box(_v(-0.27, 1.34, -0.155), _v(0.025, 0.025, 0.025), "g_amber")
	d.frustum(_v(-0.27, 1.22, 0.0), _v(-0.27, 1.34, 0.0), 0.018, 0.018, "steel", 4)
	_node("dish", d, _v(-0.27, 1.34, 0.0), root)
	return root

## Area denial: a walking kiosk. Widest silhouette, slowest gait, the drawer is the tell.
static func _vendor() -> MeshInstance3D:
	var b := Part.new()
	b.box(_v(0, 0.80, 0), _v(0.74, 0.66, 0.60), "slate")
	b.box(_v(0, 0.50, 0), _v(0.78, 0.07, 0.64), "teal")
	b.box(_v(0, 1.10, 0), _v(0.78, 0.06, 0.64), "teal")
	for sx in [-1.0, 1.0]:
		b.box(_v(0.36 * sx, 0.80, -0.29), _v(0.05, 0.60, 0.05), "bone")                  # corner pilasters
		b.box(_v(0.375 * sx, 0.82, 0.02), _v(0.012, 0.34, 0.36), "ink")                  # side shutters
	b.box(_v(0, 0.93, -0.305), _v(0.56, 0.24, 0.012), "ink")                             # serving hatch
	b.box(_v(0, 0.79, -0.34), _v(0.62, 0.035, 0.10), "brass")                            # counter
	b.box(_v(0, 1.19, 0), _v(0.66, 0.12, 0.52), "navy")                                  # roof box
	b.box(_v(0, 1.28, 0), _v(0.50, 0.06, 0.36), "steel")
	b.box(_v(0, 1.24, -0.262), _v(0.34, 0.07, 0.012), "g_amber")                         # fascia sign
	b.frustum(_v(0.22, 1.31, 0.10), _v(0.22, 1.50, 0.10), 0.03, 0.02, "ink", 5)          # flue
	for i in 3:
		b.box(_v(-0.2 + i * 0.2, 0.97, -0.312), _v(0.10, 0.03, 0.012), "g_red")          # receipt slots
	var root := _node("victorianVendor", b)
	var a := Part.new()
	for i in 6:
		var x0 := -0.42 + i * 0.14
		var x1 := -0.42 + (i + 1) * 0.14
		var odd := i % 2 == 1
		a.panel(_v(x0, 1.13, -0.30), _v(x1, 1.13, -0.30), _v(x1, 0.99, -0.62), _v(x0, 0.99, -0.62), "maroon" if odd else "bone", "", 0.02)
		a.panel(_v(x0, 0.99, -0.62), _v(x1, 0.99, -0.62), _v(x1, 0.93, -0.62), _v(x0, 0.93, -0.62), "bone" if odd else "maroon", "", 0.02)
	_node("awning", a, _v(0, 1.13, -0.30), root)
	var d := Part.new()
	d.box(_v(0, 0.63, -0.27), _v(0.50, 0.16, 0.14), "navy")
	d.box(_v(0, 0.63, -0.345), _v(0.20, 0.03, 0.02), "brass")
	d.box(_v(0, 0.69, -0.342), _v(0.42, 0.018, 0.012), "g_red")
	_node("drawer", d, _v(0, 0.63, -0.27), root)
	_legs(root, _v(0.24, 0.48, 0.0), _v(0.27, 0.28, -0.10), _v(0.27, 0.14, 0.05), _v(0.27, 0.04, -0.02), 0.095, "ink", "ink", 0.12)
	return root

## Elite: a filing column that searches without a warrant. Six query drawers orbit the body.
static func _daemon() -> MeshInstance3D:
	var b := Part.new()
	b.prism(_v(0, 0.16, 0), _v(0.86, 0.28, 0.86), "ink", 0.82, 0.5)                      # tread skirt
	b.prism(_v(0, 0.36, 0), _v(0.60, 0.12, 0.60), "steel", 1.0, 0.5)
	b.prism(_v(0, 0.98, 0), _v(0.56, 1.12, 0.56), "navy", 1.12, 0.5)                     # column
	for i in 8:                                                                          # fluting
		var ang := i * TAU / 8 + TAU / 16
		b.box(_v(0.305 * cos(ang), 0.98, 0.305 * sin(ang)), _v(0.03, 1.0, 0.07), "steel", "", 0.0, -ang)
	b.prism(_v(0, 1.60, 0), _v(0.70, 0.12, 0.70), "brass", 0.9, 0.5)
	b.prism(_v(0, 1.76, 0), _v(0.48, 0.22, 0.48), "ink", 0.85, 0.5)                      # head block
	b.box(_v(0, 1.76, -0.225), _v(0.34, 0.07, 0.02), "g_red")                            # gaze slit
	for sx in [-1.0, 1.0]:
		b.box(_v(0.235 * sx, 1.76, 0), _v(0.02, 0.10, 0.20), "g_red")
	var root := _node("improperSearchDaemon", b)
	var ring := Part.new()
	for i in 6:
		var ang := i * TAU / 6
		var c := cos(ang)
		var s := sin(ang)
		ring.box(_v(0.56 * c, 1.0, 0.56 * s), _v(0.20, 0.30, 0.26), "slate", "", 0.0, -ang + PI / 2)
		ring.box(_v(0.68 * c, 1.0, 0.68 * s), _v(0.02, 0.24, 0.20), "bone", "", 0.0, -ang + PI)
		ring.box(_v(0.70 * c, 1.05, 0.70 * s), _v(0.06, 0.06, 0.06), "g_red", "", 0.0, -ang)
		ring.box(_v(0.70 * c, 0.92, 0.70 * s), _v(0.03, 0.03, 0.10), "brass", "", 0.0, -ang + PI / 2)
		ring.frustum(_v(0.34 * c, 1.0, 0.34 * s), _v(0.47 * c, 1.0, 0.47 * s), 0.03, 0.03, "ink", 4, "", false)
	_node("ring", ring, _v(0, 1.0, 0), root)
	var crown := Part.new()
	crown.prism(_v(0, 1.98, 0), _v(0.40, 0.14, 0.40), "maroon", 1.0, 0.5)                # warrant stamp
	crown.prism(_v(0, 1.90, 0), _v(0.44, 0.03, 0.44), "g_red", 1.0, 0.5)
	crown.frustum(_v(0, 2.05, 0), _v(0, 2.22, 0), 0.05, 0.05, "brass", 6)
	crown.prism(_v(0, 2.25, 0), _v(0.18, 0.07, 0.18), "brass", 0.8, 0.5)
	_node("crown", crown, _v(0, 1.90, 0), root)
	return root

## Boss: a civic podium that weighs you. Pylons orbit, the scales tip toward the active policy.
static func _moderate() -> MeshInstance3D:
	var b := Part.new()
	b.prism(_v(0, 0.14, 0), _v(1.06, 0.28, 1.06), "ink", 0.9, 0.6)
	b.prism(_v(0, 0.42, 0), _v(0.92, 0.28, 0.92), "stone", 0.92, 0.6)
	b.prism(_v(0, 1.10, 0), _v(0.74, 1.10, 0.74), "navy", 0.86, 0.6)
	for i in 12:                                                                         # Deco fluting
		if i % 3 == 0:
			continue
		var ang := i * TAU / 12
		b.box(_v(0.36 * cos(ang), 1.08, 0.36 * sin(ang)), _v(0.035, 0.96, 0.06), "stone", "", 0.0, -ang)
	b.prism(_v(0, 1.70, 0), _v(0.80, 0.10, 0.80), "gold", 0.92, 0.6)
	b.prism(_v(0, 1.86, 0), _v(0.60, 0.22, 0.60), "stone", 0.8, 0.6)
	b.prism(_v(0, 2.05, 0), _v(0.40, 0.16, 0.40), "navy", 0.7, 0.6)
	b.frustum(_v(0, 2.13, 0), _v(0, 2.40, 0), 0.05, 0.04, "gold", 6)
	# Insignia: a diamond between two bars, front and back.
	for sz in [-1.0, 1.0]:
		var z: float = 0.345 * sz
		b.box(_v(0, 1.20, z), _v(0.18, 0.18, 0.02), "g_gold", "", 0.0, 0.0, PI / 4)
		b.box(_v(0, 1.42, z), _v(0.34, 0.03, 0.02), "g_gold")
		b.box(_v(0, 0.98, z), _v(0.34, 0.03, 0.02), "g_gold")
		b.box(_v(0, 0.62, z * 1.02), _v(0.50, 0.05, 0.02), "gold")
	b.box(_v(0, 1.88, -0.285), _v(0.30, 0.05, 0.02), "g_red")                            # verdict slit
	var root := _node("algorithmicModerate", b)
	var pylons := Part.new()
	for i in 6:
		var ang := i * TAU / 6 + TAU / 12
		var c := cos(ang)
		var s := sin(ang)
		pylons.prism(_v(0.80 * c, 0.86, 0.80 * s), _v(0.20, 1.16, 0.20), "navy", 0.6, 0.5)
		pylons.prism(_v(0.80 * c, 0.24, 0.80 * s), _v(0.26, 0.10, 0.26), "ink", 1.0, 0.5)
		pylons.prism(_v(0.80 * c, 1.49, 0.80 * s), _v(0.14, 0.10, 0.14), "gold", 0.3, 0.5)
		pylons.box(_v(0.895 * c, 0.95, 0.895 * s), _v(0.02, 0.62, 0.04), "g_gold", "", 0.0, -ang)
		pylons.frustum(_v(0.40 * c, 0.50, 0.40 * s), _v(0.72 * c, 0.50, 0.72 * s), 0.025, 0.025, "ink", 4, "", false)
	_node("pylons", pylons, _v(0, 0.6, 0), root)
	var scales := Part.new()
	scales.box(_v(0, 2.40, 0), _v(1.30, 0.04, 0.05), "gold")
	scales.prism(_v(0, 2.43, 0), _v(0.10, 0.08, 0.10), "gold", 0.5, 0.5)
	for sx in [-1.0, 1.0]:
		for dz in [-0.08, 0.08]:
			scales.frustum(_v(0.63 * sx, 2.40, 0), _v(0.63 * sx, 2.14, dz), 0.006, 0.006, "ink", 3, "", false)
		scales.frustum(_v(0.63 * sx, 2.14, 0), _v(0.63 * sx, 2.10, 0), 0.15, 0.08, "gold", 8)
		scales.frustum(_v(0.63 * sx, 2.142, 0), _v(0.63 * sx, 2.15, 0), 0.11, 0.11, "g_gold" if sx > 0 else "g_red", 8)
	_node("scales", scales, _v(0, 2.40, 0), root)
	return root

## Municipal box camera. Pivot is the yoke; the housing is pre-pitched to look down the street.
static func _camera() -> MeshInstance3D:
	var c := Part.new()
	var pitch := -0.32
	c.box(_v(0, 0, -0.07), _v(0.30, 0.25, 0.62), "navy", "", pitch)
	c.box(_v(0, 0.10, -0.10), _v(0.36, 0.035, 0.74), "bone", "", pitch)                  # sunshield
	c.box(_v(0, -0.115, -0.05), _v(0.26, 0.03, 0.40), "red", "", pitch)                  # civic stripe
	c.frustum(_v(0, -0.10, -0.36), _v(0, -0.14, -0.47), 0.10, 0.115, "ink", 8)
	c.frustum(_v(0, -0.142, -0.475), _v(0, -0.147, -0.49), 0.075, 0.075, "g_red", 8)     # lens
	for sx in [-1.0, 1.0]:
		c.box(_v(0.165 * sx, 0.0, -0.02), _v(0.03, 0.12, 0.30), "steel", "", pitch)
		c.box(_v(0.185 * sx, 0.03, 0.10), _v(0.02, 0.03, 0.03), "g_amber", "", pitch)
	c.frustum(_v(0, 0.02, 0.26), _v(0, -0.20, 0.30), 0.02, 0.02, "ink", 4)               # cable
	c.box(_v(0, -0.19, 0.06), _v(0.12, 0.10, 0.12), "steel")                             # yoke
	return _node("Camera", c)

## Sensor pole: plinth, junction box, service ladder rungs, crossarm.
static func _mast() -> MeshInstance3D:
	var m := Part.new()
	m.prism(_v(0, 0.13, 0), _v(0.42, 0.26, 0.42), "ink", 0.8, 0.45)
	m.prism(_v(0, 0.30, 0), _v(0.24, 0.10, 0.24), "brass", 0.9, 0.45)
	m.frustum(_v(0, 0.34, 0), _v(0, 2.02, 0), 0.07, 0.05, "steel", 8)
	m.box(_v(0, 0.95, 0.10), _v(0.20, 0.30, 0.12), "navy")
	m.box(_v(0, 1.02, 0.165), _v(0.10, 0.04, 0.012), "g_amber")
	for i in 4:
		m.box(_v(0, 1.25 + i * 0.16, 0), _v(0.22, 0.02, 0.03), "ink")
	m.box(_v(0, 1.98, -0.05), _v(0.30, 0.06, 0.20), "navy")
	m.prism(_v(0, 2.06, 0), _v(0.16, 0.12, 0.16), "ink", 0.7, 0.45)
	m.box(_v(0, 0.62, -0.075), _v(0.11, 0.16, 0.012), "bone")                            # notice plate
	return _node("Mast", m)
