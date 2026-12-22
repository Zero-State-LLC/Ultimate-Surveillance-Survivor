extends RefCounted
## A separate decorative load for the development benchmark. No collision or actor nodes.
## Distribute the exact count over one hundred 64 m chunks. Frustum culling stays active.
static func install(game, focus: Vector3, total: int):
	var shape := BoxMesh.new()
	shape.size = Vector3(0.18,0.04,0.12)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("5d686b")
	shape.material = paint
	var added := 0
	for chunk in 100:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shape
		batch.instance_count = floori(total / 100.0)
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = focus + Vector3((chunk%10-5)*64,0.03,(floori(chunk/10.0)-5)*64)
		for i in batch.instance_count:
			var at := Vector3((i*73%1021)/1021.0*64,0.0,(i*127%1031)/1031.0*64)
			batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
			added += 1
		game.add_child(node)
	print("STRESS distributed ",added," in 100 chunks")
	return added
