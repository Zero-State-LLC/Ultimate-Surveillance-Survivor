"""Check native startup and cross-exports. No device is admitted by this probe."""
import argparse
import json
import platform
import plistlib
import subprocess
import sys
import zipfile
from pathlib import Path

if __package__:
    from . import verify_build as vb
else:
    import verify_build as vb


PRESETS = """
[preset.1]
name="Linux"
platform="Linux"
runnable=false
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
script_export_mode=2

[preset.1.options]
binary_format/embed_pck=false
binary_format/architecture="x86_64"
debug/export_console_wrapper=0
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false

[preset.2]
name="macOS"
platform="macOS"
runnable=false
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
script_export_mode=2

[preset.2.options]
application/bundle_identifier="com.zerostate.ultimate.lab"
application/architecture="universal"
codesign/codesign=0
notarization/notarization=0
"""


def matrix(host, phases):
    """Classify fresh observations only when all required jobs ran exactly once."""
    if host not in {"windows", "linux"}:
        raise ValueError("No native startup driver for this host")
    required = {"version", "import", "export", "export-Linux", "import-macOS", "export-macOS",
                "close-source", "close-pack", "forced-source", "forced-pack",
                "linux-standalone" if host == "linux" else "forced-standalone"}
    required.update(f"{target}-{action}" for target in ("source", "pack", "linux", "macos")
                    for action in ("accept", "cancel"))
    if {p["phase"] for p in phases} != required or len(phases) != len(required):
        raise ValueError("Mismatched platform run phases")
    if any(p["outcome"] != "passed" or p["exit"] != 0 for p in phases):
        raise ValueError("Failed platform probe")
    return {"windows": "headless-startup" if host == "windows" else "cross-export",
            "linux": "headless-startup" if host == "linux" else "cross-export",
            "macos": "cross-export", "iphone": "unsupported"}


def export_probes(build, cache, host):
    engine = vb.ENGINE
    archive = cache / engine["exports"]
    templates = build.editor.parent / "editor_data" / "export_templates" / engine["templates"]
    with zipfile.ZipFile(archive) as z:
        for name in ("linux_release.x86_64", "macos.zip"):
            vb.extract(z, "templates/" + name, templates / name)
        iphone = z.getinfo("templates/ios.zip")
    if host == "linux":
        (templates / "linux_release.x86_64").chmod(0o700)
    preset = build.game / "export_presets.cfg"
    saved = preset.read_bytes()
    config = build.game / "project.godot"
    original = config.read_bytes()
    linux = build.out / "Ultimate.x86_64"
    mac = build.out / "Ultimate.zip"
    try:
        preset.write_bytes(saved + PRESETS.encode())
        for target, path in (("Linux", linux), ("macOS", mac)):
            if target == "macOS":
                # The universal template needs ASTC import for Apple silicon.
                replacement = b"[rendering]\ntextures/vram_compression/import_etc2_astc=true"
                config.write_bytes(original.replace(b"[rendering]", replacement))
                build.run("import-macOS", build.editor, "--headless", "--path", build.game, "--import")
            build.run("export-" + target, build.editor, "--headless", "--path", build.game,
                      "--export-release", target, path, timeout=120)
    finally:
        config.write_bytes(original)
        preset.write_bytes(saved)
    vb.verify(linux, vb.digest(templates / "linux_release.x86_64"))
    mac_pack = build.out / "Ultimate-mac.pck"
    with zipfile.ZipFile(mac) as z:
        (plist,) = [p for p in z.namelist() if p.endswith(".app/Contents/Info.plist")]
        info = plistlib.loads(z.read(plist))
        if info.get("CFBundleIdentifier") != "com.zerostate.ultimate.lab":
            raise ValueError("Wrong macOS bundle identity")
        base = plist.removesuffix("Info.plist")
        with z.open(base + "MacOS/" + info["CFBundleExecutable"]) as binary:
            # Read the universal binary header without extracting an executable.
            header = binary.read(48)
            arch = {int.from_bytes(header[n:n + 4], "big") for n in (8, 28)}
            if header[:8].hex() != "cafebabe00000002" or arch != {0x01000007, 0x0100000C}:
                raise ValueError("Expected both x86_64 and arm64 in the macOS template")
        (asset,) = [p for p in z.namelist() if p.startswith(base + "Resources/") and p.endswith(".pck")]
        vb.extract(z, asset, mac_pack)
        if z.testzip():
            raise ValueError("Broken macOS export")
    packs = {"linux": linux.with_suffix(".pck"), "macos": mac_pack}
    for target, pack in packs.items():
        for action in ("accept", "cancel"):
            output = build.run(target + "-" + action, build.editor, "--headless", "--main-pack", pack,
                               "--script", vb.ROOT / "tests/shell_smoke.gd", "--", action, timeout=20)
            if "READY ultimate-v3 " + action not in output:
                raise ValueError("Missing title from " + target)
    if host == "linux":
        log = build.out / "linux-engine.log"
        build.run("linux-standalone", linux, "--headless", "--verbose", "--log-file", log,
                  "--quit-after", "8", timeout=20, engine_log=log)
    return dict(ios_template_bytes=iphone.file_size, linux_sha256=vb.digest(linux),
                macos_architectures=["arm64", "x86_64"],
                macos_zip_sha256=vb.digest(mac), macos_template_sha256=vb.digest(templates / "macos.zip"),
                pack_sha256={name: vb.digest(p) for name, p in packs.items()})


