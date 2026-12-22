"""Offline, headless verification of the private oracle or standalone Ultimate shell."""
import argparse
import hashlib
import json
import os
import platform
import re
import shutil
import stat
import subprocess
import sys
import threading
import time
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
LOCK = json.loads((ROOT / "contracts/build-lock.json").read_text(encoding="utf-8"))
ENGINE = LOCK["engine"]
ORACLE = LOCK["oracle"]
DIAGNOSTICS = ("ERROR:", "Parse Error:", "Failed loading resource:", "Leaked instance:",
               "Resource still in use:", "instances were leaked at exit")


def digest(path, algorithm="sha256"):
    result = hashlib.new(algorithm)
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def verify(path, expected):
    if not path.is_file():
        raise ValueError(f"Missing input: {path}")
    bits = len(expected) * 4
    if digest(path, f"sha{bits}") != expected:
        raise ValueError(f"SHA-{bits} mismatch: {path}")


def inspect_interpreter():
    observed = {"version": platform.python_version(), "exe_sha256": digest(Path(sys.executable))}
    if sys.platform != "win32":
        return observed | {"status": "compatibility-only"}
    import ctypes
    path = ctypes.create_unicode_buffer(32768)
    handle = ctypes.c_void_p(sys.dllhandle)
    length = ctypes.windll.kernel32.GetModuleFileNameW(handle, path, len(path))
    if not 0 < length < len(path):
        raise ValueError("Windows Python pin mismatch: cannot identify the loaded DLL")
    dll = Path(path.value)
    observed["dll_sha256"] = digest(dll)
    if (observed != LOCK["python_windows_x64"] or dll.name.lower() != "python314.dll"
            or platform.machine().lower() not in {"amd64", "x86_64"}):
        raise ValueError("Windows Python pin mismatch: check CPython 3.14.10 x64, python.exe and python314.dll")
    return observed | {"status": "pinned-windows-x64"}


