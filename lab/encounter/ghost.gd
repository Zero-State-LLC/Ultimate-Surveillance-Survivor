extends "res://courier.gd"
## Presentation only. The owner supplies one verified metre sample per accepted tick.
const TINTS := [Color("897fce"), Color("beadff"), Color("e7e4ff")]
const OPACITY := [0.13, 0.23, 0.44]
var _inks: Array[StandardMaterial3D] = []
var _fade := -1.0


func _ready() -> void:
	super()
	hide()
	for tint in TINTS:
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		ink.albedo_color = tint
		_inks.append(ink)
	for part in find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.mesh is TorusMesh:
			# Keep the player's ground marker unique.
			part.hide()
			continue
		var paint := part.get_active_material(0) as StandardMaterial3D
		# Retain the visor, cuff stripes and parcel chevron as pale highlights.
		var bright := paint.albedo_color.is_equal_approx(Color(ICE))
		part.material_override = _inks[2 if bright else (1 if paint.emission_enabled else 0)]
	# A pair of quiet parallel strokes replaces the live compass points.
	# Reuse the tab meshes and the same depth test and clearance fade as the ghost.
	for i in _tabs.size():
		var tab := _tabs[i]
		tab.visible = i<2
		tab.rotation = Vector3.ZERO
		tab.position = Vector3(0,0.028,0.42+0.147*i)
		tab.scale = Vector3(0.575,0.02,0.084)
		tab.material_override = _inks[2]


func present(positions: PackedVector3Array, tick: int, player: Vector3, reduced: bool) -> void:
	if tick < 0 or tick >= positions.size() or not positions[tick].is_finite():
		hide()
		return
	var at := positions[tick]
	var fade := smoothstep(1.35, 3.25, player.distance_to(at))
	if fade <= 0.0:
		hide()
		return
	if fade != _fade:
		_fade = fade
		for i in _inks.size():
			_inks[i].albedo_color = Color(TINTS[i], OPACITY[i] * fade)
	# Only the courier's motion setting applies. No combat outline, dodge or cues.
	presentation({"player": {}}, reduced)
	pose(at, Vector3.UP, tick)
	show()