def probe(cache, out):
    host = {"win32": "windows", "linux": "linux"}.get(sys.platform)
    if not host or platform.machine().lower() not in ("amd64", "x86_64"):
        raise ValueError("Use a Windows or Linux x86_64 host")
    if out.is_relative_to(cache) or out.is_relative_to(vb.ROOT / "game"):
        raise ValueError("Use an isolated output directory")
    vb.admitted_game_files()
    engine = vb.ENGINE
    for name in (engine[host], engine["exports"]):
        vb.verify(cache / name, engine["archives_sha512"][name])
    interpreter = vb.inspect_interpreter()
    out.mkdir(parents=True)
    build = vb.Build(out, vb.portable_engine(cache, out, host))
    if build.run("version", build.editor, "--version").strip() != engine["version"]:
        raise ValueError("Wrong editor")
    sources = build.stage(None)
    pack = build.shell()
    shutdown = build.shutdown_probes(pack, oracle=False)
    result = export_probes(build, cache, host)
    for path, sha in sources.items():
        vb.verify(build.project / path, sha)
    runs = [json.loads(line) for line in (out / "runs.jsonl").read_text(encoding="utf8").splitlines()]
    result["pack_sha256"]["windows"] = vb.digest(pack)
    result.update(host=host, platform=platform.platform(), machine=platform.machine(),
                  interpreter=interpreter, godot=engine["version"], shutdown=shutdown,
                  lock_sha256=vb.digest(vb.ROOT / "contracts/build-lock.json"),
                  windows_sha256=vb.digest(pack.with_suffix(".exe")), inventory_sha256=vb.digest(out / "sources.json"),
                  runner_sha256=vb.digest(Path(__file__)), editor_sha256=vb.digest(build.editor),
                  smoke_sha256=vb.digest(vb.ROOT / "tests/shell_smoke.gd"),
                  build_sha256=vb.digest(Path(vb.__file__)), evidence=matrix(host, runs),
                  phases=[{k: v for k, v in r.items() if k not in ("cwd", "command")} for r in runs])
    (out / "platforms.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf8", newline="\n")
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", type=Path, required=True, help="Pinned U-01 archive cache")
    parser.add_argument("--out", type=Path, required=True, help="New isolated output directory")
    args = parser.parse_args()
    try:
        probe(args.engine.resolve(), args.out.resolve())
    except (OSError, ValueError, KeyError, subprocess.TimeoutExpired, zipfile.BadZipFile) as error:
        parser.error(str(error))
