"""Run in Windows x64 with Python 3.10+, nvidia-smi, and the portable baseline toolchain."""
import argparse
import csv
import ctypes
import hashlib
import json
import math
import os
import platform
import shutil
import subprocess
import time
from pathlib import Path

from check import VERSION, check, require

HERE = Path(__file__).resolve().parent
EDITOR = "Godot_v4.7.2-stable_win64_console.exe"
TEMPLATES = "editor_data/export_templates/4.7.2.stable/"
PINS = {
    EDITOR: "c8f0a6bc45a19b33541501e57f6f7cd972ab18453743266339d495cbbe846643",
    "Godot_v4.7.2-stable_win64.exe": "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424",
    TEMPLATES + "windows_release_x86_64_console.exe": "52bdcae9068e8d23b840e5c63b0c1798ffe2cb66144e5c4bc7af11fb8c8600df",
    TEMPLATES + "windows_release_x86_64.exe": "d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562",
    TEMPLATES + "version.txt": "38885c88f75abbc797a1db7559719800279a00cfb9fa8b2e2868a7f6f84bad2e",
}
MATRIX = [
    ("forward_plus", "high"),
    ("forward_plus", "common"),
    ("forward_plus", "performance"),
    ("mobile", "performance"),
    ("gl_compatibility", "performance"),
]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def peak_rss(process):
    # Windows PROCESS_MEMORY_COUNTERS begins with two DWORDs, then PeakWorkingSetSize.
    buf = ctypes.create_string_buffer(8 + 8 * ctypes.sizeof(ctypes.c_size_t))
    ok = ctypes.windll.psapi.GetProcessMemoryInfo(ctypes.c_void_p(int(process._handle)),
                                                buf, len(buf))
    return ctypes.c_size_t.from_buffer(buf, 8).value if ok else 0


def telemetry():
    cmd = ["nvidia-smi", "--query-gpu=name,driver_version,memory.total,memory.used,temperature.gpu,"
           "clocks.current.graphics,pstate", "--format=csv,noheader,nounits"]
    return subprocess.check_output(cmd, creationflags=subprocess.CREATE_NO_WINDOW, text=True).strip()


def run(cmd, out, log):
    started = time.monotonic()
    with log.open("wb") as target, subprocess.Popen(cmd, cwd=out, stdout=target,
            stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW) as process:
        rss = 0
        while process.poll() is None:
            rss = max(rss, peak_rss(process))
            if time.monotonic() - started > 120:
                process.kill()
                raise TimeoutError(log)
            time.sleep(0.05)
    elapsed = round(time.monotonic() - started, 3)
    logs = log.read_text(encoding="utf-8", errors="replace")
    if "--log-file" in cmd:
        logs += Path(cmd[cmd.index("--log-file") + 1]).read_text(encoding="utf-8", errors="replace")
    require(process.returncode == 0 and "ERROR:" not in logs and "WARNING:" not in logs,
            f"process exit {process.returncode} or diagnostics in {log.parent}")
    return {"exit": process.returncode, "wall_s": elapsed, "peak_working_set_bytes": rss,
            "argv": [str(s).replace(str(out), "$OUT") for s in cmd]}


def stats(rows):
    def percentiles(key, scale=1):
        values = sorted(float(row[key]) / scale for row in rows)
        return [round(values[math.ceil(p * len(values)) - 1], 6) for p in (.5, .95, .99, .999, 1)]
    return {
        "n": len(rows), "frame_ms": percentiles("us", 1000), "pose_us": percentiles("pose_us"),
        "render_cpu_ms": percentiles("render_cpu_ms"), "setup_ms": percentiles("setup_ms"),
        "gpu_ms": percentiles("gpu_ms"), "peak_video_bytes": max(int(r["video_bytes"]) for r in rows),
        "missing_gpu_samples": sum(float(r["gpu_ms"]) <= 0 for r in rows),
        "over_100_ms": sum(int(r["us"]) > 100000 for r in rows),
        "draws": sorted({int(r["draws"]) for r in rows}),
        "primitives": sorted({int(r["primitives"]) for r in rows}),
    }


