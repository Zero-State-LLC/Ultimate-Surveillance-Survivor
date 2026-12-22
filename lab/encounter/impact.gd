extends Node3D
## U-16. Projection time is measured only in accepted ticks, including card seeks.
const INK := Color("122039")
const MINT := Color("52fcca")
const GOLD := Color("ffc64d")
const CORAL := Color("ff5368")
var _hits := {}
var _wake: Array[Dictionary] = []
var _mesh := ImmediateMesh.new()
var _surface := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _count := 0

func _init():
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface.mesh = _mesh
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)

# Allocate the material layout while still hidden behind the title. This
# off-map sample is cleared on the first real presentation, with no hit event.
func prepare_surface():
	if _count or _surface.visible:return
	var origin:=Vector3(0,-512,0)
	_shard(origin,origin+Vector3.RIGHT,0.01,INK)
	_mesh.surface_end()
	_count=0

func reset():
	_hits.clear()
	_wake.clear()
	_mesh.clear_surfaces()
	_surface.hide()

func hits() -> Dictionary:
	return _hits

func _point(body: Dictionary) -> Vector3:
	return Vector3(body.x,body.y,body.z) / 256.0

func _find(state: Dictionary, id: String) -> Dictionary:
	if id == state.player.id:
		return state.player
	for enemy in state.pulse.enemies:
		if enemy.id == id:
			return enemy
	return {}

func consume(before: Dictionary, state: Dictionary, events: Array):
	if state.player.dodgeTicks and state.tick > before.tick and (_wake.is_empty() or state.tick > _wake.back().tick):
		_wake.append({"tick":state.tick,"from":_point(before.player),"to":_point(state.player)})
		if _wake.size() > 14:
			_wake.pop_front()
	for id in _hits.keys():
		if state.tick - _hits[id].tick >= 30:
			_hits.erase(id)
	var first_hits := {}
	for event in events:
		if event.eventType == "defeated" and _hits.has(event.secondaryId):
			_hits[event.secondaryId].down = true
		if event.eventType != "damage":
			continue
		var id: String = event.secondaryId
		var body := _find(state,id)
		if not body:
			body = _find(before,id)
		if not body:
			continue
		var at := _point(body)
		var direction := Vector3.ZERO
		if id != state.player.id:
			direction = _incoming(before,state,event.payload,at,first_hits)
		_hits[id] = {"tick":event.tick,"at":at,"down":false,
			"color":CORAL if id == state.player.id else (GOLD if event.payload.get("sync") else MINT),
			"direction":direction.normalized()}

# Use the recorded bounce point, first hit of a split shot or incoming
# projectile velocity. Only a shot arriving on launch uses the player pose.
func _incoming(before: Dictionary, state: Dictionary, data: Dictionary, at: Vector3, first_hits: Dictionary) -> Vector3:
	var origin := _point(state.player)
	if data.has("originX"):
		origin = Vector3(data.originX,0,data.originZ)/256.0
	elif data.get("secondary",false):
		origin = first_hits.get(data.id,at)
	elif data.has("id"):
		first_hits[data.id] = at
		for shot in before.pulse.projectiles:
			if shot.id == data.id:
				return Vector3(shot.vx,0,shot.vz)
	return Vector3(at.x-origin.x,0,at.z-origin.z)

func present(state: Dictionary, actors: Dictionary, reduced_motion: bool, reduced_flashes: bool):
	for id in actors:
		# The composition root owns position and yaw. Replace only the two lean axes.
		var model: Node3D = actors[id]
		var pose := Vector3(0,model.rotation.y,0)
		if not reduced_motion and _hits.has(id):
			var age: int = state.tick - _hits[id].tick
			var lean: Vector3 = _hits[id].direction.rotated(Vector3.UP,-pose.y)
			lean *= 0.14 * pow(maxf(0,1.0-age/15.0),2) * cos(age*0.31)
			pose.x = lean.z
			pose.z = -lean.x
		model.rotation = pose

	_mesh.clear_surfaces()
	_count = 0
	_dodge(state,reduced_motion,reduced_flashes)
	for hit in _hits.values():
		_burst(hit,state.tick-hit.tick,reduced_motion,reduced_flashes)
	if _count:
		_mesh.surface_end()
	_surface.visible = _count > 0

# One depth-tested batch of enamel splinters. Dark facets give a silhouette
# against sunlit stone without requiring additive bloom or screen overlays.
func _shard(a: Vector3, b: Vector3, width: float, color: Color):
	if _count >= 256 or a.is_equal_approx(b):
		return
	if not _count:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_paint)
	_count += 1
	var axis := (b-a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y)<0.9 else Vector3.RIGHT).normalized()*width
	var normal := side.cross(axis)
	var mid := a.lerp(b,0.42)
	var corners := [mid+side,mid+normal,mid-side,mid-normal]
	for i in 4:
		_mesh.surface_set_color(color if i < 2 else INK)
		for tip in [a,b]:
			_mesh.surface_add_vertex(tip)
			_mesh.surface_add_vertex(corners[i])
			_mesh.surface_add_vertex(corners[(i+1)%4])

func _burst(hit: Dictionary, age: int, still: bool, dim: bool):
	var t := age / (30.0 if hit.down else 16.0)
	if t >= 1:
		return
	var center: Vector3 = hit.at
	var color: Color = GOLD if hit.down else hit.color
	if dim:
		color = color.lerp(INK,0.4)
	if still or hit.down:
		# A grounded cross remains as the last pieces fall.
		var axis := Vector3(0.42,0,0.42) if hit.down else Vector3(0.82,0,0)
		for i in 4:
			var foot := center+Vector3.UP*0.14
			_shard(foot+axis*(0.08 if hit.down else 0.78),foot+axis*1.36,0.105,color)
			axis = axis.rotated(Vector3.UP,PI/2)
	if still:
		return
	var count := 10 if hit.down else 6
	for i in count:
		var angle := TAU*i/count + 0.28
		var ray := Vector3(cos(angle),0,sin(angle))
		var reach := (0.55 if hit.down else 0.7) + t*(1.0-0.08*(i%3))
		if dim:
			reach *= 0.74
		var lift := 1.02 + t*(1.2+0.32*(i%3)) - t*t*3.2
		var base := center + ray*reach + Vector3.UP*maxf(lift,0.1)
		var span := (1-t) * (0.32 if dim else 0.58)
		var tip := base + (ray + Vector3.UP*(0.5-t))*span
		_shard(base,tip,span*0.21,color if i%3 else INK)

func _dodge(state: Dictionary, still: bool, dim: bool):
	var tint := Color("399890") if dim else MINT
	if state.player.dodgeTicks:
		# Paired fins remain readable even when cornered.
		for sign_x in [-1,1]:
			var p := _point(state.player)+Vector3(0.48*sign_x,0.25,0)
			_shard(p,p+Vector3(0.15*sign_x,0.58,0),0.11,tint)
	if still:
		return
	for segment in _wake:
		var age: int = state.tick - segment.tick
		if age >= 14:
			continue
		var strength := 1.0-age/14.0
		var delta: Vector3 = segment.to-segment.from
		var side := delta.cross(Vector3.UP).normalized()
		for sign_x in [-1,1]:
			var offset: Vector3 = side*(0.34*sign_x) + Vector3.UP*(0.14+0.27*strength)
			_shard(segment.from+offset,segment.to+offset,0.095*strength,INK.lerp(tint,strength))
