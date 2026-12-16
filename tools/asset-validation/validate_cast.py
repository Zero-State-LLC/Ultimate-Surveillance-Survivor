"""Validate the cast GLBs against the art budgets and the recorded build. Standard library only.

python -B tools/asset-validation/validate_cast.py            check lab/corridor against art/exports
python -B tools/asset-validation/validate_cast.py --stamp    rewrite art/exports/cast-manifest.json
"""
import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "lab/corridor"
MANIFEST = ROOT / "art/exports/cast-manifest.json"
RECIPES = ("art/blender/build_cast.py", "art/blender/castlib.py", "art/blender/courier.py",
           "art/blender/hostiles.py")
# docs/art/ASSET_BUDGETS.md is the readable copy of these numbers.
BUDGET = {"courier_triangles": 2500, "hostile_triangles": 1800, "boss_triangles": 2500,
          "bones": 24, "file_bytes": 1_000_000, "materials": {"matte", "glow"}}
HOSTILES = {"autonomousInformant": (0.9, 1.9), "fogAnalyticsCloud": (1.0, 2.4),
            "cableCarCorrelator": (1.2, 2.6), "sutroSignalWitch": (1.6, 3.4),
            "victorianVendor": (1.2, 2.6), "improperSearchDaemon": (1.6, 3.2),
            "algorithmicModerate": (2.0, 4.2)}
PROPS = ("Camera", "Mast")
CLIPS = {"idle": 3.0, "run": 0.5, "dodge": 0.2, "hurt": 0.3, "fire": 0.25, "defeat": 1.1,
         "complete": 1.0}
BONES = {"hips", "spine", "chest", "head", "upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R",
         "thigh_L", "thigh_R", "shin_L", "shin_R", "foot_L", "foot_R"}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load(path):
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data)
    if magic != b"glTF" or version != 2 or length != len(data):
        raise ValueError(f"{path.name}: not a complete glTF 2.0 binary")
    size, kind = struct.unpack_from("<I4s", data, 12)
    if kind != b"JSON":
        raise ValueError(f"{path.name}: first chunk must be JSON")
    doc = json.loads(data[20:20 + size])
    if any("uri" in item for item in doc.get("buffers", []) + doc.get("images", [])):
        raise ValueError(f"{path.name}: external references are not allowed")
    return doc


def triangles(doc, mesh):
    total = 0
    for prim in doc["meshes"][mesh]["primitives"]:
        if prim.get("mode", 4) != 4 or "indices" not in prim:
            raise ValueError("Only indexed triangle lists are accepted")
        if "COLOR_0" not in prim["attributes"] or "NORMAL" not in prim["attributes"]:
            raise ValueError("Every surface needs normals and vertex colour")
        total += doc["accessors"][prim["indices"]]["count"] // 3
    return total


def subtree(doc, index):
    yield index
    for child in doc["nodes"][index].get("children", []):
        yield from subtree(doc, child)


def bounds(doc, index, offset=(0.0, 0.0, 0.0)):
    node = doc["nodes"][index]
    if "matrix" in node or any(abs(v - 1) > 1e-4 for v in node.get("scale", [1, 1, 1])):
        raise ValueError(f"{node.get('name')}: transforms must be unscaled translation and rotation")
    t = node.get("translation", [0, 0, 0])
    at = tuple(a + b for a, b in zip(offset, t))
    low, high = [], []
    if "mesh" in node:
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            acc = doc["accessors"][prim["attributes"]["POSITION"]]
            low.append(acc["min"][1] + at[1])
            high.append(acc["max"][1] + at[1])
    for child in node.get("children", []):
        a, b = bounds(doc, child, at)
        low.append(a)
        high.append(b)
    return (min(low), max(high)) if low else (at[1], at[1])


