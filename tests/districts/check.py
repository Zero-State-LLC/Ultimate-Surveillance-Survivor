"""Verify a pair of Windows district studies against the fixed candidate 001 fixture."""
import csv
from hashlib import sha256
import json
import math
from pathlib import Path
import struct
import sys

DISTRICTS = (
    ("Residential Wedge", -73, 0, -13),
    ("Transit Cut", -54, 2, 50),
    ("Civic Plaza", -9, 2, -11),
    ("Service Seam", 10, 4, 52),
    ("Grid Junction", 53, 4, -11),
    ("Authority Court", 137, 4, -13),
    ("Phoenix Steps", 202, 2, -14),
)
RECIPE = "9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def summarize(samples, key):
    values = sorted(float(r[key]) for r in samples)
    require(all(math.isfinite(v) and v >= 0 for v in values), f"invalid counter {key}")
    return {f"p{p}": values[math.ceil(len(values) * p / 100) - 1] for p in [50, 95, 99, 100]}


def check(folder, preset, dimensions):
    manifest = json.loads((folder / "study.json").read_text(encoding="utf-8"))
    require(manifest["quality"] == preset and manifest["release"] is True, "require native release")
    require(manifest["renderer"] == "forward_plus" and manifest["driver"] == "vulkan", "renderer")
    require(manifest["recipe"] == RECIPE and manifest["seed"] == "20261212", "wrong map")
    require(len(manifest["shots"]) == 7, "missing district")
    pngs, density = {}, []
    for i, (name, x, y, z) in enumerate(DISTRICTS):
        shot = manifest["shots"][i]
        expected = {"surface": str(i + 21), "x": x * 256, "y": y * 256, "z": z * 256}
        require(shot["pose"] == expected and shot["district"] == name, "mismatched pose")
        require(shot["gates"] == ["open", "daemon", "moderate"][:1 + max(i - 4, 0)], "gate")
        require(0 < shot["chunks"] <= 6 and shot["instances"] > 0, "empty scenery")
        density.append(shot["instances"])
        file_name = f"{i+1:02d}.png"
        require(shot["name"] == file_name, "wrong file")
        path = folder / file_name
        with path.open("rb") as fh:
            header = fh.read(24)
        require(header[:16] == bytes.fromhex("89504e470d0a1a0a0000000d49484452"), "PNG header")
        require(struct.unpack(">II", header[16:]) == dimensions, "wrong dimensions")
        pngs[file_name] = digest(path)
    require(len(set(pngs.values())) == 7, "duplicate screenshot")
    with (folder / "frames.csv").open(encoding="utf-8", newline="") as file:
        rows = list(csv.DictReader(file))
    require([(int(r["site"]), int(r["frame"])) for r in rows] ==
            [(site, f) for site in range(1, 8) for f in range(-24, 48)], "missing or reordered samples")
    for a, b in zip(rows, rows[1:]):
        delta = int(b["drawn"]) - int(a["drawn"])
        require(delta >= 1 and (a["site"] != b["site"] or delta == 1), "draw gap")
    samples = [r for r in rows if int(r["frame"]) >= 0]
    require(all(int(r[k]) > 0 for r in samples for k in ["wall_us", "draws", "primitives", "video_bytes"]),
            "missing intervals or rendering")
    return {
        "png_sha256": pngs, "density": density, "sample_count": len(samples),
        "counters": {k: summarize(samples, k) for k in [
            "wall_us", "gpu_ms", "render_cpu_ms", "draws", "primitives", "video_bytes", "engine_static_bytes"]},
        "frames_sha256": digest(folder / "frames.csv"), "study_sha256": digest(folder / "study.json"),
    }


def inspect_pair(high, performance):
    first = check(high, "high", (2560, 1440))
    second = check(performance, "performance", (1920, 1080))
    require(all(a > b for a, b in zip(first["density"], second["density"])), "trim LOD unchanged")
    return {"high": first, "performance": second}


if __name__ == "__main__":
    print(json.dumps(inspect_pair(Path(sys.argv[1]), Path(sys.argv[2])), indent=2))
