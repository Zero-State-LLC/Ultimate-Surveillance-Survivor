"""Reference vectors for contracts/candidate-001.md. No game code or engine."""
from hashlib import sha256
import json
from pathlib import Path
import sys


MASK = (1 << 64) - 1
CONTENT = "eaa00ec3d9e8cc9692eff0317164d6396d179a2ca610292e94f4b88a8b88f6a5"


def check(actual, expected):
    if actual != expected:
        raise ValueError(f"expected {expected!r}, got {actual!r}")


def words(seed, stream=0):
    """SplitMix64 expansion and xoshiro256** with unsigned Python integers."""
    x = seed ^ stream
    initial = []
    for _ in range(4):
        x = (x + 0x9E3779B97F4A7C15) & MASK
        z = ((x ^ (x >> 30)) * 0xBF58476D1CE4E5B9) & MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
        initial.append(z ^ (z >> 31))
    a, b, c, d = initial
    while True:
        five = (5 * b) & MASK
        yield (((five << 7) | (five >> 57)) * 9) & MASK
        da, ca = d ^ b, c ^ a
        a, b, c, d = a ^ da, b ^ ca, ca ^ ((b << 17) & MASK), ((da << 45) & MASK) | (da >> 19)


def bounded(source, n):
    ceiling = (1 << 32) // n * n
    for word in source:
        high = word >> 32
        if high < ceiling:
            return high % n
    raise ValueError("no accepted word")


def main(path):
    data = path.read_bytes().replace(b"\r\n", b"\n")
    check(sha256(data).hexdigest(), CONTENT)
    sim = json.loads(data)["simulation"]
    check((sim["tick_hz"], sim["position_units_per_m"], sim["rng"]),
          (60, 256, "xoshiro256**/SplitMix64"))
    source = words(0)
    check([next(source) for _ in range(4)], [
        11091344671253066420, 13793997310169335082, 1900383378846508768, 7684712102626143532,
    ])
    for seed, expected in [(0, [2, 4, 5, 2]), (MASK, [3, 4, 2, 5]), (20261212, [6, 0, 0, 2])]:
        source = words(seed)
        check([bounded(source, 7) for _ in range(4)], expected)
    check(next(words(0, 1)), 12966619160104079557)
    check(bounded(iter([MASK, 9 << 32]), 7), 2)
    check([x // (128 * 256) for x in (-32769, -32768, -1, 0, 32767, 32768)], [-2, -1, -1, 0, 0, 1])
    command = dict(tick=1, moveX=127, moveZ=-127, targetCycle=False, interact=False,
                   dodge=False, choiceId=None)
    wire = json.dumps(command, sort_keys=True, separators=(",", ":")).encode("utf-8")
    check(sha256(wire).hexdigest(), "2a317aa1d2ad61d546e3c9955da110e93e31691896926956707164ef25ee6f74")
    print("PASS candidate 001 content pin, RNG streams, rejection, chunks and command bytes")


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / "contracts/gameplay-v3.json")