def check():
    problems, facts = [], {}
    courier, hostiles = load(GAME / "courier.glb"), load(GAME / "hostiles.glb")
    for name, doc in (("courier.glb", courier), ("hostiles.glb", hostiles)):
        size = (GAME / name).stat().st_size
        used = {m["name"] for m in doc.get("materials", [])}
        if size > BUDGET["file_bytes"]:
            problems.append(f"{name}: {size} bytes over budget")
        if not used <= BUDGET["materials"]:
            problems.append(f"{name}: unexpected materials {sorted(used - BUDGET['materials'])}")
        if doc.get("images") or doc.get("textures"):
            problems.append(f"{name}: textures are not part of this pipeline")
        facts[name] = {"bytes": size, "sha256": sha(GAME / name), "materials": sorted(used)}

    tris = sum(triangles(courier, i) for i in range(len(courier["meshes"])))
    bones = {courier["nodes"][j]["name"] for skin in courier.get("skins", []) for j in skin["joints"]}
    clips = {}
    for anim in courier.get("animations", []):
        ends = [courier["accessors"][s["input"]]["max"][0] for s in anim["samplers"]]
        clips[anim["name"]] = round(max(ends), 4)
    if tris > BUDGET["courier_triangles"]:
        problems.append(f"courier: {tris} triangles over budget")
    if len(courier.get("skins", [])) != 1 or not BONES <= bones or len(bones) > BUDGET["bones"]:
        problems.append(f"courier: skeleton mismatch, missing {sorted(BONES - bones)}")
    for clip, seconds in CLIPS.items():
        if clip not in clips:
            problems.append(f"courier: missing clip {clip}")
        elif abs(clips[clip] - seconds) > 1 / 30:
            problems.append(f"courier: clip {clip} lasts {clips[clip]} s, expected {seconds}")
    facts["courier"] = {"triangles": tris, "bones": len(bones), "clips": clips}

    by_name = {n.get("name"): i for i, n in enumerate(hostiles["nodes"])}
    facts["hostiles"] = {}
    for kind in list(HOSTILES) + list(PROPS):
        if kind not in by_name:
            problems.append(f"hostiles: missing {kind}")
            continue
        parts = list(subtree(hostiles, by_name[kind]))
        count = sum(triangles(hostiles, hostiles["nodes"][i]["mesh"]) for i in parts
                    if "mesh" in hostiles["nodes"][i])
        low, high = bounds(hostiles, by_name[kind])
        names = [hostiles["nodes"][i]["name"] for i in parts[1:]]
        limit = BUDGET["boss_triangles"] if kind == "algorithmicModerate" else BUDGET["hostile_triangles"]
        if count > limit:
            problems.append(f"{kind}: {count} triangles over budget {limit}")
        if any(not n.startswith(kind + "__") for n in names):
            problems.append(f"{kind}: animated parts must be named {kind}__<part>")
        if kind in HOSTILES:
            a, b = HOSTILES[kind]
            if low < -0.06 or not a <= high <= b:
                problems.append(f"{kind}: stands {low:.2f}..{high:.2f} m, expected top in {a}..{b}")
            if len(names) < 2:
                problems.append(f"{kind}: needs at least two independently animated parts")
        facts["hostiles"][kind] = {"triangles": count, "parts": sorted(n.split("__")[1] for n in names),
                                   "height_m": round(high, 3)}
    facts["recipes"] = {name: sha(ROOT / name) for name in RECIPES}
    return problems, facts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stamp", action="store_true")
    a = parser.parse_args()
    problems, facts = check()
    if a.stamp and not problems:
        MANIFEST.write_text(json.dumps(facts, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    elif not problems:
        recorded = json.loads(MANIFEST.read_text(encoding="utf-8"))
        if recorded != json.loads(json.dumps(facts, sort_keys=True)):
            problems.append("cast differs from art/exports/cast-manifest.json; rebuild or --stamp after review")
    for line in problems:
        print("FAIL", line)
    if problems:
        sys.exit(1)
    print("PASS cast", facts["courier"]["triangles"], "courier triangles,",
          sum(v["triangles"] for v in facts["hostiles"].values()), "hostile and prop triangles")


if __name__ == "__main__":
    main()
