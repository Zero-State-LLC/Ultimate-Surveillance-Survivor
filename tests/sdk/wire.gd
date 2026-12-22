extends SceneTree
var errors := 0
func expect(condition: bool, what: String):
	if not condition:
		print("FAIL ",what)
		errors += 1

func _initialize():
	var wire = load("res://sdk_wire.gd")
	if wire == null:
		quit(1)
		return
	var record := {"name":"Ferry 8","scale":1000,"size":[-2,0,1]}
	var compact := '{"name":"Ferry 8","scale":1000,"size":[-2,0,1]}'
	expect(wire.decode(compact,true).get("data") == record,"canonical integers")
	expect(wire.decode(compact,true).data.scale is int,"restore exact integer type")
	for input in ['{}{}','{ "x":1}','{"x":1,"x":1}','{"x":2.1}','{"x":1e6}','{"x":null}','{"x":false}',"[".repeat(14)+"]".repeat(14),"x".repeat(262145)]:
		expect(not wire.decode(input,true).ok,"unsupported shape")
	var manifest := {"schema":"uss-kit-001","id":"local.harbor.boat","version":"1.0.3","type":"city","name":"Quay","author":"Crew","license":"original","source":"Hand drawn","scope":"private","sdk":"0.1","rules":"uss-rules-001","dependencies":[]}
	expect(wire.manifest(manifest).ok,"baseline")
	for field in ["schema","id","name","author","license","source","scope","sdk","rules","dependencies","type","version"]:
		var m := manifest.duplicate(true)
		m.erase(field)
		expect(not wire.manifest(m).ok,"missing "+field)
		m[field]=["bad"]
		expect(not wire.manifest(m).ok,"typed "+field)
	for s in ["abc","..","a../b","official.vendor","uss.official","a.b ","a.B","a.b\n"]:
		var m := manifest.duplicate(true)
		m.id = s
		expect(not wire.manifest(m).ok,"namespaced ID")
	if not errors:
		print("PASS SDK wire and manifest")
	quit(int(errors>0))
