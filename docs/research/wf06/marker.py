"""Original Ultimate route marker. No scene, texture, font or add-on inputs."""
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
target = Path.cwd() / "marker.glb"
if target.exists():
    raise FileExistsError(target)


def finish(name, color, metal, rough):
    m = bpy.data.materials.new(name)
    p = m.node_tree.nodes.get("Principled BSDF").inputs
    p["Base Color"].default_value = (*color, 1)
    p["Metallic"].default_value = metal
    p["Roughness"].default_value = rough
    return m


iron = finish("HarborIron", (.021, .058, .074), .55, .37)
trim = finish("Porcelain", (.63, .71, .65), .04, .48)
inlay = finish("Apricot", (1, .27, .02), .13, .32)


def prism(name, verts, delta, material):
    n = len(verts)
    faces = [list(reversed(range(n))), list(range(n, 2*n))]
    for i in range(n):
        j = (i+1) % n
        faces.append([i,j,j+n,i+n])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts + [tuple(a+b for a,b in zip(v, delta)) for v in verts], [], faces)
    mesh.materials.append(material)
    mesh.update()
    scene.collection.objects.link(bpy.data.objects.new(name, mesh))


def casting(name, x, y, z, height, cut, material):
    a, b = x-cut, y-cut
    footprint = [(-a,-y), (a,-y), (x,-b), (x,b), (a,y), (-a,y), (-x,b), (-x,-b)]
    prism(name, [(u,v,z) for u,v in footprint], (0,0,height), material)


casting("Foot", .18, .125, 0, .1, .04, iron)
casting("Post", .105, .068, .1, .72, .02, iron)
casting("Band", .116, .075, .82, .065, .02, trim)
casting("Head", .167, .085, .885, .365, .026, iron)
arrow = [(-.1,.946), (.088,1.07), (-.1,1.194), (-.1,1.123), (-.019,1.07), (-.1,1.017)]
prism("East", [(x,-.085,z) for x,z in arrow], (0,-.012,0), inlay)
result = bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_yup=True,
                                   export_animations=False, export_cameras=False, export_lights=False)
assert result == {"FINISHED"}
