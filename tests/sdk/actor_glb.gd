extends SceneTree
## SDK-A06/A12. Exercise both raw authoring and cooked admission; no imported scene or plug-in.
const Actor := preload("res://sdk_actor.gd")
const PATH := "user://actor-test-001.glb"
var failures := 0

func expect(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func fixture() -> Dictionary:
	return {"asset":{"version":"2.0"}, "scene":0, "scenes":[{"nodes":[0]}], "nodes":[{"mesh":0}],
		"meshes":[{"primitives":[{"attributes":{"POSITION":0}, "indices":1}]}],
		"accessors":[{"bufferView":0, "componentType":5126, "count":3, "type":"VEC3",
				"min":[-0.12,0.30,0], "max":[0.12,0.39,0]},
			{"bufferView":1, "componentType":5123, "count":3, "type":"SCALAR"}],
		"bufferViews":[{"buffer":0, "byteLength":36}, {"buffer":0, "byteOffset":36, "byteLength":6}],
		"buffers":[{"byteLength":42}]}

func write_glb(doc: Dictionary, first := -0.12):
	var header := JSON.stringify(doc).to_utf8_buffer()
	while header.size()%4:
		header.append(32)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	for i in [0x46546c67, 2, 72+header.size(), header.size(), 0x4e4f534a]:
		f.store_32(i)
	f.store_buffer(header)
	f.store_32(44)
	f.store_32(0x004e4942)
	for v in [first,0.30,0, 0,0.39,0, 0.12,0.30,0]:
		f.store_float(v)
	for i in [0,1,2,0]:
		f.store_16(i)
	f.close()

func _initialize():
	write_glb(fixture())
	var cooked: Dictionary = Actor.cook_glb(PATH, "head")
	if not cooked.ok:
		printerr("FAIL ", cooked)
		quit(1)
		return
	var decl := Actor.template()
	decl.parts = cooked.parts
	var part: Dictionary = cooked.parts[0]
	expect(part.bone == "head" and part.indices == [0,1,2] and part.vertices == [-120,300,0, 0,390,0, 120,300,0], "Quantize local XYZ")
	expect(part.sha256 == FileAccess.get_sha256(PATH), "Provenance identifies input bytes")
	expect(Actor.check(decl).ok and Actor.check(decl).triangles == 1, "Admit cooked geometry")
	expect(not Actor.cook_glb(PATH, "foot_L").ok, "No unapproved sockets")
	expect(not Actor.cook_glb(PATH, "chest").ok, "Respect individual socket bounds")
	for edit in [{"bone":"foot_R"}, {"indices":[0,1,3]}, {"indices":[0,0,1]}, {"vertices":[1.0,1,0,0,1,0,2,2,2]},
			{"vertices":[1,2,3,4,5,6,7,8,9]}, {"vertices":[-900,2,3,4,5,6,7,8,9]},
			{"sha256":"unknown"}, {"sha256":"-" + "a".repeat(63)}, {"material":"res://script"}]:
		var bad := decl.duplicate(true)
		bad.parts[0].merge(edit, true)
		expect(not Actor.check(bad).ok, "Reject cooked edit " + str(edit))
	for field in ["extensions", "skins", "animations", "images", "materials", "cameras"]:
		var d := fixture()
		d[field] = []
		write_glb(d)
		expect(not Actor.cook_glb(PATH, "head").ok, "No extra " + field)
	for case in ["uri","view","accessor","transform","target","mode","fraction","huge","rig","type","sparse",
			"extra","mismatch","bounds","component","targetType","name","modeType","assetType","version","short","omit"]:
		var d := fixture()
		match case:
			"uri": d.buffers[0].uri = "file:///unknown.bin"
			"view": d.bufferViews[0].byteOffset = 28
			"accessor": d.accessors[0].byteOffset = 8
			"transform": d.nodes[0].scale = [1,2,1]
			"target": d.meshes[0].primitives[0].targets = []
			"mode": d.meshes[0].primitives[0].mode = 5
			"fraction": d.bufferViews[0].byteLength = 36.1
			"huge": d.accessors[0].count = 4294967295
			"rig": d.meshes[0].primitives[0].attributes.WEIGHTS_0 = 1
			"type": d.nodes[0] = "skip"
			"sparse": d.accessors[0].sparse = {}
			"extra": d.accessors[1].min = {"uri":"other"}
			"mismatch": d.accessors[0].max = [0,0,0]
			"bounds": d.accessors[0].min = [0,0,{}]
			"component": d.accessors[0].type = []
			"targetType": d.bufferViews[0].target = {}
			"name": d.nodes[0].name = {"callback": "skip"}
			"modeType": d.meshes[0].primitives[0].mode = []
			"assetType": d.asset.generator = []
			"version": d.asset.version = {}
			"short": d.accessors[0].min = [0,0]
			"omit": d.accessors[0].erase("max")
		write_glb(d)
		expect(not Actor.cook_glb(PATH, "head").ok, "Reject " + case)
	for first in [NAN, INF, 0.42]:
		write_glb(fixture(), first)
		expect(not Actor.cook_glb(PATH, "head").ok, "Reject invalid vertex")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	for path in OS.get_cmdline_user_args():
		var tested: Dictionary = Actor.cook_glb(path, "head")
		expect(tested.ok, "Blender export " + str(tested.get("error", "")))
		if tested.ok:
			decl.parts = tested.parts
			var status := Actor.check(decl)
			expect(status.ok, "Admit Blender export")
			print("Blender triangles ", status.triangles, " | source ", decl.parts[0].sha256)
	print("SDK GLB | failures ", failures)
	quit(1 if failures else 0)
