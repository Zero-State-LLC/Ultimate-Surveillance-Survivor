"""Build a separate engineering course from public sources, never the historical game."""
import argparse
import json
from pathlib import Path
import platform
import shutil
import sys
import zipfile

if __package__:
    from . import verify_build as vb
    from .check_platforms import PRESETS
else:
    import verify_build as vb
    from check_platforms import PRESETS

ROOT = vb.ROOT
FINISH = 'PASS relay ["6c0259908a18094548dd6f43246d8b19c6b853d95cf986fd458535e4d1b55eb1", 3359, [54, 907, 1725, 2541, 3359]]'
DISTRICT = ("atmosphere.gd", "city.gd", "courier.gd", "frontage.gd", "residency.gd", "stream.gd",
            "cover.gdshader", "frontage.gdshader", "pavement.gdshader", "shore.gdshader")
RELAY = ("main.gd", "cues.gd", "route.gd", "overlay.gd")


def stage(game):
    modules = [p for p in vb.admitted_game_files()
               if p.suffix == ".gd" and p.name != "main.gd"]
    modules.extend(ROOT / "lab/districts" / x for x in DISTRICT)
    modules.extend(ROOT / "lab/relay" / x for x in RELAY)
    files = modules + [p.with_name(p.name + ".uid") for p in modules]
    files.extend([ROOT / "lab/relay/project.godot", ROOT / "lab/relay/main.tscn",
                  ROOT / "game/export_presets.cfg"])
    sources = {}
    game.mkdir(parents=True)
    for p in files:
        if p.resolve() != p or not p.is_file() or p.stat().st_nlink != 1 or (game / p.name).exists():
            raise ValueError(f"Unexpected or duplicate input for {p.name}")
        sources[p.relative_to(ROOT).as_posix()] = vb.digest(p)
        shutil.copyfile(p, game / p.name)
    presets = game / "export_presets.cfg"
    with presets.open("ab") as stream:
        stream.write(PRESETS.split("[preset.2]")[0].encode())
    return sources


def exercise(build, pack, linux_pack):
    claimed = {}
    for label, args in (("source", ("--path", build.game)), ("windows", ("--main-pack", pack)),
                        ("linux", ("--main-pack", linux_pack))):
        for task, test, expected in [
            ("stream", "districts/stream_test.gd", "PASS resident world"),
            ("route", "relay/test_route.gd", FINISH),
            ("controls", "relay/test_controls.gd", "PASS relay controls"),
        ]:
            name = f"{label}-{task}"
            log = build.out / f"{name}-engine.log"
            output = build.run(name, build.editor, "--headless", *args, "--log-file", log,
                               "--script", ROOT / "tests" / test, engine_log=log, timeout=60)
            if output.splitlines().count(expected) != 1 or "FAIL " in output:
                raise ValueError(f"Missing {label} proof for {task}")
            claimed[name] = expected
    return claimed


def build_relay(cache, out):
    host = {"win32": "windows", "linux": "linux"}.get(sys.platform)
    if not host or platform.machine().lower() not in {"x86_64", "amd64"}:
        raise ValueError("Requires a Windows or Linux x86_64 host")
    if out.is_relative_to(cache) or out.is_relative_to(ROOT / "game") or out.is_relative_to(ROOT / "lab"):
        raise ValueError("Keep the build outside input directories")
    if out.exists():
        raise ValueError("Choose a new build directory")
    vb.inspect_interpreter()
    engine = vb.ENGINE
    for key in (host, "exports"):
        vb.verify(cache / engine[key], engine["archives_sha512"][engine[key]])
    out.mkdir(parents=True)
    editor = vb.portable_engine(cache, out, host)
    build = vb.Build(out, editor)
    if build.run("version", editor, "--version").strip() != engine["version"]:
        raise ValueError("Wrong Godot version")
    templates = editor.parent / "editor_data/export_templates" / engine["templates"]
    template = templates / "linux_release.x86_64"
    with zipfile.ZipFile(cache / engine["exports"]) as z:
        vb.extract(z, "templates/linux_release.x86_64", template)
    if host == "linux":
        template.chmod(0o700)
    sources = stage(build.game)
    pack = build.export("CivicRelay")
    linux = out / "Linux/CivicRelay.x86_64"
    linux.parent.mkdir()
    build.run("export-linux", editor, "--headless", "--path", build.game,
              "--export-release", "Linux", linux, timeout=120)
    vb.verify(linux, vb.digest(template))
    other = linux.with_suffix(".pck")
    checks = exercise(build, pack, other)
    native = linux if host == "linux" else pack.with_suffix(".exe")
    log = out / "standalone-engine.log"
    build.run("standalone", native, "--headless", "--verbose", "--log-file", log,
              "--quit-after", "25", timeout=45, engine_log=log)
    native_log = log.read_text(encoding="utf8")
    if "READY Civic Relay " not in native_log or "Completed load for: 'res://main.tscn'" not in native_log:
        raise ValueError("Native relay scene did not load")
    for rel, digest in sources.items():
        vb.verify(ROOT / rel, digest)
        if Path(rel).name != "export_presets.cfg":
            vb.verify(build.game / Path(rel).name, digest)
    report = dict(host=host, godot=engine["version"], sources=sources,
                  driver=vb.digest(Path(__file__)), windows=vb.digest(pack), linux=vb.digest(other),
                  native_binary=vb.digest(native), standalone_title=True, tests=checks)
    (out / "relay.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8", newline="\n")
    print("PASS relay source, Windows PCK, Linux PCK and standalone", host, report["windows"], report["linux"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", required=True, type=Path, help="Directory with the two locked archives")
    parser.add_argument("--out", required=True, type=Path, help="Fresh staging directory")
    args = parser.parse_args()
    build_relay(args.engine.resolve(), args.out.resolve())
