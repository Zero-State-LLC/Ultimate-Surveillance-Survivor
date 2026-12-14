"""Run isolated Standard balance attempts on a staged encounter project.

Use --smoke for six matched policy triplets, --case 18 for one grid ID,
or --shard 0/100 through 99/100 for disjoint, zero-based seed shards.
--shard 0/1 runs all 7200. Use one --out JSONL per shard, reuse it to resume.
To combine, concatenate completed shards and run --shard 0/1 on the combined
file. Each command validates prior rows before adding missing attempts.
"""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from itertools import product
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

DRIVER = Path(__file__).resolve().parents[1] / "tests/balance/attempt.gd"
KITS = ("civicPulse", "chorus", "afterimage", "arcLoom")
PATHS = (
    ("signalJammer", "deadAir"), ("signalJammer", "shortMemory"),
    ("ricochetPulse", "longWire"), ("ricochetPulse", "closedCircuit"),
    ("ghostStep", "longFade"), ("ghostStep", "slipstream"),
)
POLICIES = ("quiet", "jobs", "blackout")
GRID = tuple((str(20261212 + seed), kit, branch, spec, policy)
             for seed, kit, (branch, spec), policy in product(range(100), KITS, PATHS, POLICIES))
SMOKE = tuple(72 * seed + 18 * kit + 3 * spec + policy
              for spec, (seed, kit) in enumerate(((0, 1), (1, 0), (2, 2), (3, 3), (4, 0), (5, 1)))
              for policy in range(3))


