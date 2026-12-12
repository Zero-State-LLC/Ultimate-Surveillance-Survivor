"""Validate externally observable output from a single native run."""
import csv
import json
import struct
import sys
from pathlib import Path

VERSION = "4.7.2.stable.official.ed1daf0bf"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check(folder, method, preset, source=False):
    meta = json.loads((folder / "run.json").read_text())
    driver = "opengl3" if method == "gl_compatibility" else "vulkan"
    dimensions = [1920, 1080] if preset == "performance" else [2560, 1440]
    require(meta["version"] == VERSION and meta["source"] == source
            and meta["hash"] == "ed1daf0bf001b61586d9930840f2f1394092c079", "unexpected build")
    require(meta["method"] == method and meta["driver"] == driver, "renderer fallback")
    require(meta["preset"] == preset and meta["size"] == dimensions, "wrong profile")
    require(meta["scale"] == 1 and not meta["vsync"] and not meta["cap"], "scaling or cap")
    data = (folder / "frame.png").read_bytes()
    require(data[:8] == b"\x89PNG\r\n\x1a\n" and list(struct.unpack(">II", data[16:24])) == dimensions,
            "malformed or rescaled capture")
    require(meta.get("primitives", 0) > 0 and meta.get("draws", 0) > 0, "empty scene")
    require(meta["ssao"] == (preset == "high") and meta["msaa"] == int(preset == "high"),
            "quality settings did not apply")
    with (folder / "warm.csv").open(newline="") as fh:
        warm = list(csv.DictReader(fh))
    require(len(warm) == 360 and int(warm[0]["frame"]) == -360, "incomplete preheat")
    with (folder / "frames.csv").open(newline="") as fh:
        rows = list(csv.DictReader(fh))
    require(len(rows) == 2160, "incomplete sweep")
    first = int(warm[0]["drawn"]) + 360
    for index, row in enumerate(warm + rows, start=-360):
        require(int(row["drawn"]) == first + index and int(row["frame"]) == index,
                "nonconsecutive draws")
        require(int(row["us"]) > 0, "missing frame interval")
        if index >= 0:
            require(int(row["draws"]) > 0 and int(row["primitives"]) > 0, "missing draw")
    return meta, rows


if __name__ == "__main__":
    print(check(Path(sys.argv[1]), sys.argv[2], sys.argv[3], "--source" in sys.argv)[0])
