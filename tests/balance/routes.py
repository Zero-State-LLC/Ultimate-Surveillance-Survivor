"""Reproduce successful zero and all Camera paths for all Standard Normal builds."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import sys
import json
import os
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
from scripts import balance


def read():
    return json.loads((HERE / "routes.json").read_text())


def execute(options, fixture):
    args, row = options
    kit, spec = row["kit"], row["specialization"]
    branch = next(branch for branch, value in balance.PATHS if value == spec)
    cmd = [args.godot, "--headless", *fixture, "--script", HERE / (row["driver"] + ".gd"),
           "--", row["seed"], kit, branch, spec, row["policy"]]
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CACHE_HOME=home, XDG_CONFIG_HOME=home)
        process = subprocess.run(cmd, check=True, env=env, text=True, capture_output=True, timeout=240)
    output = process.stdout + process.stderr
    if "ERROR:" in output:
        raise ValueError(output[-600:])
    attempt, = [json.loads(line[8:]) for line in output.splitlines() if line.startswith("ATTEMPT ")]
    identity = attempt["identity"]
    if (identity["mode"], identity["difficulty"], identity["seed"], identity["loadout"]) != (
            "standard", "normal", row["seed"], kit):
        raise ValueError("Identity mismatch")
    blackout = row["policy"] == "blackout"
    if (attempt["outcome"] != "extracted" or attempt["cameraTotal"] != 14
            or attempt["cameraKills"] != (14 if blackout else 0) or attempt["blackout"] != blackout
            or attempt["actual"] != [branch, spec] or attempt["policy"] != row["policy"]
            or attempt["hp"] <= 0 or attempt["exit"] != "phoenixSteps"):
        raise ValueError(f"Path failed {row}")
    for ref, field in (("events","eventDigest"), ("state","stateDigest"), ("ticks","ticks"), ("hp","hp")):
        if attempt[field] != row[ref]:
            raise ValueError(f"Divergent {field} for {row}")
    return attempt


def verify(options):
    args, row = options
    source = execute(options, ["--path", args.record / "game"])
    for pack in ("Windows.pck", "Linux.pck"):
        if execute(options, ["--main-pack", args.record / pack]) != source:
            raise ValueError(f"{pack} differs for {row}")
    return source["eventDigest"] + source["stateDigest"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("record", type=Path)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--workers", type=int, default=1, choices=range(1, 9))
    args = parser.parse_args()
    cases = read()
    with ThreadPoolExecutor(args.workers) as pool:
        for index, digest in enumerate(pool.map(verify, ((args, r) for r in cases))):
            print(index, digest, flush=True)
    print("PASS", len(cases), "routes in source and both data packs")
