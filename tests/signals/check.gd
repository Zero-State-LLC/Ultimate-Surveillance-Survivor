extends SceneTree
## U06 / A03 / A07. Exercise the captions used for drawing. Native layout
## and motion require separate review.
# The shipped encounter camera offset (lab/encounter/main.gd VIEW, 45 degrees).
var SHIPPED_VIEW: Vector3 = load("res://main.gd").VIEW
func _initialize():
	call_deferred("_test")

func _test():
	var view = load("res://signals.gd").new()
	root.add_child(view)
	var camera := {"id":"71","kind":"camera","x":256,"y":0,"z":0,"surface":"1",
		"integrity":2,"maxIntegrity":3,"status":"suppressed","until":180}
	var network := {"nodes":[camera],"targetId":"71","holdTicks":0,"ready":1,
		"activeCameras":0,"totalCameras":1,"destroyedCameras":0,"blackout":false}
	var frame := {"nodes":network,"tick":90,"terminal":"","player":{"x":0,"y":0,"z":0,"surface":"1"},
		"contact":{"alerts":{"pending":[],"delivered":[]}}}
	view.present(frame,[],false,false)
	var text: Dictionary = view.captions()
	if "BLACKOUT" in text.summary or "CAM 71" not in text.target or "2/3" not in text.target or "1.5 s" not in text.target:
		print("FAIL suppression mistaken for permanent damage ", text)
		quit(1)
		return
	frame.contact.recoveryFloor = 450
	view.present(frame,[],false,false)
	if view.captions().feedback!="Destroy +150 Exposure • Floor 500":
		print("FAIL missing camera cost")
		quit(1)
		return
	frame.contact.recoveryFloor = 500
	camera.kind = "relay"
	view.present(frame,[],false,false)
	if "+150" in view.captions().feedback or "Floor 500" not in view.captions().feedback:
		print("FAIL relay should not forecast a spike")
		quit(1)
		return
	camera.kind = "camera"
	camera.status = "active"
	network.holdTicks = 30
	network.activeCameras = 1
	frame.tick = 210
	view.present(frame,[{"eventType":"alertDelivered","primaryId":"71","secondaryId":"72","tick":210}],true,false)
	text = view.captions()
	if text.get("packet","") != "Delivered  71 → 72" or "50%" not in text.target or "RB" not in text.get("action",""):
		print("FAIL interaction or alert delivery ", text)
		quit(1)
		return
	frame.tick = 300
	network.merge({"targetId":"","activeCameras":0,"destroyedCameras":1,"blackout":true,"holdTicks":0}, true)
	camera.merge({"status":"destroyed","integrity":0,"until":0}, true)
	view.present(frame,[{"eventType":"tamperSpike","tick":300,"primaryId":"71","payload":{"amount":150}}],false,false)
	text = view.captions()
	if "BLACKOUT" not in text.summary or "Delivered" in text.packet or "+150" not in text.get("feedback",""):
		print("FAIL blackout or tamper cost ", text)
		quit(1)
		return
	frame.tick = 0
	view.present(frame,[],false,true)
	if view.visible or "+150" in view.captions().feedback:
		print("FAIL stale feedback on retry")
		quit(1)
		return
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = SHIPPED_VIEW
	cam.look_at(Vector3.ZERO)
	camera.y = 128
	camera.z = -512
	var mark: Dictionary = view.marker(cam,camera)
	if not mark.anchor.is_equal_approx(cam.unproject_position(Vector3(1,0.5,-2))) or "DOWN" not in mark.caption:
		print("FAIL destroyed node anchor or status")
		quit(1)
		return
	print("PASS signals")
	quit()
