"""Fail when a capture drifts outside the exposure bands. Standard library only.

godot --headless --script tools/visual-regression/measure.gd -- <absolute capture folder>
python -B tools/visual-regression/check_bands.py <capture folder>
"""
import json
import sys
from pathlib import Path

BANDS = json.loads((Path(__file__).with_name("bands.json")).read_text(encoding="utf-8"))["shots"]
SHOTS = ("frame", "approach", "warning", "before", "contact", "inside", "clear", "choice-1",
         "choice-2", "pre-hit", "hit", "success")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    measured = json.loads((Path(sys.argv[1]) / "metrics.json").read_text(encoding="utf-8"))
    problems = [f"missing shot {shot}" for shot in SHOTS if shot not in measured]
    for shot in SHOTS:
        for key, (low, high) in BANDS.get(shot, BANDS["default"]).items():
            value = measured.get(shot, {}).get(key)
            if value is not None and not low <= value <= high:
                problems.append(f"{shot}: {key} {value} outside {low}..{high}")
    for line in problems:
        print("FAIL", line)
    if problems:
        sys.exit(1)
    means = [measured[s]["mean"] for s in SHOTS]
    print(f"PASS exposure bands, {len(SHOTS)} shots, mean luma {min(means):.3f}..{max(means):.3f}")


if __name__ == "__main__":
    main()
