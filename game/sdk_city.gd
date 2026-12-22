extends RefCounted
## Creator city 001. Seven fixed roles, editable geometry. All lengths become Q8
## here, before either the simulation or a preview receives the recipe.
const World := preload("res://world_recipe.gd")
const Source := preload("res://world_source.gd")
const Geometry := preload("res://world_geometry.gd")
const U := Source.TUNING.unit
const ARENA := "uss-kit-city-001"
const GENERATOR := "uss-kit-worldgen-001"
const GRID := 64
const NAMES := {
	"harbor":["Rain Market","Cable Basin","Low Tide Square","Crane Row","Storm Exchange","Harbor House","Lantern Pier"],
	"compact":["Brick Row","Station Yard","Common Green","Print Works","Mill Exchange","Assembly Hall","Canal Walk"]
}


static func template(layout: String = "harbor") -> Dictionary:
	if layout not in ["harbor","standard","compact"]:
		return {}
	var pads := []
	for i in Source.PLAN.districts.size():
		var row: Array = Source.PLAN.districts[i]
		@warning_ignore("integer_division")
		var pad := {"name":row[0] if layout == "standard" else NAMES[layout][i],
			"x":row[1]/GRID,"z":row[3]/GRID,"height":row[2],"cover":0,"spawn":0,
			"camera":-14,"relay":6,"facade":["brick","steel","glass","steel","glass","brick","steel"][i]}
		pads.append(pad)
	if layout != "standard":
		pads[6].x = 2
		pads[6].z = 1
	if layout == "compact":
		pads[5].x = 1
		pads[5].z = 1
	return {"layout":layout,"theme":{"harbor":"harbor","standard":"slate","compact":"moss"}[layout],"districts":pads}


static func authority(city: Dictionary) -> Dictionary:
	var pads := []
	for d in city.districts:
		pads.append({"x":d.x,"z":d.z,"height":d.height,"cover":d.cover,
			"spawn":d.spawn,"camera":d.camera,"relay":d.relay})
	return {"districts":pads}


static func _fail(code: String, path: String, message: String) -> Dictionary:
	return {"ok":false,"error":{"code":code,"severity":"error","path":path,"message":message}}


const COORDS := ["x","z","height","cover","spawn","camera","relay"]
const OPTIONS := {"cover":[-13,-10,0,10,13],"spawn":[-8,0,8],"camera":[-14,-13,-12],"relay":[5,6,7]}


static func _fields(record: Dictionary, valid: Array, path: String) -> Dictionary:
	for key in record:
		if typeof(key) != TYPE_STRING or key not in valid:
			return _fail("unknown",path,"Remove the unrecognized field.")
	for key in valid:
		if not record.has(key):
			return _fail("missing",path+"."+key,"Provide the missing field.")
	return {}


static func _placement(d: Dictionary, path: String) -> Dictionary:
	for key in COORDS:
		if typeof(d[key]) != TYPE_INT:
			return _fail("integer",path+"."+key,"Enter a whole number.")
	for key in ["x","z"]:
		if d[key] < -4 or d[key] > 4:
			return _fail("grid",path+"."+key,"Keep each district within grid cells −4 to 4.")
	if d.height < 0 or d.height > 4:
		return _fail("height",path+".height","Set the height between 0 and 4 metres.")
	for key in OPTIONS:
		if d[key] not in OPTIONS[key]:
			return _fail("offset",path+"."+key,"Choose one of these offsets in metres "+str(OPTIONS[key])+".")
	return {}


