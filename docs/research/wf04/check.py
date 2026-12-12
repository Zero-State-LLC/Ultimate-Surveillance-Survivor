"""Audit one saved WF-04 receipt and its raw samples without launching an engine."""
import csv
import json
from pathlib import Path
import sys

from run import COUNTS, HERE, PINS, SEED, STEPS, T, digest, oracle, require, stats, verify

PACK = "51e72bc797993e75fa80482d5aef20baef6eecb374b7afe07852b83fd9535739"


def audit(folder):
    report = json.loads((folder / "receipt.json").read_bytes())
    raw = (folder / "timings.csv").read_bytes().replace(b"\r\n", b"\n")
    require(digest(raw) == report["timings_sha256"], "raw samples changed")
    require(report["pins"] == PINS and report["seed"] == SEED, "unexpected inputs")
    reference = {n: digest(oracle(n)) for n in COUNTS}
    inputs = {f"{n}.bin": reference[n] for n in COUNTS}
    for name in ("project.godot", "main.tscn", "export_presets.cfg", "probe.gd", "probe.gd.uid", "run.py"):
        sha = digest((HERE / name).read_bytes().replace(b"\r\n", b"\n"))
        if name == "run.py":
            require(report["runner_sha256"] == sha, "runner changed")
        else:
            inputs[name] = sha
    require(report["inputs_sha256"] == inputs, "source or recipe changed")
    release = {"bench.exe": PINS[T + "windows_release_x86_64.exe"], "bench.pck": PACK}
    require(report["release_sha256"] == release, "release hashes changed")
    for name, expected in release.items():
        artifact = folder / name
        if artifact.exists():
            require(digest(artifact.read_bytes()) == expected, "artifact changed")
    runs = {run["name"]: run for run in report["runs"]}
    names = {m + str(i) for m in ("source", "release") for i in range(3)}
    require(set(runs) == names and len(report["runs"]) == 6, "incomplete runs")
    exits = {entry["name"]: entry["exit"] for entry in report["processes"]}
    require(len(report["processes"]) == 9 and exits == dict.fromkeys(names, 0) |
            {"import": 0, "export": 0, "negative": 9}, "unexpected process exits")
    totals = {}
    for run in runs.values():
        run["rows"] = []
    for row in csv.DictReader(raw.decode("utf8").splitlines()):
        n, i, us = (int(row[k]) for k in ("count", "iteration", "us"))
        mode, kind = row["mode"], row["path"]
        runs[mode + row["run"]]["rows"].append([n, i, kind, us, row["sha256"]])
        if i >= 0:
            totals.setdefault(f"{mode}_{n}_{kind}", []).append(us)
    for name, sample in runs.items():
        verify(sample, reference, name.startswith("source"))
    require({k: stats(v) for k, v in totals.items()} == report["stats"], "summary changed")
    print("verified", len(names) * len(COUNTS) * len(STEPS) * 2, "rows, pack", report["release_sha256"]["bench.pck"])


if __name__ == "__main__":
    audit(Path(sys.argv[1]) if len(sys.argv) == 2 else HERE)
