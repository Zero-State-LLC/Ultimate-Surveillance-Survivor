"""Offline Creator SDK example for Blender 5.3. Run in an isolated background job.

blender --background --factory-startup --disable-autoexec --offline-mode \
    --python-exit-code 1 --python harbor_cap.py -- sample OUTPUT
Replace 'sample OUTPUT' with 'export MY.blend OUTPUT' to cook a local edit.
OUTPUT must be a new directory. No external art, textures or add-ons are required.
"""

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix


def original_cap():
    """Chamfered harbour cap, rain gutter, dropped visor and central brass fin."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    vertices = []
    faces = []
    # Coordinates are courier head-local millimetres, Y up, -Z towards the face.
    ring = [(-0.64, -1), (0.64, -1), (1, -0.58), (1, 0.58),
            (0.64, 1), (-0.64, 1), (-1, 0.58), (-1, -0.58)]

    def shell(levels):
        start = len(vertices)
        for half_x, y, half_z, shift_z, tilt in levels:
            for x, z in ring:
                # Blender uses Z up. Its +Y points towards the face.
                vertices.append((x * half_x / 1000, -(z * half_z + shift_z) / 1000,
                                 (y + z * tilt) / 1000))
        faces.append(tuple(range(start, start + 8)))
        for j in range(start, len(vertices) - 8, 8):
            for i in range(8):
                a, b = j + i, j + (i + 1) % 8
                faces.append((a, b, b + 8, a + 8))
        faces.append(tuple(range(len(vertices) - 8, len(vertices))))

    shell([(159, 244, 152, 13, -12), (169, 274, 161, 11, -9),
           (139, 317, 144, 14, -4), (96, 345, 98, 25, 2)])
    shell([(153, 247, 80, -153, 16), (164, 260, 87, -156, 18)])
    shell([(13, 314, 105, 20, 4), (5, 373, 32, 54, 4)])
    mesh = bpy.data.meshes.new("Rain brim")
    mesh.from_pydata(vertices, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    cap = bpy.data.objects.new("Breakwater cap", mesh)
    bpy.context.collection.objects.link(cap)
    bpy.context.view_layer.objects.active = cap
    cap.select_set(True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    paint = bpy.data.materials.new("Brass (Studio uses selected trim)")
    paint.diffuse_color = (0.76, 0.44, 0.08, 1)
    mesh.materials.append(paint)
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_location = (0, 0, 0.29)
            area.spaces.active.region_3d.view_distance = 0.85
    return cap


def measure(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    if obj.matrix_world != Matrix.Identity(4) or obj.parent or obj.modifiers or mesh.shape_keys or obj.animation_data:
        raise ValueError("Apply transforms and modifiers. Keep one rigid mesh with no parents or animation.")
    if not (1 <= len(mesh.loop_triangles) <= 128 and 3 <= len(mesh.vertices) <= 384):
        raise ValueError("Use up to 128 triangles and 384 vertices.")
    if any(t.area < 0.0000005 for t in mesh.loop_triangles):
        raise ValueError("Remove degenerate faces.")
    def quantize(c):
        return int(math.copysign(math.floor(abs(c * 1000) + 0.5), c))

    xyz = [tuple(quantize(c) for c in v.co) for v in mesh.vertices]
    triangles = []
    for tri in mesh.loop_triangles:
        pts = tuple(xyz[i] for i in tri.vertices)
        # A cyclic shift preserves winding. Reversing a triangle must fail.
        triangles.append(min(pts[i:] + pts[:i] for i in range(3)))
    return {"vertices": len(xyz), "triangles": len(triangles),
            "points_mm": sorted(xyz), "faces_mm": sorted(triangles)}


def single_object():
    objects = list(bpy.context.scene.objects)
    if len(objects) != 1 or objects[0].type != 'MESH' or objects[0].library:
        raise ValueError("Keep one local mesh object in the scene.")
    return objects[0]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    if not bpy.app.background or bpy.app.autoexec_fail or bpy.context.preferences.filepaths.use_scripts_auto_execute:
        raise RuntimeError("Run with --background --factory-startup --disable-autoexec.")
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("sample", "export"))
    parser.add_argument("source", nargs="?", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    native = out / "Breakwater.blend"
    binary = out / "Breakwater.glb"
    if args.mode == "sample":
        expected = measure(original_cap())
        bpy.context.preferences.filepaths.file_preview_type = 'NONE'
        bpy.ops.wm.save_as_mainfile(filepath=str(native), check_existing=True)
    else:
        if not args.source or not args.source.is_file() or args.source.suffix.lower() != ".blend":
            parser.error("export needs a local .blend followed by a new output folder")
        native = args.source.resolve()
        expected = None
    bpy.ops.wm.open_mainfile(filepath=str(native), load_ui=False, use_scripts=False)
    obj = single_object()
    observed = measure(obj)
    if expected is not None and observed != expected:
        raise ValueError("Editing checkpoint failed to reopen faithfully.")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=str(binary), export_format='GLB', use_selection=True, export_yup=True,
        export_animations=False, export_skins=False, export_morph=False,
        export_materials='NONE', export_texcoords=False, export_normals=False,
        export_vertex_color='NONE', export_extras=False,
    )
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(binary))
    imported = measure(single_object())
    if imported != observed:
        raise ValueError("GLB reimport changed geometry.")
    manifest = {"version": bpy.app.version_string, "blender_build": bpy.app.build_hash.decode(),
                "native_sha256": digest(native),
                "glb_sha256": digest(binary), "helper_sha256": digest(Path(__file__)),
                "vertices": observed["vertices"], "triangles": observed["triangles"],
                "mode": args.mode, "roundtrip": "matched integer millimetre positions and oriented triangles"}
    print(json.dumps(manifest, sort_keys=True))
    (out / "roundtrip.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
