extends RefCounted
## Encounter copy of the frozen frontage residency (lab/districts/residency.gd).
## CivicRelay keeps the frozen file; scripts/verify_encounter.py stages this one
## in its place. Streaming is unchanged: 128 m cells, 48 m prefetch, 60 m
## release, two workers, detached tokens and main-thread installation. The bake
## (frontage.gd) is untouched. This copy owns install and visibility only, and
## reads the bake through the payload contract in docs/frontage-payload.md.
##
## Detail: one MultiMesh per pad per streamed cell holding every baked row of
## that pad, levels packed in order, so the frozen level rule becomes
## visible_instance_count. It fades out by visibility range (FADE_END) instead
## of the frozen hard 96 m cut, which made far districts vanish.
## Stand-in: the "far" rows of the same pad and cell (level 0, at least FAR
## metres on the longest side), around the same origin. It fades in where the
## detail fades out, and draws at any distance while the cell has no detail, so
## every cell of the city keeps its massing. Stand-ins cast no shadow: they
## only show beyond the 78 m sun shadow distance or off screen.
## Occluders: upright far rows at least MASS metres on every side, minus INSET,
## except the lots the encounter frontage shader folds away.
const Stream := preload("res://stream.gd")
const Kit := preload("res://frontage.gd")

const PREFETCH := 48.0
const RELEASE := 60.0
const MAX_WORKERS := 2
const FAR := 6.0
const MASS := 2.0
const INSET := 0.15
# Camera distance to the node origin. The encounter camera (43 degree lens,
# 45 degree pitch, 20.9 m up) sees ground at most about 62 m away at 16:9 and
# about 102 m at 32:9 with pads 4 m below the courier. Baked rows lie within
# 40.5 m of their piece origin, so play never shows a fade; see
# docs/frontage-payload.md.
const FADE_END := 160.0
const FADE_MARGIN := 8.0
# The frontage shader opens a 3.4 m hole along the courier's sightline.
# Occluders this close to it drop out so they never hide what the hole shows.
const SIGHTLINE := 3.4 + 4.0

var _stream := Stream.new()
var _resident := Stream.new()
var _jobs: Array[Thread] = []
var _wanted := {}
var _batches := {}
var _far := {}
var _occluders := {}
var _pads: Array
var _cells: Array[Vector2i] = []
var _unit := BoxMesh.new()

func _init():
	var material := ShaderMaterial.new()
	material.shader = preload("res://frontage.gdshader")
	_unit.material = material

func begin(admitted: Dictionary, generation: int):
	_stream.begin(admitted,generation)
	_resident.begin(admitted,generation)
	_wanted.clear()
	_batches.clear()
	_far.clear()
	_occluders.clear()
	_cells.clear()
	_pads = admitted.recipe.surfaces
	for chunk in admitted.recipe.chunks:
		_cells.append(Vector2i(chunk.x, chunk.z))

func finish():
	for thread in _jobs:
		var result: Dictionary = thread.wait_to_finish()
		if result.resident:
			_resident.cancel(result.token)
		else:
			_stream.cancel(result.token)
	_jobs.clear()

# Worker side: bake one cell, then split it.
static func prepare(token: Dictionary, pads: Array, resident: bool) -> Dictionary:
	return split(Kit.bake(token, pads), pads, resident)

