"""Check the exported WF-05 corridor shot and sample receipts. No visual score."""
import argparse
import csv
import hashlib
import json
import math
from pathlib import Path
import struct

SHOTS = {
    0: "frame", 120: "approach", 121: "warning", 124: "before", 125: "contact",
    181: "inside", 182: "clear", 2563: "choice-1", 5505: "choice-2",
    6857: "pre-hit", 6858: "hit", 16397: "success",
}
CHECKPOINTS = {
    2563: "94d2e4e484a30f9e74b9cfb0e9c3fded12fb8994c768b8ec2eb01edef920d29f",
    5505: "982da3facd06aa0f08adc7c3843615b5adc664ec7847e76a718acfd7ee355ff4",
    16397: "c86cea61745c52b1923b816591601af3a2276da512cdd8e0a600e41bd1d6e1ac",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def samples(rows):
    require(len(rows) == 360, "sample length")
    first_draw = int(rows[0]["drawn"])
    elapsed = []
    for index, row in enumerate(rows):
        frame = index - 60
        require(int(row["frame"]) == frame and int(row["drawn"]) == first_draw + index, "draw gap")
        require(int(row["tick"]) == max(frame + 1, 0), "unexpected playback schedule")
        if frame >= 0:
            for key in ("wall_us", "gpu_ms", "render_cpu_ms", "draws", "primitives"):
                value = float(row[key])
                require(math.isfinite(value) and value > 0, f"invalid {key} at {frame}")
            elapsed.append(int(row["wall_us"]) / 1000)
    elapsed.sort()
    return {f"p{q}": elapsed[math.ceil(q * len(elapsed) / 100) - 1] for q in (50, 95, 99, 100)}


def check(folder, high):
    run = json.loads((folder / "run.json").read_text("utf-8"))
    expected = {
        "source": False, "renderer": "forward_plus", "driver": "vulkan",
        "engine": "ed1daf0bf001b61586d9930840f2f1394092c079",
        "oracle": "d8e6b8f691f46cf0929ac3cb2da2015e081c5ee88b8ed1cc3c8a74b456bedf4c",
        "tape": "8449c81e8795f60525c7701eee48e59d29a169ec1d0962dbe5bd99b40b97068f",
        "seed": "-8287381782512239048", "loadout": "civicPulse",
        "preview": [160, 90], "unfocusable": True, "ssao": high, "msaa": int(high),
        "fov": 43, "vsync": 0, "scale": 1, "viewport": [2560, 1440] if high else [1920, 1080],
    }
    for key, value in expected.items():
        require(run[key] == value, f"unexpected {key} {run[key]!r}")
    require([s["tick"] for s in run["shots"]] == list(SHOTS), "missing or unexpected shot")
    frames = {s["tick"]: s for s in run["shots"]}
    require(frames[0]["eye"] == [15, 25, 8] and frames[0]["pos"] == [160, 192], "spawn")
    require("telegraphStarted" in frames[121]["events"], "warning")
    for tick, contacts, exposure in ((124, [], 0), (125, [3], 2), (181, [3], 134), (182, [], 134)):
        require((frames[tick]["contacts"], frames[tick]["exposure"]) == (contacts, exposure), f"contact {tick}")
    require(frames[6857]["hp"] == 150 and frames[6858]["hp"] == 145, "damage")
    require("playerDamaged" in frames[6858]["events"] and "runSucceeded" in frames[16397]["events"], "events")
    for tick, digest in CHECKPOINTS.items():
        require(frames[tick]["state"] == digest, f"checkpoint {tick}")
        require(frames[tick]["status"] == ("success" if tick == 16397 else "choice"), f"status {tick}")
    hashes = {}
    for tick, stem in SHOTS.items():
        name = stem + ".png"
        require(frames[tick]["image"] == name, f"filename {tick}")
        image = (folder / name).read_bytes()
        require(image.startswith(bytes.fromhex("89504e470d0a1a0a0000000d49484452")), f"PNG header {name}")
        require(list(struct.unpack(">II", image[16:24])) == expected["viewport"], f"dimensions {name}")
        require(image.endswith(bytes.fromhex("0000000049454e44ae426082")), f"truncated PNG {name}")
        hashes[name] = hashlib.sha256(image).hexdigest()
    require(len(set(hashes.values())) == len(SHOTS), "repeated image")
    with (folder / "frames.csv").open(encoding="utf-8", newline="") as source:
        timing = samples(list(csv.DictReader(source)))
    print(json.dumps({"adapter": run["adapter"], "interval_ms": timing, "sha256": hashes}, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("preset", choices=("high", "performance"))
    args = parser.parse_args()
    check(args.folder, args.preset == "high")
