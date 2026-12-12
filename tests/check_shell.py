"""Compare two independent shell exports. Both output directories must already exist."""
import argparse
import hashlib
import json
from pathlib import Path


def inspect(root):
    receipt = json.loads((root / "receipt.json").read_text(encoding="utf-8"))
    required = {"close-source", "close-pack", "forced-source", "forced-pack"}
    if receipt["platform"].startswith("Windows"):
        required.add("forced-standalone")
    if receipt.get("shutdown") != dict.fromkeys(required, "passed"):
        raise SystemExit("Missing or failed Ultimate shutdown probe")
    binary = root / "Windows/Ultimate.exe"
    pack = root / "Windows/Ultimate.pck"
    for path, key in ((binary, "exe_sha256"), (pack, "pack_sha256")):
        if hashlib.sha256(path.read_bytes()).hexdigest() != receipt[key]:
            raise SystemExit(f"Changed after verification: {path.name}")
    return receipt["pack_sha256"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("first", type=Path)
    parser.add_argument("second", type=Path)
    args = parser.parse_args()
    if args.first.samefile(args.second):
        parser.error("Use two independent builds")
    if inspect(args.first) != inspect(args.second):
        raise SystemExit("Shell PCK bytes differ across clean exports")
    print("Shell PCK matches across clean exports")
