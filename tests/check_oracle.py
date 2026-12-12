"""Independent offline checks on U-01 verification output. Run after verify_build.py."""
import argparse
import hashlib
import json
from pathlib import Path


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def check_traces(root):
    # SHA-256 of complete WF-01 traces including ordered events and every state,
    # normalized only for Python's platform-specific text file line endings.
    traces = {
        "RM-001": (5, "be308fdad644e003eadfe48d9f7b5ec25b5b05e9c3aaf37c15db9d2979d060df"),
        "CR-001": (302, "c5234af52d04c0eb1fd2b8d3e7228c88fd4546b7d573ec38aae0ad492823ca04"),
        "CR-002": (302, "b3c9196f9070c41f600fc0d896689d6e0b151f9a3b417b4d8322099e49afb46a"),
        "CR-003": (302, "66180e60f0220d101da7a469745db629e9bead3be8cb6f2acdf10df86e22a3ba"),
    }
    require({path.name for path in root.glob("*.godot.jsonl")} ==
            {f"{case}.godot.jsonl" for case in traces}, "Wrong historical trace identities")
    for case, (ticks, expected) in traces.items():
        data = (root / f"{case}.godot.jsonl").read_bytes().replace(b"\r\n", b"\n")
        require(len(data.splitlines()) == ticks, f"{case} trace length differs from WF-01")
        require(sha256(data) == expected, f"{case} trace digest differs from WF-01")


def oracle(out):
    # WF-01 observations at the independently reproduced SS-godot merge.
    receipt = json.loads((out / "receipt.json").read_text(encoding="utf-8"))
    require(receipt.get("oracle_commit") == "5cde476fc50e22828631e03174d700b4691ab15b",
            "Missing or wrong commit identity")
    require(receipt.get("verified_source_files") == 1366, "Did not recheck all original files")
    probes = receipt.get("shutdown", {})
    required = {"close-source", "close-pack", "forced-source", "forced-pack"}
    if receipt["platform"].startswith("Windows"):
        required.add("forced-standalone")
    for phase in required:
        allowed = {"passed", "historical_defect"} if phase.startswith("forced-") else {"passed"}
        require(probes.get(phase) in allowed, f"Missing or failed shutdown probe: {phase}")
    pack = out / "Windows" / "SurveillanceSurvivor.pck"
    require(pack.is_file(), "Missing freshly built Windows pack")
    pack_hash = sha256(pack.read_bytes())
    require(pack_hash == "d8e6b8f691f46cf0929ac3cb2da2015e081c5ee88b8ed1cc3c8a74b456bedf4c",
            "Windows pack differs from historical export")
    for name in ("source-replays", "pack-replays"):
        actual = json.loads((out / name / "verified.json").read_text(encoding="utf-8"))
        require(actual["pack"] == (None if name == "source-replays" else pack_hash),
                f"{name} used the wrong input")
        rows = json.dumps(actual["results"], sort_keys=True, separators=(",", ":")).encode()
        require(sha256(rows) == "7e8045da82f6e22f569c9ace1a97c4d2f8eb0d5ec2e62131a4baa8c83fe8e3f2",
                f"{name} did not reproduce all 117 historical records")
    check_traces(out / "legacy-traces")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    oracle(parser.parse_args().out)
    print("Historical oracle evidence matched WF-01")
