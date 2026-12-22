extends SceneTree
## #24 A03 A07. Later drops must not erase earlier deliveries.
func _initialize():
	check.call_deferred()

func check():
	var route := preload("res://route.gd").new()
	if not route.begin("0",true):
		quit(1)
		return
	var view := preload("res://signals.gd").new()
	root.add_child(view)
	var frame := route.state
	var facts := []
	for kind in ["alertDelivered","alertDropped"]:
		facts.append({"eventType":kind,"tick":58 if not facts else 60,"primaryId":"71","secondaryId":"73",
			"payload":{"sequence":facts.size()+1,"source":"71","hop":1}})
		frame.tick = facts.back().tick
		view.present(frame,[facts.back()],false,false)
	var report: String = view.captions().packet
	print("chain ",report)
	if not ("73" in report and "cut" in report.to_lower() and "delivered" in report.to_lower()):
		quit(1)
		return
	frame.tick += 100
	view.present(frame,[],false,false)
	if view.captions().packet == report:
		quit(2)
		return
	print("PASS street")
	quit()
