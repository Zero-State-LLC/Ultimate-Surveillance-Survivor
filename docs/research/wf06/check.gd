extends SceneTree

# Independent dimensions in Godot metres. The arrow faces +Z and points to +X.
const EXTENTS := {
    "Foot": [Vector3(-.18, 0,-.125), Vector3(.18,.1,.125), "HarborIron"],
    "Post": [Vector3(-.105,.1,-.068), Vector3(.105,.82,.068), "HarborIron"],
    "Band": [Vector3(-.116,.82,-.075), Vector3(.116,.885,.075), "Porcelain"],
    "Head": [Vector3(-.167,.885,-.085), Vector3(.167,1.25,.085), "HarborIron"],
    "East": [Vector3(-.1,.946,.085), Vector3(.088,1.194,.097), "Apricot"]
}

var found := {}
var triangles := 0

func _initialize() -> void:
    var path := ProjectSettings.globalize_path("res://marker.glb")
    var reader := GLTFDocument.new()
    var state := GLTFState.new()
    if reader.append_from_file(path, state) != OK:
        quit(1)
        return
    var scene := reader.generate_scene(state)
    if not scene:
        quit(1)
        return
    var valid := examine(scene, Transform3D.IDENTITY) and found.size() == 5 and triangles == 132
    scene.free()
    print("marker sha256=", FileAccess.get_sha256(path), " meshes=", found.size(),
          " triangles=", triangles, " valid=", valid)
    quit(0 if valid else 1)

func examine(node: Node, base: Transform3D) -> bool:
    if node is Node3D:
        base *= node.transform
    if node is MeshInstance3D:
        var key := str(node.name)
        if not EXTENTS.has(key) or found.has(key) or node.mesh.get_surface_count() != 1:
            return false
        var expected: Array = EXTENTS[key]
        var mat: Material = node.mesh.surface_get_material(0)
        if mat == null or mat.resource_name != expected[2]:
            return false
        var vertices: PackedVector3Array = node.mesh.get_faces()
        if vertices.size() != (60 if key == "East" else 84):
            return false
        var bounds := AABB(base * vertices[0], Vector3.ZERO)
        for v in vertices:
            bounds = bounds.expand(base * v)
        if not bounds.position.is_equal_approx(expected[0]) or not bounds.end.is_equal_approx(expected[1]):
            return false
        found[key] = true
        triangles += vertices.size() / 3
    for child in node.get_children():
        if not examine(child, base):
            return false
    return true
