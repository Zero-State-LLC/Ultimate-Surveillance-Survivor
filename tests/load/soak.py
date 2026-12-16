"""U-20. Linux headless presentation soak, with a fresh disposable game profile."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import statistics
import subprocess
import tempfile


HERE = Path(__file__).resolve().parent
PADS = ("phoenixSteps", "serviceGate", "transitExit")
WARM_MS = 60_000
SOAK_MS = 1_800_000
INTERVAL_MS = 5000
COLUMNS = ("ms", "run", "tick", "frames", "rss_pages", "static", "nodes", "objects", "max_us")


def measurements(lines):
    """Preserve numeric readings without publishing runtime logs."""
    for line in lines:
        if line.startswith("sample "):
            row = json.loads(line[7:])
            yield [int(row[key]) for key in COLUMNS]


def summarize(lines, page_size):
    """Accept only finished cycles, matching golden replays and continuous samples."""
    pins = json.loads((HERE.parent / "extraction/editor-packs.json").read_text())
    if lines.count("start high 60") != 1 or any("FAIL soak" in line for line in lines):
        raise ValueError("wrong settings or incomplete soak")
    # Preserve diagnostic metrics on a failed run without passing the check.
    errors = sum("ERROR:" in line for line in lines)
    polygons = lines.count("ERROR: Invalid polygon data, triangulation failed.")
    samples = []
    runs = []
    frames = 0
    previous = -1
    for line in lines:
        if line.startswith("sample "):
            row = json.loads(line[7:])
            if not 0 <= row["ms"] - len(samples)*INTERVAL_MS < INTERVAL_MS:
                raise ValueError("missing or duplicate sampling interval")
            if (row["run"] != len(runs) or row["frames"] < frames + row["tick"]
                    or row["frames"] < previous or row["rss_pages"] <= 0 or row["static"] <= 0):
                raise ValueError("inconsistent sampled run")
            previous = row["frames"]
            samples.append(row)
        elif line.startswith("win "):
            run = json.loads(line[4:])
            pad = PADS[len(runs) % len(PADS)]
            golden = pins["source-exit-" + pad]
            actual = "PASS Extraction {pad} {ticks} {events} {digest}".format(**run)
            if golden != [actual] or run["frames"] != frames + run["ticks"] + 7:
                raise ValueError("unexpected exit, input count or replay digest")
            if not samples or not 0 <= run["ms"] - samples[-1]["ms"] < INTERVAL_MS:
                raise ValueError("missing samples at route completion")
            frames = run["frames"]
            runs.append({key: run[key] for key in ("ms", "pad", "ticks", "frames", "digest", "events")})
    if len(runs) < len(PADS) or lines.count(f"PASS soak {len(runs)}") != 1:
        raise ValueError("incomplete soak")
    if runs[-1]["ms"] < WARM_MS + SOAK_MS:
        raise ValueError("less than 30 minutes after warmup")

    # Window medians retain the effects of archive and replay work at the exits.
    live = [s for s in samples if s["ms"] >= WARM_MS]
    for sample in live:
        sample["rss"] = sample["rss_pages"] * page_size
    report = dict(clean=errors == 0, engine_errors=errors, polygon_errors=polygons,
                  runs=runs, elapsed_ms=runs[-1]["ms"], warmup_ms=WARM_MS,
                  samples=len(live), interval_ms=INTERVAL_MS, frames=frames,
                  max_us=max(s["max_us"] for s in live))
    for key in ("rss", "static", "nodes", "objects"):
        values = [s[key] for s in live]
        windows = [values[n:n+60] for n in range(0, 360, 60)]
        report[key] = dict(start=values[0], peak=max(values), end=values[-1],
                           median_5min=[statistics.median(w) for w in windows])
    return report


def validate_window(lines):
    if lines.count("PASS return route") != 1 or any("ERROR:" in line for line in lines):
        raise ValueError("return-route HUD or replay failure")


def capture(godot, pack, window=False):
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, HOME=home, XDG_DATA_HOME=home + "/data",
                   XDG_CACHE_HOME=home + "/cache", XDG_CONFIG_HOME=home + "/config")
        result = subprocess.run(
            [godot, "--headless", "--max-fps", "60", "--main-pack", pack, "--script",
             HERE / ("soak_window.gd" if window else "soak.gd"), "--", "--operations", "--high"], env=env,
            timeout=3000, check=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        return result.stdout.splitlines()


def save(lines, pack_digest, output):
    result = summarize(lines, os.sysconf("SC_PAGE_SIZE"))
    result.update(pack_sha256=pack_digest, runtime="Linux headless, High, 60 fps cap",
                  engine=lines[0].split(" - ")[0], page_bytes=os.sysconf("SC_PAGE_SIZE"),
                  columns=COLUMNS)
    with output.open("x") as stream:
        stream.write(json.dumps(result, indent=2) + "\n")
    with output.with_suffix(".samples.jsonl").open("x") as stream:
        for row in measurements(lines):
            stream.write(json.dumps(row, separators=(",", ":")) + "\n")
    return result["clean"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    parser.add_argument("output", type=Path, nargs="?", help="New summary JSON file")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--window", action="store_true", help="Short Service Gate HUD regression only")
    args = parser.parse_args()
    if args.window:
        validate_window(capture(args.godot, args.pack.resolve(), True))
        print("PASS soak window")
        return
    if not args.output:
        parser.error("supply an output file for a timed soak")
    before = hashlib.sha256(args.pack.read_bytes()).hexdigest()
    lines = capture(args.godot, args.pack.resolve())
    if hashlib.sha256(args.pack.read_bytes()).hexdigest() != before:
        raise ValueError("pack changed during soak")
    if not save(lines, before, args.output):
        raise SystemExit("FAIL soak, engine errors recorded in summary")
    print("PASS soak evidence")


if __name__ == "__main__":
    main()