def extract(archive, member, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with archive.open(member) as source, path.open("xb") as dest:
        shutil.copyfileobj(source, dest)


def portable_engine(cache, out, host):
    directory = out / "engine"
    templates = directory / "editor_data" / "export_templates" / ENGINE["templates"]
    executable = Path(ENGINE[host]).stem
    with zipfile.ZipFile(cache / ENGINE[host]) as editor, zipfile.ZipFile(cache / ENGINE["exports"]) as exports:
        for name, expected in ENGINE["binaries_sha256"].items():
            if name.startswith("Godot_"):
                if host != "windows":
                    continue
                extract(editor, name, directory / name)
                verify(directory / name, expected)
            else:
                extract(exports, "templates/" + name, templates / name)
                verify(templates / name, expected)
        if host == "linux":
            extract(editor, executable, directory / executable)
            (directory / executable).chmod(0o700)
        else:
            executable = executable.replace(".exe", "_console.exe")
    (directory / "_sc_").touch()
    return directory / executable


def unpack_oracle(archive, project):
    pin = ORACLE["commit"]
    with zipfile.ZipFile(archive) as source:
        if source.comment != pin.encode():
            raise ValueError("Oracle archive has the wrong commit")
        for item in source.infolist():
            if item.is_dir():
                continue
            prefix, name = item.filename.split("/", 1)
            path = project / name
            if prefix != "SS-godot-" + pin or not path.resolve().is_relative_to(project):
                raise ValueError(f"Unexpected archive member: {item.filename}")
            extract(source, item, path)


STUDY_FILES = frozenset(name + ext for name in ("contact", "pulse", "encounter", "nodes", "alerts", "density",
                                                    "arsenal", "director", "roles", "choices", "contracts", "daemon", "tribunal", "moderate", "extraction")
                        for ext in (".gd", ".gd.uid"))


def admitted_game_files(*, study=False):
    """Validate the full tree. The title and legacy Relay omit study modules."""
    def require_local(path):
        meta = path.lstat()
        if (stat.S_ISLNK(meta.st_mode)
                or getattr(meta, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT
                or stat.S_ISREG(meta.st_mode) and meta.st_nlink > 1):
            raise ValueError(f"Linked game input: {path.name}")

    root = ROOT / "game"
    require_local(root)
    pending = set(LOCK["game_files"])
    approved = []
    for path in root.iterdir():
        require_local(path)
        if path.name == ".godot" and path.is_dir():
            continue
        if path.name not in pending or not path.is_file():
            raise ValueError(f"Unapproved game file: {path.name}")
        pending.remove(path.name)
        if study or path.name not in STUDY_FILES:
            approved.append(path)
    if pending:
        raise ValueError(f"Missing game files: {sorted(pending)}")
    return approved


def isolated_environment(home):
    # Godot's Windows editor checks known folders even during a headless import.
    for relative in ("Documents", "Pictures", "Music", "Videos", "Downloads", "Desktop",
                     "AppData/Roaming", "AppData/Local", "tmp"):
        (home / relative).mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", PYTHONUTF8="1")
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME",
                "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"):
        env[key] = str(home)
    for key in ("TEMP", "TMP", "TMPDIR"):
        env[key] = str(home / "tmp")
    return env


def known_exit_defect(issues):
    # Match the exact WF-01 forced-close signature. Instance numbers vary per process.
    normalized = [re.sub(r":\d+ - Reference count:", ":ID - Reference count:", s) for s in issues]
    expected = [
        "ERROR: 2 resources still in use at exit.",
        "WARNING: 4 ObjectDB instances were leaked at exit (run with `--verbose` for details).",
        "Resource still in use: res://audio/ambience_civic_seam.wav (AudioStreamWAV)",
        "Resource still in use: res://audio/music_explore.wav (AudioStreamWAV)",
    ]
    for kind in ("AudioStreamWAV", "AudioStreamPlaybackWAV"):
        expected.extend([f"Leaked instance: {kind}:ID - Reference count: 1"] * 2)
    return sorted(normalized) == sorted(expected)


class Build:
    def __init__(self, out, editor):
        self.out = out
        self.editor = editor
        self.project = out / "src"
        self.game = self.project / "game"
        self.historical_leaks = set()
        self._log_lock = threading.Lock()

    def stage(self, archive):
        if archive:
            unpack_oracle(archive, self.project)
        else:
            self.game.mkdir(parents=True)
            for game_file in admitted_game_files():
                shutil.copyfile(game_file, self.game / game_file.name)
        inventory = {p.relative_to(self.project).as_posix(): digest(p)
                     for p in sorted(self.project.rglob("*")) if p.is_file()}
        (self.out / "sources.json").write_text(json.dumps(inventory, indent=2) + "\n",
                                               encoding="utf-8", newline="\n")
        return inventory

    def run(self, name, *command, timeout=2100, engine_log=None, historical_forced=False, expected_exit=0):
        print(name, flush=True)
        profile = self.out / "profiles" / name
        env = isolated_environment(profile)
        log = self.out / (name + ".log")
        start = time.monotonic()
        row = {"phase": name, "command": list(map(str, command)), "cwd": str(profile),
               "exit": None, "outcome": "failed"}
        try:
            with log.open("xb") as output:
                child = subprocess.run(command, cwd=profile, env=env, stdout=output,
                                       stderr=subprocess.STDOUT, timeout=timeout)
            row["exit"] = child.returncode
            text = log.read_text(encoding="utf-8", errors="replace")
            outputs = [text]
            if engine_log is not None:
                engine_text = engine_log.read_text(encoding="utf-8", errors="replace")
                if ENGINE["version"] not in engine_text:
                    raise ValueError(f"Expected engine version missing in {engine_log}")
                outputs.append(engine_text)
            if child.returncode != expected_exit:
                raise ValueError(f"Failed {name} (exit {child.returncode}, expected {expected_exit}). Inspect {log}")
            row["outcome"] = "passed"
            for output in outputs:
                issues = [line.strip() for line in output.splitlines()
                          if any(token in line for token in DIAGNOSTICS)]
                if issues:
                    if historical_forced and known_exit_defect(issues):
                        row["outcome"] = "historical_defect"
                        self.historical_leaks.add(name)
                        print(f"WF-01 historical forced-exit audio leak: {name}", flush=True)
                    else:
                        row["outcome"] = "failed"
                        raise ValueError(f"Unexpected diagnostic in {name}: {issues[0]}")
            return text
        except (subprocess.TimeoutExpired, OSError, ValueError) as error:
            row["error"] = str(error)
            if isinstance(error, subprocess.TimeoutExpired):
                row["outcome"] = "timeout"
            elif isinstance(error, OSError) and row["exit"] is None:
                row["outcome"] = "launch_error"
            raise
        finally:
            row["seconds"] = round(time.monotonic() - start, 3)
            row["log_sha256"] = digest(log) if log.is_file() else None
            if engine_log is not None and engine_log.is_file():
                row["engine_log_sha256"] = digest(engine_log)
            with self._log_lock, (self.out / "runs.jsonl").open("a", encoding="utf-8") as stream:
                print(json.dumps(row), file=stream)

    def export(self, title):
        commands = self.editor, "--headless", "--path", self.game
        self.run("import", *commands, "--import")
        directory = self.out / "Windows"
        directory.mkdir()
        binary = directory / (title + ".exe")
        self.run("export", *commands, "--export-release", "Windows", binary)
        verify(binary, ENGINE["binaries_sha256"]["windows_release_x86_64.exe"])
        pack = binary.with_suffix(".pck")
        if not pack.is_file() or not pack.stat().st_size:
            raise ValueError("Missing Windows release pack")
        return pack

    def shell(self):
        pack = self.export("Ultimate")
        smoke = ROOT / "tests" / "shell_smoke.gd"
        for target, options in (("source", ("--path", self.game)), ("pack", ("--main-pack", pack))):
            for action in ("accept", "cancel"):
                log = self.run(f"{target}-{action}", self.editor, "--headless", *options,
                               "--script", smoke, "--", action, timeout=20)
                if f"READY ultimate-v3 {action}" not in log:
                    raise ValueError(f"{target} quit before the shell was ready")
        return pack

    def shutdown_probes(self, pack, oracle):
        close_script = ROOT / "tests/check_shutdown.gd"
        commands = {"source": (self.editor, "--path", self.game),
                    "pack": (self.editor, "--main-pack", pack)}
        if sys.platform == "win32":
            commands["standalone"] = (pack.with_suffix(".exe"),)
        results = {}
        for target, command in commands.items():
            # Release templates ignore external scripts. Probe the executable directly.
            modes = ("forced",) if target == "standalone" else ("close", "forced")
            for mode in modes:
                name = f"{mode}-{target}"
                log = self.out / f"{name}-engine.log"
                args = ("--script", close_script) if mode == "close" else ("--quit-after", "8")
                text = self.run(name, *command, "--headless", "--verbose", "--log-file", log,
                                *args, timeout=20, engine_log=log,
                                historical_forced=oracle and mode == "forced")
                if mode == "close" and "WINDOW CLOSE " not in text:
                    raise ValueError(f"Window-close notification not delivered in {name}")
                results[name] = "historical_defect" if name in self.historical_leaks else "passed"
        return results

    def oracle(self):
        tools = self.project / "tools"
        self.run("inventory", sys.executable, tools / "architecture.py", "--inventory",
                 self.out / "oracle-inventory.json")
        pack = self.export("SurveillanceSurvivor")
        verify(pack, ORACLE["pack_sha256"])
        self.run("historical", sys.executable, tools / "parity.py", "--godot", self.editor,
                 "--godot-only", "--save", self.out / "legacy-traces")
        history = self.project / "evidence/signal/integration/replays.json"
        expected = json.loads(history.read_text(encoding="utf-8"))
        for name, options in (("source-replays", ()), ("pack-replays", ("--pack", pack))):
            dest = self.out / name
            self.run(name, sys.executable, tools / "signal_replay.py", "--godot", self.editor,
                     "--out", dest, *options)
            report = json.loads((dest / "verified.json").read_text(encoding="utf-8"))
            target = expected | {"pack": digest(pack) if options else None, "godot": digest(self.editor)}
            if report != target:
                raise ValueError(f"{name} differs from archived replay evidence")
            rows = json.dumps(report["results"], sort_keys=True, separators=(",", ":")).encode()
            if hashlib.sha256(rows).hexdigest() != ORACLE["results_sha256"]:
                raise ValueError(f"{name} failed pinned result integrity")
        return pack


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("oracle", "shell"))
    parser.add_argument("--engine", type=Path, required=True, help="Local Godot distribution cache")
    parser.add_argument("--source", type=Path, help="Pinned SS-godot GitHub ZIP, oracle only")
    parser.add_argument("--out", type=Path, required=True, help="Fresh private output directory")
    args = parser.parse_args()
    if (args.mode == "oracle") != bool(args.source):
        parser.error("Provide --source only for oracle mode")
    try:
        out = args.out.resolve()
        if out.exists():
            parser.error(f"Output already exists: {out}")
        if out.is_relative_to(args.engine.resolve()) or out.is_relative_to(ROOT / "game"):
            parser.error("Use an output directory outside the engine cache and game")
        if args.source:
            verify(args.source, ORACLE["source_zip_sha256"])
        else:
            admitted_game_files()
        host = {"win32": "windows", "linux": "linux"}.get(sys.platform)
        if not host:
            parser.error("Headless verification requires Windows or Linux x86_64")
        interpreter = inspect_interpreter()
        for name in (ENGINE[host], ENGINE["exports"]):
            verify(args.engine / name, ENGINE["archives_sha512"][name])
        out.mkdir(parents=True)
        build = Build(out, portable_engine(args.engine, out, host))
        if build.run("version", build.editor, "--version").strip() != ENGINE["version"]:
            raise ValueError("Godot reported an unexpected editor version")
        sources = build.stage(args.source)
        pack = build.oracle() if args.source else build.shell()
        shutdown = build.shutdown_probes(pack, oracle=bool(args.source))
        for path, sha in sources.items():
            verify(build.project / path, sha)
        receipt = {"mode": args.mode, "platform": platform.platform(), "machine": platform.machine(),
                   "python": sys.version, "interpreter": interpreter, "godot": ENGINE["version"],
                   "editor_sha256": digest(build.editor),
                   "shutdown": shutdown, "verified_source_files": len(sources),
                   "inventory_sha256": digest(out / "sources.json"),
                   "lock_sha256": digest(ROOT / "contracts/build-lock.json"),
                   "runner_sha256": digest(Path(__file__)),
                   "pack_sha256": digest(pack), "exe_sha256": digest(pack.with_suffix(".exe"))}
        if args.source:
            verify(args.source, ORACLE["source_zip_sha256"])
            receipt.update(oracle_commit=ORACLE["commit"], source_zip_sha256=ORACLE["source_zip_sha256"],
                           results_sha256=ORACLE["results_sha256"])
        (out / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
        print("Verified", args.mode, receipt["pack_sha256"], interpreter["status"])
    except (ValueError, OSError, zipfile.BadZipFile, subprocess.TimeoutExpired) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
