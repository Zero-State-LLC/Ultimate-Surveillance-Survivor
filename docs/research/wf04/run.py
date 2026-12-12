"""Windows x64, Python 3.10+. Headless research fixture only."""
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import struct
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
EDITOR = "Godot_v4.7.2-stable_win64_console.exe"
T = "editor_data/export_templates/4.7.2.stable/"
PINS = {
    EDITOR: "c8f0a6bc45a19b33541501e57f6f7cd972ab18453743266339d495cbbe846643",
    "Godot_v4.7.2-stable_win64.exe": "ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424",
    T + "windows_release_x86_64_console.exe": "52bdcae9068e8d23b840e5c63b0c1798ffe2cb66144e5c4bc7af11fb8c8600df",
    T + "windows_release_x86_64.exe": "d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562",
    T + "version.txt": "38885c88f75abbc797a1db7559719800279a00cfb9fa8b2e2868a7f6f84bad2e",
}
REV = "ed1daf0bf001b61586d9930840f2f1394092c079"
COUNTS = (256, 2713, 100000)
SEED = 20261212
STEPS = range(-3, 24)


def require(value, detail):
    if not value:
        raise ValueError(detail)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def oracle(count):
    # Independent little-endian reference. One 8 m lot per non-overlapping box.
    out = bytearray()
    state = SEED
    for i in range(count):
        state = (state * 48271) % 2147483647
        chunk, local = divmod(i, 256)
        row, col = divmod(local, 16)
        z, x = divmod(chunk, 8)
        left = (x * 16 + col) * 8000
        near = (z * 16 + row) * 8000
        far_x = left + 8000 - state % 5 * 1000
        far_z = near + 8000 - (state // 5) % 5 * 1000
        out.extend(struct.pack("<8i", i + 1, chunk, left, near, far_x, far_z,
                               3000 * (1 + (state // 25) % 10), state % 7))
    require(struct.unpack_from("<4i", out) == (1, 0, 0, 0), "origin")
    require(struct.unpack_from("<2i", out, 255 * 32 + 8) == (120000, 120000), "edge")
    if count > 256:
        require(struct.unpack_from("<4i", out, 256 * 32) == (257, 1, 128000, 0), "seam")
    return bytes(out)


def verify(sample, expected, source):
    require(sample["source"] is source and sample["revision"] == REV, "wrong execution mode")
    require(sample["display"] == "headless" and sample["seed"] == SEED, "fixture mismatch")
    remaining = {(n, i, kind) for n in COUNTS for i in STEPS for kind in ("build", "load")}
    for n, i, kind, us, sha in sample["rows"]:
        remaining.remove((n, i, kind))
        require(type(us) is int and us > 0, "invalid time")
        require(sha == expected[n], f"wrong digest for {n} {kind}")
    require(not remaining, "missing sample")


def stats(times):
    values = sorted(times)
    return [values[math.ceil(len(values)*q)-1] for q in (0.5, 0.95, 0.99, 1)]


def run(engine, out):
    out.mkdir(parents=True)
    project = out / "fixture"
    project.mkdir()
    for name, sha in PINS.items():
        dest = out / "tools" / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(engine / name, dest)
        require(digest(dest.read_bytes()) == sha, "bad tool " + name)
    (out / "tools/_sc_").touch()
    env = os.environ.copy()
    profile = out / "profile"
    for directory in ("Documents", "Downloads", "Desktop", "Pictures", "Music",
                      "Videos", "AppData/Local", "AppData/Roaming", "Temp"):
        (profile / directory).mkdir(parents=True)
    env.update(USERPROFILE=str(profile), XDG_DATA_HOME=str(profile),
               APPDATA=str(profile / "AppData/Roaming"), LOCALAPPDATA=str(profile / "AppData/Local"),
               TEMP=str(profile / "Temp"), TMP=str(profile / "Temp"))
    report = dict(os=platform.platform(), python=platform.python_version(), pins=PINS,
                  rust_on_path={exe: bool(shutil.which(exe)) for exe in ("cargo", "rustc")},
                  seed=SEED, build_us={}, processes=[], runs=[], stats={}, units="us",
                  percentiles=["p50", "p95", "p99", "max"])
    for filename in ["project.godot", "main.tscn", "export_presets.cfg", "probe.gd", "probe.gd.uid"]:
        (project / filename).write_bytes((HERE / filename).read_bytes().replace(b"\r\n", b"\n"))
    expected = {}
    for n in COUNTS:
        start = time.perf_counter_ns()
        data = oracle(n)
        (project / f"{n}.bin").write_bytes(data)
        report["build_us"][n] = (time.perf_counter_ns()-start)//1000
        expected[n] = digest(data)
    report["inputs_sha256"] = {p.name: digest(p.read_bytes()) for p in sorted(project.iterdir())}
    report["runner_sha256"] = digest(Path(__file__).read_bytes().replace(b"\r\n", b"\n"))

    def launch(name, args, code=0):
        cmd = [*args[:1], "--headless", "--log-file", out / (name + ".log"), *args[1:]]
        proc = subprocess.run(cmd, cwd=out, env=env, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, timeout=90, creationflags=subprocess.CREATE_NO_WINDOW)
        (out / (name + ".stdout")).write_bytes(proc.stdout)
        logs = proc.stdout + (out / (name + ".log")).read_bytes()
        require(proc.returncode == code and b"ERROR:" not in logs and b"WARNING:" not in logs,
                f"{name}: {proc.returncode} see logs")
        report["processes"].append(dict(name=name, exit=proc.returncode,
            argv=[str(x).replace(str(out), "$OUT") for x in cmd], log_sha256=digest(logs)))

    editor = [out / "tools" / EDITOR, "--path", project]
    exe = out / "bench.exe"
    launch("import", editor + ["--import"])
    launch("export", editor + ["--export-release", "Windows", exe])
    report["release_sha256"] = {p.name: digest(p.read_bytes()) for p in (exe, exe.with_suffix(".pck"))}
    require(report["release_sha256"][exe.name] == PINS[T + "windows_release_x86_64.exe"], "binary")
    rows = []
    for rep in range(3):
        for source in ((True, False) if rep % 2 == 0 else (False, True)):
            label = "source" if source else "release"
            name = label + str(rep)
            data_file = out / f"{name}.json"
            args = editor if source else [exe]
            launch(name, args + ["--quit-after", "20", "--", data_file, *expected.values()])
            sample = json.loads(data_file.read_bytes())
            verify(sample, expected, source)
            rows.extend([label, rep, *entry] for entry in sample.pop("rows"))
            report["runs"].append(dict(name=name, **sample))
            print(name, "verified", flush=True)
    # A wrong caller digest must fail even in the release executable.
    bad = out / "bad.json"
    launch("negative", [exe, "--quit-after", "20", "--", bad, "0"*64,
                        expected[2713], expected[100000]], 9)
    require(not bad.exists(), "bad digest accepted")
    with (out / "timings.csv").open("w", newline="", encoding="utf8") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["mode", "run", "count", "iteration", "path", "us", "sha256"])
        writer.writerows(rows)
    report["timings_sha256"] = digest((out / "timings.csv").read_bytes())
    for mode in ("source", "release"):
        for n in COUNTS:
            for kind in ("build", "load"):
                times = [us for m, _, size, i, k, us, _ in rows
                         if m == mode and size == n and k == kind and i >= 0]
                report["stats"][f"{mode}_{n}_{kind}"] = stats(times)
    (out / "receipt.json").write_bytes((json.dumps(report, indent=2) + "\n").encode())
    print(report["stats"])


if __name__ == "__main__":
    run(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
