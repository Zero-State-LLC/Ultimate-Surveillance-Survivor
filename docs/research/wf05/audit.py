"""Offline audit of the archived street experiment. Never grants gameplay acceptance."""
import csv
import hashlib
import json
import math
import struct
import subprocess
import sys
from pathlib import Path

RECEIPT = "1fe560d2d5d5db75aa672812db2991c81ff29daaf0d55c208a71af13218f496b"
MOVIE = "4e10087bacfbe258a3772b830c353486b4ee881528b02034688b3067eea5615e"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def verify(data, expected):
    require(hashlib.sha256(data).hexdigest() == expected, f"SHA-256 differs from {expected}")


def check_png(data, size):
    require(data[:16] == b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR"
            and data[16:24] == struct.pack(">II", *size), "wrong PNG or resolution")


def quantiles(values):
    ordered = sorted(values)
    return [ordered[(len(ordered)*q-1)//1000] for q in (500, 950, 990, 999, 1000)]


def summarize(rows):
    require(len(rows) == 2520, "truncated or extended sweep")
    for i, row in enumerate(rows):
        require(int(row["frame"]) == i-360 and int(row["drawn"]) == i, "draw gap")
        for key in ("us", "draws", "primitives"):
            require(int(row[key]) > 0, f"missing {key}")
        require(int(row["pose_us"]) >= 0 and int(row["video_bytes"]) >= (i >= 360),
                "invalid pose or memory reading")
        for key in ("setup_ms", "render_cpu_ms", "gpu_ms"):
            value = float(row[key])
            require(math.isfinite(value) and value >= 0, f"invalid {key}")
            if i >= 360 and key != "setup_ms":
                require(value > 0, f"unavailable measured {key}")
    warm, sample = rows[:360], rows[360:]
    times = [int(row["us"]) for row in sample]
    return {
        "frame_ms": quantiles(t/1000 for t in times),
        "duration_us": sum(times),
        "over_100_ms": sum(t > 100000 for t in times),
        "warm_us": sum(int(row["us"]) for row in warm),
        "warm_gpu_zero": sum(float(row["gpu_ms"]) == 0 for row in warm),
        "warm_max_us": max(int(row["us"]) for row in warm),
        "peak_video_bytes": max(int(row["video_bytes"]) for row in sample),
        **{key: quantiles(float(row[key]) for row in sample)
           for key in ("gpu_ms", "render_cpu_ms", "setup_ms", "pose_us")},
    }


def project(x, y, z, focus_z, width, fov=43):
    """Perspective, world up Y, eye at (7,25,14) relative to ground target."""
    z -= focus_z
    height = width * 9/16
    focal = height/2 / math.tan(math.radians(fov/2))
    horizontal, length = math.sqrt(245), math.sqrt(870)
    depth = length - (7*x + 25*y + 14*z)/length
    right = (14*x - 7*z)/horizontal
    up = (245*y - 25*(7*x + 14*z))/(horizontal*length)
    return width/2 + focal*right/depth, height/2 - focal*up/depth


def color(rgb, width, u, v):
    require(0 <= u < width and 0 <= v < width*9/16, "offscreen landmark")
    i = 3*(int(v)*width + int(u))
    return rgb[i:i+3]


def stripe(rgb, width, focus, x, z, fov=43):
    """Scan in four directions to dark pavement. No threshold fitting during a run."""
    def uv(a, b):
        return project(a, .023, b, focus, width, fov)

    u, v = uv(x, z)
    errors = []
    for dx, dz in ((.18, 0), (-.18, 0), (0, 1.1), (0, -1.1)):
        a, b = uv(x + dx, z + dz)
        expected = math.hypot(a-u, b-v)
        for n in range(math.ceil(8*(expected + 4))):
            s = n/8/expected
            if min(color(rgb, width, u + s*(a-u), v + s*(b-v))) <= 167:
                errors.append(abs((n-.5)/8 - expected))
                break
        else:
            raise ValueError("missing crosswalk edge")
    require(max(errors) <= 2, "crosswalk misregistration")
    return max(errors)


def actor(rgb, width):
    """Bounds of the visible pink capsule at pose 0, in pixel centers."""
    u, v = project(3.28, .81, -9 + 4*math.sin(1.3), 0, width)
    pixels = []
    for i in range(int(u)-36, int(u)+37):
        for j in range(int(v)-53, int(v)+54):
            r, g, b = color(rgb, width, i, j)
            if b > g+12 and r > b+21 and r > 154:
                pixels.append((i, j))
    require(pixels, "missing capsule")
    x, y = zip(*pixels)
    return [max(x)-min(x)+1, max(y)-min(y)+1]


def decode(path, size, count):
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-threads", "1",
           "-i", path, "-pix_fmt", "rgb24", "-f", "rawvideo", "-"]
    length = size[0]*size[1]*3
    with subprocess.Popen(cmd, stdout=subprocess.PIPE) as proc:
        try:
            for _ in range(count):
                rgb = proc.stdout.read(length)
                require(len(rgb) == length, "short decoded frame")
                yield rgb
            require(not proc.stdout.read(1) and proc.wait() == 0, "extra frames or decode error")
        finally:
            if proc.poll() is None:
                proc.kill()


def audit(root, archived):
    data = (root/"receipt.json").read_bytes()
    verify(data, RECEIPT)
    receipt = json.loads(data)
    for name, digest in receipt["fixture"].items():
        verify((root/("fixture" if archived else "project")/name).read_bytes(), digest)
    for name, digest in receipt["scripts" if archived else "release"].items():
        verify((root/name).read_bytes(), digest)
    result = {"receipt_sha256": RECEIPT, "runs": {}, "stills": {}}
    repeated = {}
    for record in receipt["runs"]:
        folder, meta = root/record["name"], record["meta"]
        for filename, digest in record["hashes"].items():
            motion = filename[0].isdigit() and filename.endswith(".png")
            if archived and motion:
                continue  # The portable archive only carries the encoded sequence.
            data = (folder/filename).read_bytes()
            verify(data, digest)
            if filename.endswith(".png"):
                check_png(data, meta["size"])
        require(json.loads((folder/"run.json").read_bytes()) == meta, "metadata changed")
        require(meta["preview"] == [160, 90] and meta["scale"] == 1, "presentation changed")
        rows = []
        for filename, expected in (("warm.csv", 360), ("frames.csv", 2160)):
            with (folder/filename).open(newline="", encoding="utf-8") as stream:
                part = list(csv.DictReader(stream))
                require(len(part) == expected, f"wrong window {filename}")
                rows.extend(part)
        summary = summarize(rows)
        for key, value in summary.items():
            if key in record["measured"]:
                require(value == record["measured"][key], f"receipt disagrees on {key}")
        result["runs"][folder.name] = summary
        profile = meta["method"] + "-" + meta["preset"]
        digest = record["hashes"]["frame.png"]
        if profile in repeated:
            require(repeated[profile] == digest, "different pose-zero still")
            continue
        repeated[profile] = digest
        rgb, = decode(folder/"frame.png", meta["size"], 1)
        w = meta["size"][0]
        error = max(stripe(rgb, w, 0, x, z) for x in (-2.45, 2.45) for z in (-9, 9))
        result["stills"][profile] = {"capsule_px": actor(rgb, w), "max_error_px": round(error, 4)}
        try:
            stripe(rgb, w, 0, 2.45, 9, fov=44)
        except ValueError:
            pass
        else:
            raise ValueError("wrong field of view accepted")

    if archived:
        path = root/"WF03-Street.mp4"
        verify(path.read_bytes(), MOVIE)
    else:
        path = root/"10-forward_plus-high"/"%03d.png"
    errors = [stripe(rgb, 2560, 14*math.sin(math.radians(i)), 1.75, 9)
              for i, rgb in enumerate(decode(path, (2560, 1440), 90))]
    result["motion"] = {"kind": "h264" if archived else "png", "frames": len(errors),
                        "max_error_px": round(max(errors), 4),
                        "worst_pose": 2 * errors.index(max(errors))}
    return result


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("original", "archive"):
        raise SystemExit("python -B audit.py original|archive DIRECTORY")
    print(json.dumps(audit(Path(sys.argv[2]), sys.argv[1] == "archive"), indent=2))