# Worker side. Splits one baked cell per pad into detail, stand-in and occluders.
# Reads the payload only as docs/frontage-payload.md describes it.
static func split(payload: Dictionary, pads: Array, resident: bool) -> Dictionary:
	var token: Dictionary = payload.token
	var folds := _folds(pads)
	var levels := {}
	for k: Vector2i in payload.rows:
		if not levels.has(k.x):
			levels[k.x] = [PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array()]
		levels[k.x][mini(k.y,2)].append_array(payload.rows[k])
	var pieces := {}
	var blocks: Array[AABB] = []
	for pad in levels:
		var rows: PackedFloat32Array = levels[pad][0]+levels[pad][1]+levels[pad][2]
		if rows.is_empty():
			continue
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for i in range(0,rows.size(),16):
			var at := Vector3(rows[i+3],rows[i+7],rows[i+11])
			lo = lo.min(at)
			hi = hi.max(at)
		var centre := (lo+hi)*0.5
		var far := PackedFloat32Array()
		for i in range(0,levels[pad][0].size(),16):
			var r: PackedFloat32Array = levels[pad][0].slice(i,i+16)
			var basis := Basis(Vector3(r[0],r[4],r[8]),Vector3(r[1],r[5],r[9]),Vector3(r[2],r[6],r[10]))
			var size := basis.get_scale().abs()
			if maxf(size.x,maxf(size.y,size.z)) < FAR:
				continue
			var at := Vector3(r[3],r[7],r[11])
			if minf(size.x,minf(size.y,size.z)) >= MASS and _upright(basis) and not _collapsed(at,folds):
				blocks.append((Transform3D(basis,at) * AABB(-Vector3.ONE*0.5,Vector3.ONE)).grow(-INSET))
			r[3] -= centre.x
			r[7] -= centre.y
			r[11] -= centre.z
			far.append_array(r)
		for i in range(0,rows.size(),16):
			rows[i+3] -= centre.x
			rows[i+7] -= centre.y
			rows[i+11] -= centre.z
		pieces[pad] = {"rows":rows, "far":far, "centre":centre,
			"levels":[levels[pad][0].size()>>4, levels[pad][1].size()>>4, levels[pad][2].size()>>4]}
	return {"token":token, "resident":resident, "pieces":pieces, "occluders":blocks}

# Box occluders are axis-aligned: a turned box would occlude its whole bounding
# box, more than it covers, so only boxes whose sides follow the world axes count.
static func _upright(basis: Basis) -> bool:
	for v: Vector3 in [basis.x,basis.y,basis.z]:
		var a := v.abs()
		if a.x+a.y+a.z - maxf(a.x,maxf(a.y,a.z)) > 0.0001*v.length():
			return false
	return true

# Mirrors the encounter frontage shader (lab/encounter/atmosphere.gd FRONTAGE),
# which folds these lots away where street_detail.gd builds its own facades:
# two lots each side, 14 m out from the residential hub (pad 0) and 7 m out
# from the service hub (pad 3), 24 to 32 m south. A recipe without one of
# those pads has no such lot to fold. tests/city/scalability.gd pins the
# shader text so the two cannot drift.
static func _folds(pads: Array) -> Array:
	var folds := []
	for fold: Array in [[0,14.0],[3,7.0]]:
		if pads.size() > fold[0]:
			var hub: Dictionary = pads[fold[0]]
			folds.append([Vector2(hub.x,hub.z)/256.0, fold[1]])
	return folds

static func _collapsed(at: Vector3, folds: Array) -> bool:
	for fold: Array in folds:
		var lot: Vector2 = Vector2(at.x,at.z)-fold[0]
		if lot.y < -24.0 and lot.y > -32.0 and absf(absf(lot.x)-fold[1]) < 3.5:
			return true
	return false

func _batch(rows: PackedFloat32Array, centre: Vector3) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _unit
	batch.instance_count = rows.size() >> 4
	batch.buffer = rows
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.position = centre
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return node

# A stand-in hands over to streamed detail: it fades in where the detail fades.
func _hand_over(key: Vector2i, streamed: bool):
	for node: MultiMeshInstance3D in _far.get(key,{}).values():
		node.visibility_range_begin = FADE_END if streamed else 0.0
		node.visibility_range_begin_margin = FADE_MARGIN if streamed else 0.0

func _install_far(parent: Node3D, result: Dictionary):
	var key: Vector2i = result.token.key
	if _far.has(key):
		return
	var standins := {}
	for pad in result.pieces:
		var piece: Dictionary = result.pieces[pad]
		if piece.far.is_empty():
			continue
		var node := _batch(piece.far,piece.centre)
		node.name = "Standin_%d_%d_%d" % [key.x,key.y,pad]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		standins[pad] = node
	_far[key] = standins
	var blocks: Array[OccluderInstance3D] = []
	for box: AABB in result.occluders:
		var shape := BoxOccluder3D.new()
		shape.size = box.size
		var occluder := OccluderInstance3D.new()
		occluder.occluder = shape
		occluder.position = box.get_center()
		occluder.set_meta("bounds",box)
		parent.add_child(occluder)
		blocks.append(occluder)
	_occluders[key] = blocks