def select(args):
    if args.smoke:
        return SMOKE
    if args.case is not None:
        if 0 <= args.case < len(GRID):
            return (args.case,)
        raise ValueError("Case must be between 0 and 7199")
    index, count = map(int, args.shard.split("/"))
    if not 0 <= index < count <= 100:
        raise ValueError("Use zero-based i/n with 1 to 100 shards")
    return tuple(i for i in range(len(GRID)) if (i // 72) % count == index)


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False)


def digest_rows(rows):
    digest = sha256()
    for row in sorted(rows, key=lambda item: item["case"]):
        data = {k: v for k, v in row.items() if k not in ("wallSeconds", "digest")}
        digest.update((canonical(data) + "\n").encode())
    return digest.hexdigest()


def recover(path):
    """A newline commits each row. Save interrupted tail before retrying."""
    with path.open("rb+") as stream:
        while line := stream.readline():
            if line.endswith(b"\n"):
                yield json.loads(line)
            else:
                with tempfile.NamedTemporaryFile(dir=path.parent, prefix=path.name + ".partial.",
                                                 delete=False) as backup:
                    backup.write(line)
                    backup.flush()
                    os.fsync(backup.fileno())
                stream.truncate(stream.tell() - len(line))
                return


def check(row):
    if row["digest"] != digest_rows([row]):
        raise ValueError("Corrupt attempt")
    seed, kit, branch, spec, policy = GRID[row["case"]]
    identity = row["identity"]
    if (identity["seed"], identity["loadout"], *row["wanted"], row["policy"]) != (seed, kit, branch, spec, policy):
        raise ValueError("Attempt identity changed")
    if identity["mode"] != "standard" or identity["difficulty"] != "normal":
        raise ValueError("Expected Standard Normal")
    if row["outcome"] not in ("death", "timeout", "extracted") or not 0 < row["ticks"] <= 64800:
        raise ValueError("Invalid outcome or duration")
    if row["cameraTotal"] != 14 or not 0 <= row["cameraKills"] <= 14 or row["blackout"] != (row["cameraKills"] == 14):
        raise ValueError("Camera count or Blackout inconsistent")
    if row["outcome"] == "extracted" and (not row["exit"] or row["hp"] <= 0):
        raise ValueError("Invalid extraction")


def run(case, args, manifest):
    with tempfile.TemporaryDirectory() as home:
        env = {**os.environ, "HOME": home, "XDG_DATA_HOME": home, "XDG_CONFIG_HOME": home, "XDG_CACHE_HOME": home}
        command = [args.godot, "--headless", "--path", str(args.game), "--script", str(DRIVER), "--", *GRID[case]]
        if os.name == "posix" and shutil.which("nice"):
            command = ["nice", "-n", "10", *command]
        start = time.monotonic()
        proc = subprocess.run(command, env=env, capture_output=True, text=True, timeout=240, check=True)
        elapsed = time.monotonic() - start
    lines = [line[8:] for line in proc.stdout.splitlines() if line.startswith("ATTEMPT ")]
    if len(lines) != 1 or "ERROR:" in proc.stderr:
        raise RuntimeError(f"Case {case} failed: {proc.stderr[-512:]}")
    row = {**json.loads(lines[0]), "case": case, "manifest": manifest, "wallSeconds": round(elapsed, 3)}
    row["digest"] = digest_rows([row])
    check(row)
    return row


def distribution(values):
    if not values:
        return {}
    items = sorted(values)
    return {f"p{p}": items[(len(items) - 1) * p // 100] for p in (0, 50, 90, 100)}


def report(rows):
    result = {}
    for policy in POLICIES:
        group = [r for r in rows if r["policy"] == policy]
        wins = [r for r in group if r["outcome"] == "extracted"]
        if not group:
            continue
        result[policy] = {
            "outcomes": Counter(r["outcome"] for r in group),
            "failureTargets": Counter(r["target"][2] for r in group if r["outcome"] != "extracted"),
            "unreachedBuild": [r["case"] for r in group if "" in r["actual"]],
            "wrongBuild": [r["case"] for r in group if any(a and a != b for a, b in zip(r["actual"], r["wanted"]))],
            "zeroCameraWins": sum(r["cameraKills"] == 0 for r in wins),
            "allCameraWins": sum(r["blackout"] for r in wins),
            "winningTicks": distribution([r["ticks"] for r in wins]),
            "attempts": {k: distribution([r[k] for r in group]) for k in (
                "ticks", "hp", "damageTaken", "damageDealt", "peakExposure", "lostContact",
                "interruptions", "cameraKills", "wallSeconds")},
        }
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--workers", type=int, choices=range(1, 9), default=1)
    scope = parser.add_mutually_exclusive_group(required=True)
    scope.add_argument("--smoke", action="store_true")
    scope.add_argument("--case", type=int)
    scope.add_argument("--shard")
    args = parser.parse_args()
    cases = select(args)
    if not (args.game / "route.gd").is_file():
        parser.error("Use a staged encounter game")
    version = subprocess.check_output([args.godot, "--version"], text=True).strip()
    sources = sorted(args.game.glob("*.gd")) + [args.game / "project.godot", DRIVER, Path(__file__)]
    digest = sha256()
    for source in sources:
        digest.update(source.name.encode())
        digest.update(sha256(source.read_bytes()).digest())
    manifest = {"godot": version, "sha256": digest.hexdigest()}
    rows = {}
    if args.out.exists():
        for row in recover(args.out):
            case = row["case"]
            if case not in cases or case in rows or row["manifest"] != manifest:
                raise ValueError("Unrelated, duplicate or stale evidence")
            check(row)
            rows[case] = row
    missing = [case for case in cases if case not in rows]
    with args.out.open("a", encoding="utf-8") as out, ThreadPoolExecutor(args.workers) as pool:
        for row in pool.map(lambda case: run(case, args, manifest), missing):
            rows[row["case"]] = row
            print(canonical(row), file=out, flush=True)
            os.fsync(out.fileno())
            print(row["case"], row["outcome"], row["ticks"], row["cameraKills"], flush=True)
    print(json.dumps({"count": len(rows), "digest": digest_rows(rows.values()), "byPolicy": report(rows.values())}, sort_keys=True))


if __name__ == "__main__":
    main()