static func _inspect(city: Dictionary, styled: bool) -> Dictionary:
	var issue := _fields(city,["districts","theme","layout"] if styled else ["districts"],"declaration")
	if issue:
		return issue
	if styled:
		if typeof(city.theme) != TYPE_STRING or city.theme not in ["slate","harbor","moss"]:
			return _fail("theme","declaration.theme","Choose Slate, Harbor or Moss.")
		if typeof(city.layout) != TYPE_STRING or city.layout not in ["compact","standard","harbor"]:
			return _fail("layout","declaration.layout","Choose Compact, Standard or Harbor.")
	if typeof(city.districts) != TYPE_ARRAY or city.districts.size() != Source.PLAN.districts.size():
		return _fail("count","declaration.districts","Supply all seven district roles in order.")
	var names := {}
	var taken := {}
	var keys := COORDS + ["name","facade"] if styled else COORDS
	var printable := RegEx.create_from_string("\\A(?=.*[^\\p{Z}])[^\\p{C}\\p{Zl}\\p{Zp}]+\\z")
	for i in city.districts.size():
		var d: Variant = city.districts[i]
		var path := "declaration.districts[%d]" % i
		if typeof(d) != TYPE_DICTIONARY:
			return _fail("shape",path,"Provide a district record.")
		issue = _fields(d,keys,path)
		if not issue:
			issue = _placement(d,path)
		if issue:
			return issue
		var cell := Vector2i(d.x,d.z)
		if cell in taken:
			return _fail("overlap",path,"This cell already holds district %d." % taken[cell])
		taken[cell] = i+1
		if styled:
			if typeof(d.facade) != TYPE_STRING or d.facade not in ["brick","glass","steel"]:
				return _fail("facade",path+".facade","Choose Brick, Glass or Steel.")
			if typeof(d.name) != TYPE_STRING or d.name.length() > 24 or not d.name.strip_edges() or not printable.search(d.name):
				return _fail("name",path+".name","Use 1 to 24 printable characters.")
			var name_key: String = d.name.strip_edges().to_lower()
			if name_key in names:
				return _fail("duplicate",path+".name","Choose a distinct district name.")
			names[name_key] = true
	# Adjacent cells leave one 16 m gap for a clear straight ramp. Distinct
	# cells imply at most one such connection per side, even on folded layouts.
	for edge in Source.PLAN.links:
		var a: Dictionary = city.districts[edge[0]-1]
		var b: Dictionary = city.districts[edge[1]-1]
		if absi(a.x-b.x)+absi(a.z-b.z) != 1:
			return _fail("link","declaration.districts[%d]" % (edge[1]-1),
				"Place districts %d and %d one cell apart horizontally or vertically." % [edge[0],edge[1]])
	return {}


static func check(city: Dictionary) -> Dictionary:
	for mode in ["quick","standard"]:
		var result := compile(city,"0",mode)
		if not result.ok:
			return result
	return {"ok":true}


static func compile(city: Dictionary, seed: String, mode: String) -> Dictionary:
	var issue := _inspect(city,true)
	if issue:
		return issue
	return _materialize(authority(city),seed,mode)


# Compare with the generated schema first. Variant equality alone would accept
# a floating point substitute for an integer. Recursion is bounded by expected.
static func _exact(value: Variant, expected: Variant) -> bool:
	if typeof(value) != typeof(expected):
		return false
	if typeof(expected) == TYPE_DICTIONARY:
		if value.size() != expected.size():
			return false
		for key in value:
			if typeof(key) != TYPE_STRING or not expected.has(key) or not _exact(value[key],expected[key]):
				return false
		return true
	if typeof(expected) == TYPE_ARRAY:
		if value.size() != expected.size():
			return false
		for index in expected.size():
			if not _exact(value[index],expected[index]):
				return false
		return true
	return value == expected


static func validate(recipe: Variant) -> Dictionary:
	if typeof(recipe) != TYPE_DICTIONARY or typeof(recipe.get("request")) != TYPE_DICTIONARY:
		return _fail("shape","recipe.request","Supply the world request.")
	var request: Dictionary = recipe.request
	if typeof(request.get("generatorVersion")) != TYPE_STRING:
		return _fail("shape","recipe.request.generatorVersion","Provide a generator version string.")
	if request.generatorVersion != GENERATOR:
		var stock := World.validate(recipe)
		if not stock.ok:
			return _fail(stock.error.code,stock.error.path,"The stock world recipe failed validation.")
		return stock
	if typeof(request.get("plan")) != TYPE_DICTIONARY or typeof(request.get("seed")) != TYPE_STRING \
			or typeof(request.get("mode")) != TYPE_STRING:
		return _fail("shape","recipe.request","Supply a city plan, seed and mode.")
	var issue := _inspect(request.plan,false)
	if issue:
		return issue
	var expected := _materialize(authority(request.plan),request.seed,request.mode)
	if expected.ok and not _exact(recipe,expected.recipe):
		return _fail("substitution","recipe","Regenerate the city from the project and seed.")
	return expected


