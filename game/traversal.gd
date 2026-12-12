extends RefCounted
## A 001 recipe contains disjoint pads connected by straight, bidirectional ramps.
## Dilate exposed edges by the admitted square footprint. Leave landings seamless.
const Geometry := preload("res://world_geometry.gd")
const R := Geometry.R

class Barrier:
	var x0: int
	var z0: int
	var x1: int
	var z1: int
	var id: int

var _walls: Array[Barrier] = []
var _floors: Array = []


func _wall(id: String, x0: int, z0: int, x1: int, z1: int):
	var wall := Barrier.new()
	wall.id = int(id)
	wall.x0 = x0 - R
	wall.x1 = x1 + R
	wall.z0 = z0 - R
	wall.z1 = z1 + R
	_walls.append(wall)


func _init(recipe: Dictionary, gates: Array):
	_floors = recipe.surfaces.duplicate()
	for solid in recipe.solids:
		if (solid.coverMask & 1) and solid.until not in gates:
			_wall(solid.id, solid.x0, solid.z0, solid.x1, solid.z1)
	var openings := {}
	for link in recipe.links:
		if link.gate not in gates:
			continue
		_floors.append(link)
		if link.a[0] != link.b[0]:
			openings[link.from + "east"] = link
			openings[link.to + "west"] = link
			for z in [link.z0, link.z1]:
				_wall(link.id, link.x0, z, link.x1, z)
		else:
			openings[link.from + "south"] = link
			openings[link.to + "north"] = link
			for x in [link.x0, link.x1]:
				_wall(link.id, x, link.z0, x, link.z1)
	for s in recipe.surfaces:
		for side in ["east", "west"]:
			var x: int = s.x1 if side == "east" else s.x0
			var aperture: Dictionary = openings.get(s.id + side, {})
			if aperture.is_empty():
				_wall(s.id, x, s.z0, x, s.z1)
			else:
				_wall(s.id, x, s.z0, x, aperture.z0)
				_wall(s.id, x, aperture.z1, x, s.z1)
		for side in ["north", "south"]:
			var z: int = s.z1 if side == "south" else s.z0
			var aperture: Dictionary = openings.get(s.id + side, {})
			if aperture.is_empty():
				_wall(s.id, s.x0, z, s.x1, z)
			else:
				_wall(s.id, s.x0, z, aperture.x0, z)
				_wall(s.id, aperture.x1, z, s.x1, z)


# Open rectangle interiors block. Tangent travel and exact corner grazes are legal.
# Entry is the later near plane. Reject it at or beyond the opposite far plane.
func _first(x: int, z: int, dx: int, dz: int) -> Dictionary:
	var lo_x := mini(x, x + dx)
	var hi_x := maxi(x, x + dx)
	var lo_z := mini(z, z + dz)
	var hi_z := maxi(z, z + dz)
	var ax := absi(dx)
	var az := absi(dz)
	var best := {}
	for box in _walls:
		if lo_x >= box.x1 or hi_x <= box.x0 or lo_z >= box.z1 or hi_z <= box.z0:
			continue
		var nx := box.x0 - x if dx > 0 else x - box.x1
		var nz := box.z0 - z if dz > 0 else z - box.z1
		var block_x := not dz or (dx != 0 and nx * az >= nz * ax)
		var n := nx if block_x else nz
		var d := ax if block_x else az
		if block_x:
			if dz and n * az >= (nz + box.z1 - box.z0) * d:
				continue
		elif dx and n * ax >= (nx + box.x1 - box.x0) * d:
			continue
		if not best.is_empty():
			var diff: int = n * best.d - best.n * d
			if diff > 0 or (diff == 0 and box.id >= best.id):
				continue
		best = {"id":box.id, "n":n, "d":d, "blockX":block_x}
	return best


# At most two independent normals in XZ. Quantize the contact toward the
# starting point, then sweep the remaining tangent to slide along the face.
@warning_ignore("integer_division")
func sweep(p: Dictionary, dx: int, dz: int) -> Array:
	var contacts := []
	for pass_index in 2:
		if dx == 0 and dz == 0:
			break
		var hit := _first(p.x, p.z, dx, dz)
		if hit.is_empty():
			p.x += dx
			p.z += dz
			break
		var x: int = dx * hit.n / hit.d
		var z: int = dz * hit.n / hit.d
		p.x += x
		p.z += z
		contacts.append({"id":str(hit.id), "x":p.x, "z":p.z})
		if hit.blockX:
			p.carryX = 0
			dx = 0
			dz -= z
		else:
			p.carryZ = 0
			dz = 0
			dx -= x
	_ground(p)
	return contacts


@warning_ignore("integer_division")
func _ground(p: Dictionary):
	# Numeric ID order gives the level pad priority at a shared endpoint.
	for s in _floors:
		if p.x < s.x0 or p.x > s.x1 or p.z < s.z0 or p.z > s.z1:
			continue
		p.surface = s.id
		if s.has("y"):
			p.y = s.y
		else:
			var along_x: bool = s.a[0] != s.b[0]
			var run: int = s.x1 - s.x0 if along_x else s.z1 - s.z0
			var u: int = p.x - s.x0 if along_x else p.z - s.z0
			var h: int = s.a[1] * (run - u) + s.b[1] * u
			p.y = signi(h) * ((absi(h) + (run >> 1)) / run)
		return
	push_error("U-04 lost ground registration")
