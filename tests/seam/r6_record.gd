extends SceneTree
## A06 A07 A11 A14. Accepted damage, duplicate presentations and two urgent warnings.
const Net:=preload("res://signals.gd")
func _initialize():
	run.call_deferred()
func run():
	var route:=preload("res://route.gd").new()
	if not route.operation("standard","20261212","afterimage","normal",false,true):
		quit(1)
		return
	var net:=Net.new()
	root.add_child(net)
	net.compact=true
	net.operation="standard"
	var frame:Dictionary=route.state.duplicate(true)
	net.present(frame.duplicate(true),[],false,false)
	frame.tick=94
	frame.pulse.sync=true
	frame.pulse.syncUntil=274
	net.present(frame.duplicate(true),[{"eventType":"syncGranted","tick":94,"payload":{"kind":"contactBreak"}}],false,false)
	frame.tick=105
	frame.pulse.sync=false
	net.present(frame.duplicate(true),[{"eventType":"syncSpent","tick":105,"payload":{"id":"133"}}],false,false)
	frame.tick=108
	var hurt:={"eventType":"damage","primaryId":"124","secondaryId":"126","tick":108,"payload":{"id":"133","amount":18,"sync":true}}
	frame.pulse.forecasts=[{"kind":"relayWarden","id":"247","hitTick":130},{"kind":"relayWarden","id":"249","hitTick":131}]
	net.present(frame.duplicate(true),[hurt],false,false)
	var delayed:bool=net.captions().get("ack","")==""
	frame.tick=132
	frame.pulse.forecasts.clear()
	net.present(frame.duplicate(true),[],false,false)
	var message:String=net.captions().get("ack","")
	var count:int=net.book.pages.size()
	net.present(frame.duplicate(true),[],false,false)
	print("NOTICE ",message," LOG ",net.report_page(0))
	var ok:bool=delayed and "18" in message and "hit" in message and count>=3 and net.book.pages.size()==count
	frame.tick=204
	net.present(frame.duplicate(true),[],false,false)
	ok=ok and "spent" not in net.captions().payoff
	frame.tick=240
	net.present(frame.duplicate(true),[{"eventType":"syncSpent","tick":240,"payload":{"id":"244"}}],false,false)
	frame.tick=245
	var block:={"eventType":"guardSpent","tick":245,"secondaryId":"215","payload":{"id":"244"}}
	net.present(frame.duplicate(true),[block],false,false)
	if "blocked" not in net.captions().get("ack",""):
		print("FAIL guard response")
		ok=false
	net.present(route.state,[],false,false)
	ok=ok and net.captions().get("ack","").is_empty() and net.book.pages.is_empty()
	print("PASS R6 record" if ok else "FAIL R6 record")
	net.queue_free()
	quit(0 if ok else 1)
