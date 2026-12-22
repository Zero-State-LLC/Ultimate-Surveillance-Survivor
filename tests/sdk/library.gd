extends SceneTree
const Library := preload("res://sdk_library.gd")
const Kit := preload("res://sdk_kit.gd")
var failed := false
func expect(result: bool, why: String):
	if not result:
		print("FAIL ",why)
		failed = true

func _initialize():
	var db := Library.new()
	expect(db.refresh() and db.data.catalog.is_empty(),"fresh library")
	var one := Kit.template("player")
	var rev := one.duplicate(true)
	rev.manifest.version = "1.0.1"
	rev.declaration.palette = "slate"
	var h := Kit.sha(one)
	var v := Kit.sha(rev)
	expect(db.install(one).ok and db.data.selected.is_empty(),"import disabled")
	expect(db.enable(h).ok,"enable")
	var before := db.selection()
	var impostor := one.duplicate(true)
	impostor.manifest.name="Occupied"
	expect(not db.install(impostor).ok and db.data.catalog.size()==1,"conflicting bytes")
	expect(db.install(rev).ok and db.selection().lock==before.lock,"side by side")
	expect(db.enable(v).ok and db.selection().lock!=before.lock,"switch revision")
	expect(db.enable(h).ok and db.selection().lock==before.lock,"rollback")
	var retry := Library.new()
	expect(retry.refresh() and retry.selection().lock==before.lock,"persistent")
	expect(db.remove(h).ok and db.data.selected.is_empty(),"remove selection")
	expect(not retry.enable(v).ok,"stale writer")
	expect(not Kit.restore(db.data.catalog,before.lock).ok,"no silent substitution")
	expect(db.install(one).ok and Kit.restore(db.data.catalog,before.lock).ok,"reinstall")
	expect(not DirAccess.dir_exists_absolute("user://ultimate-v3"),"official isolation")
	var stage := ProjectSettings.globalize_path("user://uss-custom-v1/stage-aborted")
	DirAccess.make_dir_recursive_absolute(stage)
	expect(db.refresh() and db.data.catalog.size()==2,"ignore abandoned stage")
	if not failed:
		print("PASS SDK library update rollback stale recovery")
	quit(int(failed))
