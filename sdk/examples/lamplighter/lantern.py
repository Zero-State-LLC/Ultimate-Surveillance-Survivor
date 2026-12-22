"""Lamplighter lantern: an original procedural chest part for the Creator SDK 0.1 example.

    python -B lantern.py OUTPUT.glb

Writes one binary glTF 2.0 file in the Studio rigid-mesh subset (one node, one
indexed triangle primitive, positions and indices only) and prints a JSON summary.
Coordinates are courier chest-local metres: X right, Y up, forward along -Z.
The same input always produces the same bytes. Standard library only.
"""
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

SOCKET = "chest"
CENTRE = (60, -165)  # Millimetres: right of the zip, in front of the coat.
# (height, radius) rings from the base plate to the hood brim, then the hood peak.
RINGS = [(-20, 38), (55, 46), (80, 55)]
PEAK = 118
SIDES = 8


def points():
    cx, cz = CENTRE
    rows = [(cx, RINGS[0][0], cz)]
    for y, r in RINGS:
        for k in range(SIDES):
            a = math.radians(22.5 + 360 * k / SIDES)
            rows.append((cx + round(r * math.cos(a)), y, cz + round(r * math.sin(a))))
    rows.append((cx, PEAK, cz))
    return rows


def triangles(rows):
    ring = lambda level, k: 1 + level * SIDES + k % SIDES
    tris = []
    for k in range(SIDES):
        tris.append((0, ring(0, k + 1), ring(0, k)))
        for level in range(len(RINGS) - 1):
            a, b = ring(level, k), ring(level, k + 1)
            c, d = ring(level + 1, k + 1), ring(level + 1, k)
            tris += [(a, b, c), (a, c, d)]
        tris.append((ring(len(RINGS) - 1, k), ring(len(RINGS) - 1, k + 1), len(rows) - 1))
    # glTF fronts are counter-clockwise seen from outside. Orient each face away
    # from the centroid; the lantern is star-shaped around it.
    centre = [sum(p[i] for p in rows) / len(rows) for i in range(3)]
    oriented = []
    for a, b, c in tris:
        u = [rows[b][i] - rows[a][i] for i in range(3)]
        v = [rows[c][i] - rows[a][i] for i in range(3)]
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        out = [(rows[a][i] + rows[b][i] + rows[c][i]) / 3 - centre[i] for i in range(3)]
        oriented.append((a, b, c) if sum(n[i] * out[i] for i in range(3)) > 0 else (a, c, b))
    return oriented


def glb(rows, tris):
    metres = [struct.unpack("<f", struct.pack("<f", v / 1000))[0] for p in rows for v in p]
    positions = struct.pack("<%df" % len(metres), *metres)
    flat = [n for t in tris for n in t]
    indices = struct.pack("<%dH" % len(flat), *flat)
    indices += b"\0" * (-len(indices) % 4)
    binary = positions + indices
    doc = {
        "asset": {"generator": "USS SDK example lantern.py", "version": "2.0"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": "Lamplighter lantern"}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1, "mode": 4}]}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(rows), "type": "VEC3",
             "min": [min(metres[i::3]) for i in range(3)], "max": [max(metres[i::3]) for i in range(3)]},
            {"bufferView": 1, "componentType": 5123, "count": len(flat), "type": "SCALAR"},
        ],
        "bufferViews": [
            {"buffer": 0, "byteLength": len(positions), "byteOffset": 0, "target": 34962},
            {"buffer": 0, "byteLength": len(flat) * 2, "byteOffset": len(positions), "target": 34963},
        ],
        "buffers": [{"byteLength": len(binary)}],
    }
    meta = json.dumps(doc, separators=(",", ":"), sort_keys=True).encode()
    meta += b" " * (-len(meta) % 4)
    total = 12 + 8 + len(meta) + 8 + len(binary)
    return (struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(meta), 0x4E4F534A) + meta
            + struct.pack("<II", len(binary), 0x004E4942) + binary)


def main(argv):
    if len(argv) != 2 or not argv[1].lower().endswith(".glb"):
        print(__doc__)
        return 2
    target = Path(argv[1])
    if target.exists():
        print("Choose a new output file:", target)
        return 2
    rows = points()
    tris = triangles(rows)
    data = glb(rows, tris)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
    print(json.dumps({"glb": target.name, "sha256": hashlib.sha256(data).hexdigest(), "socket": SOCKET,
                      "vertices": len(rows), "triangles": len(tris), "bytes": len(data)}))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