static func _materialize(plan: Dictionary, seed: String, mode: String) -> Dictionary:
	if mode not in ["quick","standard"]:
		return _fail("mode","request.mode","Custom cities support Quick and Standard.")
	if not preload("res://world_rng.gd").valid_seed(seed):
		return _fail("seed","request.seed","Use an unsigned 64-bit decimal seed without leading zeroes.")
	var world := World.compile({"generatorVersion":Source.TUNING.generatorVersion,
		"arenaVersion":Source.TUNING.arenaVersion,"seed":seed,"mode":mode,
		"sourceDigest":Source.SOURCE,"contentDigest":Source.CONTENT})
	if not world.ok:
		return _fail(world.error.code,world.error.path,"The base world could not be compiled.")
	var r: Dictionary = world.recipe
	r.request.merge({"generatorVersion":GENERATOR,"arenaVersion":ARENA,"baseDigest":Source.SOURCE,
		"sourceDigest":JSON.stringify(plan).sha256_text(),"plan":plan},true)
	for i in plan.districts.size():
		_place(r,i,plan.districts[i])
	for link in r.links:
		_join(r,link)
	r.chunks = Geometry.chunks(r)
	var issue := Geometry.check(r)
	if issue:
		return _fail(issue.error.code,issue.error.path,"Check the district layout and its access routes.")
	return {"ok":true,"recipe":r,"recipeDigest":JSON.stringify(r).sha256_text()}


static func _place(r: Dictionary, index: int, d: Dictionary):
	var s: Dictionary = r.surfaces[index]
	var shift_x: int = d.x*GRID*U - s.x
	var shift_z: int = d.z*GRID*U - s.z
	var shift_y: int = d.height*U - s.y
	for k in ["x","x0","x1"]:
		s[k] += shift_x
	for k in ["z","z0","z1"]:
		s[k] += shift_z
	s.y += shift_y
	for items in [r.slots,r.sockets,r.spawns]:
		for p in items:
			if p.surface != s.id:
				continue
			p.x += shift_x
			p.y += shift_y
			p.z += shift_z
			match p.kind:
				"camera": p.z = s.z + d.camera*U
				"relay","disrupt": p.z = s.z + d.relay*U
				"arrival":
					if d.spawn:
						p.x = s.x + d.spawn*U
	for box in r.solids:
		if box.surface != s.id:
			continue
		var dx := shift_x
		var dz := shift_z
		if box.kind == "mount":
			dz = s.z + d.camera*U - ((box.z0 + box.z1) >> 1)
		elif box.kind == "column" and d.cover:
			dx = s.x + d.cover*U - ((box.x0 + box.x1) >> 1)
		box.x0 += dx
		box.x1 += dx
		box.y0 += shift_y
		box.y1 += shift_y
		box.z0 += dz
		box.z1 += dz


# Traversal expects a west→east or north→south deck. The link is bidirectional.
# A lock still belongs to the destination role even when we reverse the deck.
static func _join(r: Dictionary, link: Dictionary):
	var a: Dictionary = r.surfaces[int(link.from)-21]
	var b: Dictionary = r.surfaces[int(link.to)-21]
	var dx: int = signi(b.x-a.x)
	var dz: int = signi(b.z-a.z)
	var half: int = link.width >> 1
	for door in r.solids:
		if door.kind != "gate" or door.surface != b.id:
			continue
		var x: int = b.x - dx*(Source.PLAN.half-2)*U
		var z: int = b.z - dz*(Source.PLAN.half-2)*U
		var rx := U if dx else half+U
		var rz := U if dz else half+U
		door.x0 = x-rx
		door.x1 = x+rx
		door.z0 = z-rz
		door.z1 = z+rz
	if dx < 0 or dz < 0:
		var swap := a
		a = b
		b = swap
		link.from = a.id
		link.to = b.id
	link.a = [a.x1 if dx else a.x,a.y,a.z1 if dz else a.z]
	link.b = [b.x0 if dx else b.x,b.y,b.z0 if dz else b.z]
	link.x0 = link.a[0] - (half if dz else 0)
	link.x1 = link.b[0] + (half if dz else 0)
	link.z0 = link.a[2] - (half if dx else 0)
	link.z1 = link.b[2] + (half if dx else 0)
