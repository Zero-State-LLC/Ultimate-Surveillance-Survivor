"""#29 U-20. Linux headless wall times for accepted Route inputs, outside rendering."""
import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def quantiles(values):
    samples = sorted(values)
    return {label: samples[(len(samples)*fraction - 1)//1000]
            for label, fraction in zip(("p50", "p95", "p99", "p999", "maximum"),
                                       (500, 950, 990, 999, 1000))}


def validate_ticks(ticks, terminal, choices):
    if (len(ticks) != terminal + choices or ticks[0] != 1 or ticks[-1] != terminal
            or any(b - a not in (0, 1) for a, b in zip(ticks, ticks[1:]))):
        raise ValueError("missing or extra command interval")


def summarize(folder, log):
    golden = json.loads((ROOT / "tests/extraction/editor-packs.json").read_text())
    lines = log.splitlines()
    warm = [int(line.split()[1]) for line in lines if line.startswith("warm_us ")]
    if len(warm) != 1 or warm[0] < 60_000_000 or "PASS load traces" not in lines:
        raise ValueError("warmup or trace incomplete")
    runs = [json.loads(line[6:]) for line in lines if line.startswith("trace ")]
    if [r["pad"] for r in runs] != ["phoenixSteps", "serviceGate", "transitExit"]:
        raise ValueError("missing extraction")
    for run in runs:
        pad = run["pad"]
        if golden["source-exit-" + pad] != [
            "PASS Extraction {pad} {ticks} {events} {digest}".format(**run)
        ]:
            raise ValueError("trace mismatch: " + pad)
        with (folder / f"{pad}.csv").open() as raw:
            rows = [{k: int(v) for k, v in row.items()} for row in csv.DictReader(raw)]
        validate_ticks([r["tick"] for r in rows], run["ticks"], 7)
        memory = []
        for i, row in enumerate(rows):
            if i % 120 == 0 or i == len(rows)-1:
                if row["rss_pages"] <= 0:
                    raise ValueError("missing RSS sample")
                memory.append(row["rss_pages"] * os.sysconf("SC_PAGE_SIZE"))
        run["rss_bytes"] = dict(start=memory[0], end=memory[-1], peak=max(memory))
        run["cpu_s"] = run.pop("cpu") / os.sysconf("SC_CLK_TCK")
        run["max_enemies"] = max(r["enemies"] for r in rows)
        run["max_warnings"] = max(r["warnings"] for r in rows)
        run["timing_us"] = {}
        groups = {"all": rows, "grid": [r for r in rows if r["surface"] == 25],
                  "court": [r for r in rows if r["surface"] == 26],
                  "peak_enemies": [r for r in rows if r["enemies"] == run["max_enemies"]],
                  "quiet": [r for r in rows if not r["enemies"]]}
        for name, subset in groups.items():
            if subset:
                run["timing_us"][name] = dict(n=len(subset), **quantiles([r["us"] for r in subset]))
    return {"warm_us": warm[0], "runs": runs}


def stress_results(log):
    lines = log.splitlines()
    static = [json.loads(line[7:]) for line in lines if line.startswith("static ")]
    ai = [json.loads(line[11:]) for line in lines if line.startswith("coordinate ")]
    if ("PASS load stress" not in lines
            or [r["count"] for r in static] != [10000, 50000, 100000]
            or [r["count"] for r in ai] != [25, 100, 500, 1000]):
        raise ValueError("incomplete stress series")
    for run in ai:
        if len(run["us"]) != 24:
            raise ValueError("missing stress sample")
        run["timing_us"] = quantiles(run["us"])
    return {"multimesh": static, "coordinate": ai}


def capture(godot, pack, folder):
    logs = []
    for script in ("traces", "stress"):
        with tempfile.TemporaryDirectory() as home:
            env = dict(os.environ, HOME=home, XDG_DATA_HOME=home + "/data",
                       XDG_CACHE_HOME=home + "/cache", XDG_CONFIG_HOME=home + "/config")
            result = subprocess.run(
                [godot, "--headless", "--main-pack", pack, "--script",
                 ROOT / "tests/load" / (script + ".gd"), "--", folder],
                env=env, timeout=600, check=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            if "ERROR:" in result.stdout:
                raise ValueError("engine error during " + script)
            logs.append(result.stdout)
    return logs


def compact(folder, report):
    """Publishable measurements only, grouped by memory sample interval."""
    with (folder / "samples.jsonl").open("w") as output:
        for run in report["runs"]:
            with (folder / (run["pad"] + ".csv")).open() as raw:
                rows = list(csv.DictReader(raw))
            for index in range(0, len(rows), 120):
                block = rows[index:index+120]
                data = dict(pad=run["pad"], first=index+1,
                            rss_pages=int(block[0]["rss_pages"]),
                            static_bytes=int(block[0]["static_bytes"]),
                            us=[int(r["us"]) for r in block])
                output.write(json.dumps(data, separators=(",", ":")) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    parser.add_argument("output", type=Path, help="new directory for raw CSV and summary")
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    folder = args.output.resolve()
    folder.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(args.pack.read_bytes()).hexdigest()
    traces, stress = capture(args.godot, args.pack.resolve(), folder)
    if hashlib.sha256(args.pack.read_bytes()).hexdigest() != digest:
        raise ValueError("pack changed during measurement")
    report = summarize(folder, traces)
    report["stress"] = stress_results(stress)
    info = Path("/proc/cpuinfo").read_text().splitlines()
    report.update(pack_sha256=digest, engine=traces.splitlines()[0].split(" - ")[0],
                  cpu_model=next((s.split(":", 1)[1].strip() for s in info if s.startswith("model name")), "unknown"),
                  host_memory_kib=int(Path("/proc/meminfo").read_text().split()[1]),
                  os="Linux", renderer="headless", sample="one accepted input",
                  rss_page_bytes=os.sysconf("SC_PAGE_SIZE"))
    (folder / "summary.json").write_text(json.dumps(report, indent=2) + "\n")
    compact(folder, report)
    print("PASS encounter load")


if __name__ == "__main__":
    main()
