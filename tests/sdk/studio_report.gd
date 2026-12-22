extends SceneTree
const Document := preload("res://studio_document.gd")
func _initialize():
	var doc := Document.new()
	doc.start("harbor")
	var result := {"ticket":"a".repeat(32),"project":doc.Kit.sha(doc.project)}
	var response := {"project":result.project,"outcome":"extracted","ticks":9338,"recipe":"e".repeat(64),"events":"f".repeat(64)}
	if not doc.has_method("report_message"):
		print("FAIL missing disposable outcome")
		quit(1)
		return
	var hint: String=doc.report_message(response,result)
	if not "Extracted" in hint or not "9338" in hint or not "eeeeeeeeeeee" in hint:
		print("FAIL missing verified fields")
		quit(1)
		return
	response.project = "b".repeat(64)
	if doc.report_message(response,result)!="":
		print("FAIL matched the wrong playtest")
		quit(1)
		return
	print("PASS SDK disposable outcome")
	quit()
