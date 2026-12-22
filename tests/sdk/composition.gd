extends SceneTree
## Exercise the real Home launch, public Route and player projection with and without each kit.
const Kit := preload("res://sdk_kit.gd")
const Archive := preload("res://archive.gd")
const Pilot := preload("res://world_pilot.gd")
var failures := 0
var game

func check(ok: bool, what: String):
	if not ok:
		print("FAIL ",what)
		failures+=1

func _initialize():
	_run.call_deferred()

func _run():
	var official := Archive.new()
	var base := official.load()
	base.preferences["sdkSentinel"]="Keep"
	check(official.commit(base),"seed private save")
	var archive_path := "user://ultimate-v3/generation-1/profile"
	var frozen := FileAccess.get_sha256(archive_path)
	check(frozen.length()==64,"frozen official file")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var db = game.content.db
	var worlds := {}
	var history := 0
	for layout in ["official","harbor"]:
		for cast in [false,true]:
			game._title()
			game.home.hide()
			game.content.open(false,false)
			check(db.clear_selection().ok,"clear")
			var kinds := []
			if layout=="harbor":
				kinds.append("harbor")
			if cast:
				kinds.append_array(["player","enemy","boss"])
			for kind in kinds:
				var p := Kit.template(kind)
				check(db.install(p).ok and db.enable(Kit.sha(p)).ok,"compose "+kind)
			if not kinds:
				game.content.hide()
				game.info.show()
				game._open_picker("quick")
				# Keep the official control run read-only.
				game.shooting=true
			else:
				game._custom_picker(db.selection(),"quick")
			game._selection.seed="20261212"
			game._selection.kit=game.KITS.find("chorus")
			game._selection.difficulty=0
			game.choosing=false
			game._launch()
			check((game.course.state.identity.arenaVersion=="uss-kit-city-001")== (layout=="harbor"),"identity")
			check((game.city._actor._custom!=null)==cast,"courier binding")
			check((not game.horde._skin.is_empty())==cast,"VAT binding")
			var pilot := Pilot.new()
			var events := HashingContext.new()
			events.start(HashingContext.HASH_SHA256)
			for i in 420:
				var before: Dictionary=game.course.state
				check(pilot.advance(game.course),"accepted frame")
				game._review_feedback(before)
				events.update(JSON.stringify(game.course.events).to_utf8_buffer())
				if i%12==0:
					game.quality="high" if cast else "performance"
					game.enlarged=cast
					game.reduced=cast
					game._show_state()
			var evidence: Array=[game.course.world.recipeDigest,game.course.kernel.digest(),events.finish().hex_encode()]
			if not cast:
				worlds[layout]=evidence
			else:
				check(worlds[layout]==evidence,"cosmetic parity")
			print("SDK composition ",layout," ",cast," ",evidence)
			game.shooting=false
			game._title()
			if kinds:
				history+=1
			check(db.refresh() and db.data.history.size()==history,"private recording")
			check(FileAccess.get_sha256(archive_path)==frozen and Archive.new().load()==base,"official save unchanged")
	check(worlds.official!=worlds.harbor,"genuine geometry change")
	await game.silence()
	game.queue_free()
	await process_frame
	if not failures:
		print("PASS SDK compositions and existing profile isolation")
	quit(int(failures!=0))