def main(engine, out):
    out.mkdir(parents=True)
    for item, expected in PINS.items():
        dst = out / "engine" / item
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(engine / item, dst)
        require(digest(dst) == expected, f"toolchain mismatch: {item}")
    (out / "engine/_sc_").touch()
    profile = out / "profile"
    for name in ("Documents", "Downloads", "Desktop", "Music", "Videos", "Pictures",
                 "AppData/Local", "AppData/Roaming", "Temp"):
        (profile / name).mkdir(parents=True)
    os.environ.update(USERPROFILE=str(profile), XDG_DATA_HOME=str(profile),
                      APPDATA=str(profile / "AppData/Roaming"), LOCALAPPDATA=str(profile / "AppData/Local"),
                      TEMP=str(profile / "Temp"), TMP=str(profile / "Temp"))
    project = out / "project"
    project.mkdir()
    for name in ["project.godot", "main.tscn", "export_presets.cfg", "probe.gd", "street.gd",
                 "probe.gd.uid", "street.gd.uid"]:
        # Avoid platform checkout line-ending differences in the exported package.
        (project / name).write_bytes((HERE / "city" / name).read_bytes().replace(b"\r\n", b"\n"))
    receipt = {"pins": PINS, "os": platform.platform(), "python": platform.python_version(),
               "gpu_fields": ["name", "driver", "total_MiB", "used_MiB", "C", "graphics_MHz", "pstate"],
               "scripts": {p.name: digest(p) for p in [HERE / "check.py", HERE / "run.py"]},
               "fixture": {p.name: digest(p) for p in sorted(project.iterdir())},
               "percentiles": ["p50", "p95", "p99", "p99.9", "max"], "runs": []}
    editor = out / "engine" / EDITOR
    exe = out / "street.exe"
    base = [editor, "--headless", "--path", project]
    receipt["import"] = run([*base, "--import"], out, out / "import.log")
    receipt["export"] = run([*base, "--export-release", "Windows", exe], out, out / "export.log")
    receipt["release"] = {p.name: digest(p) for p in (exe, exe.with_suffix(".pck"))}
    require(receipt["release"]["street.exe"] == PINS[TEMPLATES + "windows_release_x86_64.exe"],
            "unrecognized release binary")
    order = [MATRIX[0]] + MATRIX + list(reversed(MATRIX))
    for i, (method, preset) in enumerate(order):
        source = i == 0
        label = f"{i:02d}-{method}-{preset}"
        folder = out / label
        folder.mkdir()
        cmd = [editor, "--path", project] if source else [exe]
        cmd += ["--audio-driver", "Dummy", "--accessibility-driver", "dummy",
                "--rendering-method", method, "--rendering-driver"]
        cmd += ["opengl3"] if method == "gl_compatibility" else ["vulkan", "--gpu-index", "0"]
        cmd += ["--quit-after", "3000", "--log-file", folder / "engine.log", "--", folder, preset]
        if i == len(order) - 1:
            cmd += ["motion"]
        before = telemetry()
        record = run(cmd, out, folder / "output.log")
        record.update(name=label, before=before, after=telemetry())
        meta, rows = check(folder, method, preset, source)
        require("RTX 5060 Ti" in meta["adapter"], "unexpected reference GPU")
        with (folder / "warm.csv").open(newline="") as stream:
            warm = list(csv.DictReader(stream))
        record.update(meta=meta, measured=stats(rows), preheat_ms=stats(warm)["frame_ms"],
                      hashes={p.name: digest(p) for p in sorted(folder.iterdir())})
        receipt["runs"].append(record)
        (out / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n")
        print(label, record["measured"]["frame_ms"], flush=True)
    require(len(set(digest(p) for p in folder.glob("???.png"))) == 90, "motion frames missing or frozen")
    print("verified", VERSION, "and", len(order), "runs")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("engine", type=Path, help="verified portable engine with Windows templates")
    parser.add_argument("out", type=Path, help="new scratch directory outside the project")
    args = parser.parse_args()
    main(args.engine.resolve(), args.out.resolve())
