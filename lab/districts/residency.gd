extends RefCounted

const Stream := preload("res://stream.gd")
const Kit := preload("res://frontage.gd")

const PREFETCH := 48.0
const RELEASE := 60.0
const MAX_WORKERS := 2

var _stream := Stream.new()
var _jobs: Array[Thread] = []
var _wanted := {}
var _batches := {}
var _pads: Array
var _cells: Array[Vector2i] = []
var _unit := BoxMesh.new()

func _init():
	var material := ShaderMaterial.new()
	material.shader = preload("res://frontage.gdshader")
	_unit.material = material

func begin(admitted: Dictionary, generation: int):
	_stream.begin(admitted,generation)
	_wanted.clear()
	_batches.clear()
	_cells.clear()
	_pads = admitted.recipe.surfaces
	for chunk in admitted.recipe.chunks:
		_cells.append(Vector2i(chunk.x, chunk.z))

func finish():
	for thread in _jobs:
		var result: Dictionary = thread.wait_to_finish()
		_stream.cancel(result.token)
	_jobs.clear()

func _install(parent: Node3D, payload: Dictionary):
	if not _stream.accept(payload.token):
		return
	var pieces := {}
	for k in payload.rows:
		var data: PackedFloat32Array = payload.rows[k]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = _unit
		batch.instance_count = data.size() >> 4
		batch.buffer = data
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.set_meta("district",k.x)
		node.set_meta("level",k.y)
		node.visible = false
		parent.add_child(node)
		pieces[k] = node
	_batches[payload.token.key] = pieces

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
	for i in range(_jobs.size()-1,-1,-1):
		if not _jobs[i].is_alive():
			_install(parent,_jobs[i].wait_to_finish())
			_jobs.remove_at(i)
	for key in _wanted:
		if _jobs.size() >= MAX_WORKERS:
			break
		var token := _stream.request(key)
		if token.is_empty():
			continue
		var task := Thread.new()
		var job := Kit.bake.bind(token, _pads.duplicate(true))
		if task.start(job) == OK:
			_jobs.append(task)
		else:
			_install(parent,job.call())
	var count := 0
	for group in _batches.values():
		for key in group:
			var s: Dictionary = _pads[key.x]
			var dist := player.distance_to(Vector2(s.x,s.z)/256.0)
			var node: MultiMeshInstance3D = group[key]
			node.visible = dist < 96.0 and (key.y == 0 or (dist < 60.0 and (high or key.y == 1)))
			if node.visible:
				count += node.multimesh.instance_count
	var chunks := _batches.keys()
	chunks.sort()
	return {"chunks":chunks, "active_jobs":_jobs.size(), "detail":count,
		"idle":_jobs.is_empty() and _batches.size() == _wanted.size()}
