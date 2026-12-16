"""Build the corridor cast from recipes. Deterministic: no files are read except these scripts.

    blender --background --factory-startup --python art/blender/build_cast.py -- --out <dir> [--preview] [--blend]

Writes courier.glb, hostiles.glb and cast-report.json. --preview also renders neutral-light
turnarounds and animation contact sheets as PNG. --blend saves the .blend sources beside them.
"""
import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import castlib  # noqa: E402
import courier  # noqa: E402

try:
    import hostiles  # noqa: E402
except ImportError:
    hostiles = None


def export(path, animations):
    options = dict(filepath=path, export_format="GLB", use_selection=False, export_apply=False,
                   export_yup=True, export_animations=animations, export_skins=True,
                   export_materials="EXPORT", export_cameras=False, export_lights=False)
    if animations:
        options.update(export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                       export_frame_range=False, export_optimize_animation_size=False)
    for key, value in (("export_vertex_color", "ACTIVE"), ("export_all_vertex_colors", False),
                       ("export_active_vertex_color_when_no_material", True)):
        try:
            bpy.ops.export_scene.gltf.get_rna_type().properties[key]
            options[key] = value
        except KeyError:
            pass
    bpy.ops.export_scene.gltf(**options)


def studio(scene, target, distance, height):
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 640, 640
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("Neutral")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.18, 0.18, 0.18, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    scene.world = world
    sun = bpy.data.objects.new("Key", bpy.data.lights.new("Key", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(35))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 70

    def aim(angle, elevation=0.35):
        centre = Vector(target)
        offset = Vector((math.sin(angle) * math.cos(elevation), -math.cos(angle) * math.cos(elevation), math.sin(elevation))) * distance
        cam.location = centre + offset
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    return aim


def render(scene, path):
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True)
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--blend", action="store_true")
    a = parser.parse_args(argv)
    out = os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)
    report = {"blender": bpy.app.version_string}

    scene = castlib.reset_scene(courier.FPS)
    arm, body, info = courier.build(scene.collection)
    info["mesh"] = castlib.stats([body])
    report["courier"] = info
    export(os.path.join(out, "courier.glb"), True)
    if a.blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "courier.blend"))
    if a.preview:
        aim = studio(scene, (0, 0, 0.9), 5.2, 0.9)
        for label, angle in (("front", math.pi), ("side", math.pi / 2), ("back", 0.0), ("quarter", math.pi * 0.78)):
            aim(angle)
            render(scene, os.path.join(out, "preview", f"courier-rest-{label}.png"))
        for clip, frames in (("run", (0, 4, 8, 11, 15, 19, 23, 26)), ("idle", (0, 60)), ("dodge", (12,)),
                             ("hurt", (9,)), ("fire", (5,)), ("defeat", (30, 66)), ("complete", (30, 60))):
            arm.animation_data.action = bpy.data.actions[clip]
            for track in arm.animation_data.nla_tracks:
                track.mute = True
            for frame in frames:
                scene.frame_set(frame)
                aim(math.pi / 2, 0.12)
                render(scene, os.path.join(out, "preview", f"courier-{clip}-{frame:02d}.png"))
            arm.animation_data.action = None

    if hostiles is not None:
        scene = castlib.reset_scene(60)
        roots = hostiles.build(scene.collection)
        report["hostiles"] = {name: castlib.stats([root] + list(root.children_recursive)) for name, root in roots.items()}
        export(os.path.join(out, "hostiles.glb"), False)
        if a.blend:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "hostiles.blend"))
        if a.preview:
            for name, root in roots.items():
                for other in roots.values():
                    hidden = other is not root
                    for obj in [other] + list(other.children_recursive):
                        obj.hide_render = hidden
                size = hostiles.HEIGHT.get(name, 1.6)
                aim = studio(scene, (root.location.x, root.location.y, size * 0.5), size * 3.4, size * 0.5)
                for label, angle in (("quarter", math.pi * 0.78), ("side", math.pi / 2), ("top", math.pi * 0.78)):
                    aim(angle, 1.05 if label == "top" else 0.3)
                    render(scene, os.path.join(out, "preview", f"{name}-{label}.png"))
                for obj in list(scene.collection.objects):
                    if obj.name in ("Key", "Cam") or obj.name.startswith(("Key.", "Cam.")):
                        bpy.data.objects.remove(obj)

    for name in ("courier.glb", "hostiles.glb"):
        path = os.path.join(out, name)
        if os.path.exists(path):
            report.setdefault("files", {})[name] = os.path.getsize(path)
    with open(os.path.join(out, "cast-report.json"), "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=2, sort_keys=True)
        handle.write("\n")
    print("PASS build_cast", json.dumps(report.get("files", {})))


if __name__ == "__main__":
    main()
