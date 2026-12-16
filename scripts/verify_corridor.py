"""Private U-02 lab. Keeps the separately pinned oracle outside the game and build."""
import argparse
import json
import shutil
import sys
from pathlib import Path

from verify_build import (Build, ENGINE, ORACLE, ROOT, digest, inspect_interpreter,
                          portable_engine, verify)

TAPE = "8449c81e8795f60525c7701eee48e59d29a169ec1d0962dbe5bd99b40b97068f"
SCRIPTS = ("adapter", "main", "street", "models", "cast", "motion", "overlay")
# Cast geometry is rebuilt by art/blender/build_cast.py. The import settings travel with it.
ASSETS = ("courier.glb", "hostiles.glb")
PROJECT = {"project.godot", "export_presets.cfg", "main.tscn"} | {
    name + suffix for name in SCRIPTS for suffix in (".gd", ".gd.uid")
} | {name + suffix for name in ASSETS for suffix in ("", ".import")}
TESTS = ROOT / "tests/corridor"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for option in ("engine", "oracle", "tape", "out"):
        parser.add_argument("--" + option, type=Path, required=True)
    parser.add_argument("--capture", action="store_true", help="Windows only. Requires a Vulkan desktop.")
    a = parser.parse_args()
    out, cache, oracle, tape = (v.resolve() for v in (a.out, a.engine, a.oracle, a.tape))
    source = ROOT / "lab/corridor"
    host = {"win32": "windows", "linux": "linux"}.get(sys.platform)
    if not host or (a.capture and host != "windows"):
        parser.error("Unsupported host or capture target")
    if out.exists() or any(out.is_relative_to(p.resolve()) for p in (source, ROOT / "game", cache)):
        parser.error("Use a fresh directory outside the projects and engine cache")
    interpreter = inspect_interpreter()
    verify(oracle, ORACLE["pack_sha256"])
    verify(tape, TAPE)
    for name in (ENGINE[host], ENGINE["exports"]):
        verify(cache / name, ENGINE["archives_sha512"][name])
    manifest = {}
    for name in sorted(PROJECT):
        item = source / name
        if (not item.is_file() or item.resolve() != item or item.stat().st_nlink != 1):
            parser.error("Missing or linked input " + name)
        manifest[name] = digest(item)
    out.mkdir(parents=True)
    build = Build(out, portable_engine(cache, out, host))
    if build.run("version", build.editor, "--version").strip() != ENGINE["version"]:
        raise ValueError("Editor revision mismatch")
    build.game.mkdir(parents=True)
    for name in manifest:
        shutil.copyfile(source / name, build.game / name)
    project = ("--path", build.game)
    build.run("import", build.editor, "--headless", *project, "--import")
    exe = out / "Windows" / "UltimateCorridor.exe"
    exe.parent.mkdir()
    build.run("export", build.editor, "--headless", *project, "--export-release", "Windows Desktop", exe)
    pack = exe.with_suffix(".pck")
    verify(exe, ENGINE["binaries_sha256"]["windows_release_x86_64.exe"])
    for name, sha in manifest.items():
        verify(build.game / name, sha)

    replays = []
    for kind, args in (("source", project), ("pack", ("--main-pack", pack))):
        for case, marker, params in (
            ("street_test", "PASS street", ()),
            ("cast", "PASS U-02 cast", (oracle,)),
            ("warnings", "PASS warnings and retained events", (oracle,)),
            ("controls", "PASS controls", ("--oracle", oracle)),
            ("replay", "PASS oracle admission", (oracle, tape)),
        ):
            text = build.run(kind + "-" + case, build.editor, "--headless", *args, "--script",
                             TESTS / (case + ".gd"), "--", *params, timeout=240)
            if marker not in text or "FAIL " in text:
                raise ValueError(f"Missing {kind} {case} result")
            if case == "replay":
                replays.append([json.loads(line) for line in text.splitlines() if line.startswith("{")])
    if replays[0] != replays[1] or len(replays[0]) != 3:
        raise ValueError("Require three matching complete source and pack replays")

    captures = {}
    if a.capture:
        for key, extra in (("high", ()), ("performance", ("--performance",))):
            directory = out / key
            build.run(key, exe, "--audio-driver", "Dummy", "--accessibility-driver", "Dummy",
                      "--log-file", out / (key + "-engine.log"), "--", "--oracle", oracle,
                      "--capture", directory, "--tape-file", tape, *extra,
                      engine_log=out / (key + "-engine.log"), timeout=180)
            checked = build.run("check-" + key, sys.executable, "-B", TESTS / "check_capture.py", directory, key)
            captures[key] = json.loads(checked)
    verify(oracle, ORACLE["pack_sha256"])
    verify(tape, TAPE)
    result = {"source": manifest, "interpreter": interpreter, "editor": digest(build.editor),
              "exe": digest(exe), "pack": digest(pack), "oracle": digest(oracle),
              "tape": TAPE, "runs_per_target": replays[0], "captures": captures}
    (out / "receipt.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print("PASS U-02 lab", result["pack"], list(captures))


if __name__ == "__main__":
    main()
