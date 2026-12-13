"""Blender background, offline with auto-execution disabled. Opens only, never saves."""
from collections import Counter
from pathlib import Path
import json
import sys
import bpy

src, runtime = (Path(p).resolve(strict=True) for p in sys.argv[sys.argv.index("--") + 1:])
files = sorted((src/"sources/art").glob("*.blend")) + sorted((runtime/"art").rglob("*.blend"))
if len(files) != 13 or bpy.context.preferences.filepaths.use_scripts_auto_execute:
    raise ValueError("Need 13 known masters with script auto-execution disabled")
print("Blender", bpy.app.version_string, bpy.app.build_hash.decode())
for path in files:
    bpy.ops.wm.open_mainfile(filepath=str(path), load_ui=False, use_scripts=False)
    sc = bpy.context.scene
    counts = Counter(obj.type for obj in sc.objects)
    info = dict(sorted(counts.items()))
    info.update(materials=len(bpy.data.materials), linked=len(bpy.data.libraries),
                packed=sum(bool(i.packed_file) for i in bpy.data.images),
                external=sum(i.source=="FILE" and not i.packed_file for i in bpy.data.images))
    if "Signal-" in path.name:
        info["frames"] = [sc.frame_start, sc.frame_end]
        info["markers"] = len(sc.timeline_markers)
        info["bones"] = sum(len(a.bones) for a in bpy.data.armatures)
        if "Districts" in path.name:
            info["guides"] = {c.name:list(o["world_size"]) for c in sc.collection.children
                              for o in c.objects if "world_size" in o}
            solids = json.loads((src/"game/sim/profile.gd").read_text("utf8").split(
                "const ARENA = ")[1])["permanentSolids"]
            expected = {s["id"].replace("-", "_"): [2 * s["halfSize"][k] for k in "xy"]
                        for s in solids}
            if expected != info["guides"]:
                raise ValueError("Unexpected footprint guides")
        else:
            # Saved frame, visible evaluated mesh vertices. No renderer or image generation.
            graph = bpy.context.evaluated_depsgraph_get()
            points = [o.matrix_world @ v.co for src_obj in sc.objects
                      if src_obj.type=="MESH" and src_obj.visible_get() and not src_obj.hide_render
                      for o in [src_obj.evaluated_get(graph)] for v in o.data.vertices]
            info["frame"] = sc.frame_current
            info["mesh_bounds_BU"] = [[round(f(p[i] for p in points),5)
                                       for i in range(3)] for f in (min,max)]
    print(path.name, json.dumps(info, sort_keys=True, separators=(",",":")))