func _install(parent: Node3D, result: Dictionary):
	if result.resident:
		if _resident.accept(result.token):
			_install_far(parent,result)
			_hand_over(result.token.key,_batches.has(result.token.key))
		return
	if not _stream.accept(result.token):
		return
	_install_far(parent,result)
	var pieces := {}
	for pad in result.pieces:
		var piece: Dictionary = result.pieces[pad]
		var node := _batch(piece.rows,piece.centre)
		node.visibility_range_end = FADE_END
		node.visibility_range_end_margin = FADE_MARGIN
		node.set_meta("district",pad)
		node.set_meta("levels",piece.levels)
		parent.add_child(node)
		pieces[pad] = node
	_batches[result.token.key] = pieces
	_hand_over(result.token.key,true)

func _start(job: Callable, parent: Node3D):
	var task := Thread.new()
	if task.start(job) == OK:
		_jobs.append(task)
	else:
		_install(parent,job.call())

func update(parent: Node3D, anchor: Vector3, high: bool, energy: float) -> Dictionary:
	_unit.material.set_shader_parameter("feet", anchor)
	_unit.material.set_shader_parameter("luminous",energy)
	var player := Vector2(anchor.x,anchor.z)
	for key in _cells:
		var lo := Vector2(key) * 128.0
		var distance := player.distance_to(player.clamp(lo,lo+Vector2(128,128)))
		if distance <= PREFETCH:
			_wanted[key] = true
		elif distance > RELEASE and _wanted.has(key):
			_wanted.erase(key)
			_stream.drop(key)
			for node in _batches.get(key,{}).values():
				node.free()
			_batches.erase(key)
			_hand_over(key,false)
	for i in range(_jobs.size()-1,-1,-1):
		if not _jobs[i].is_alive():
			_install(parent,_jobs[i].wait_to_finish())
			_jobs.remove_at(i)
	for key in _wanted:
		if _jobs.size() >= MAX_WORKERS:
			break
		var token := _stream.request(key)
		if not token.is_empty():
			_start(prepare.bind(token, _pads.duplicate(true), false), parent)
	# Stand-ins for cells nobody has streamed yet, only while workers are free.
	for key in _cells:
		if _jobs.size() >= MAX_WORKERS:
			break
		if _far.has(key) or _wanted.has(key):
			continue
		var token := _resident.request(key)
		if not token.is_empty():
			_start(prepare.bind(token, _pads.duplicate(true), true), parent)
	var count := 0
	for group in _batches.values():
		for pad in group:
			var s: Dictionary = _pads[pad]
			var dist := player.distance_to(Vector2(s.x,s.z)/256.0)
			var node: MultiMeshInstance3D = group[pad]
			var levels: Array = node.get_meta("levels")
			var shown: int = levels[0]
			if dist < 60.0:
				shown += levels[1] + (levels[2] if high else 0)
			node.multimesh.visible_instance_count = shown
			# The frozen report counted instances by the frozen rule; keep it.
			if dist < 96.0:
				count += shown
	var chunks := _batches.keys()
	chunks.sort()
	return {"chunks":chunks, "active_jobs":_jobs.size(), "detail":count, "standins":_far.size(),
		"idle":_jobs.is_empty() and _batches.size() == _wanted.size() and _far.size() == _cells.size()}

# Called just before each draw with the final eye. Checks both the eye segment
# and the shader's own hole axis, which may lag a moved camera by a frame.
func sightline(feet: Vector3, eye: Vector3) -> int:
	var axis := eye
	var ray: Variant = _unit.material.get_shader_parameter("ray")
	if ray is Vector2:
		axis = feet + Vector3(ray.x,1.0,ray.y) * 40.0
	var live := 0
	for blocks in _occluders.values():
		for occluder: OccluderInstance3D in blocks:
			var bounds: AABB = occluder.get_meta("bounds").grow(SIGHTLINE)
			var open := bounds.intersects_segment(feet,eye) != null or bounds.intersects_segment(feet,axis) != null
			occluder.visible = not open
			live += int(not open)
	return live
