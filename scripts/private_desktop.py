"""Build a local Windows engineering review ZIP from locked, re-exported study data."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
import zipfile

if __package__:
    from . import verify_encounter as study
else:
    import verify_encounter as study

vb = study.vb
MEMBERS = frozenset({"CivicPulse.exe", "CivicPulse.pck", "Tutorial.cmd", "Operations.cmd",
                     "README.txt", "Godot-notices.json", "provenance.json"})
TEMPLATE = "windows_release_x86_64.exe"


def write_zip(path, files):
    if set(files) != MEMBERS:
        raise ValueError("Review member allowlist mismatch")
    with zipfile.ZipFile(path, "x") as archive:
        for name in sorted(files):
            info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            archive.writestr(info, files[name])
    return {name: sha256(data).hexdigest() for name, data in files.items()}


def verify_zip(path, expected):
    with zipfile.ZipFile(path) as archive:
        if (set(expected) != MEMBERS or archive.namelist() != sorted(MEMBERS)
                or archive.comment or archive.infolist()[0].header_offset):
            raise ValueError("Unexpected ZIP member or metadata")
        for entry in archive.infolist():
            if (entry.compress_type != zipfile.ZIP_STORED or entry.extra or entry.comment
                    or entry.external_attr != 0o100644 << 16):
                raise ValueError("Unexpected ZIP entry type")
            with archive.open(entry) as stream:
                digest = sha256()
                for block in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(block)
            if digest.hexdigest() != expected[entry.filename]:
                raise ValueError(f"Unexpected payload for {entry.filename}")


def check_record(record, clean, rebuilt):
    """Compare against independent inputs. Never run or package the supplied record."""
    def hashes(directory):
        result = {}
        for path in directory.iterdir():
            if path.name == ".godot" and path.is_dir() and not path.is_symlink():
                continue
            if not path.is_file() or path.resolve() != path or path.stat().st_nlink != 1:
                raise ValueError("Unexpected source entry")
            result[path.name] = vb.digest(path)
        return result

    if hashes(record / "game") != hashes(clean):
        raise ValueError("Recorded inputs differ from admitted encounter sources")
    for target in ("Windows.pck", "Linux.pck"):
        pack = record / target
        if pack.resolve() != pack or not pack.is_file() or pack.stat().st_nlink != 1:
            raise ValueError("Unexpected recorded pack")
        vb.verify(pack, vb.digest(rebuilt))


def run(editor, workspace, label, *args, exporting=False):
    home = workspace / label
    home.mkdir()
    # Avoid inheriting editor plugins, profiles and build credentials.
    env = {"PATH": os.defpath, "LANG": "C.UTF-8", "HOME": str(home)}
    result = subprocess.run([editor, "--headless", *args], cwd=workspace, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8",
                            timeout=240, check=True)
    output = result.stdout
    # The sandbox may deny the editor's local project-manager listener.
    # Report these diagnostics explicitly. No exceptions for runtime errors.
    if exporting:
        for line in ('ERROR: Condition "_sock == -1" is true. Returning: FAILED\n   at: _inet_open (drivers/unix/net_socket_unix.cpp:288)',
                     'ERROR: Condition "err != OK" is true. Returning: ERR_CANT_CREATE\n   at: listen (core/io/tcp_server.cpp:56)'):
            if line in output:
                print(label, line)
                output = output.replace(line, "")
    if vb.ENGINE["version"] not in output or any(message in output for message in vb.DIAGNOSTICS):
        raise ValueError(f"Godot failed during {label}: {output[-1500:]}")
    return output


def clean_export(editor, record, work):
    evidence = json.loads((vb.ROOT / "docs/evidence/u23/linux.json").read_text())
    if evidence["godot"] != vb.ENGINE["version"]:
        raise ValueError("Godot version pin mismatch")
    vb.verify(editor, evidence["editor_sha256"])
    game = work / "game"
    sources = study.stage(game)
    pack = work / "rebuilt.pck"
    run(editor, work, "import", "--path", game, "--import", exporting=True)
    output = run(editor, work, "export", "--path", game, "--export-pack", "Windows", pack, exporting=True)
    if "savepack" not in output:
        raise ValueError("No pack export logged")
    check_record(record, game, pack)
    for rel, digest in sources.items():
        vb.verify(vb.ROOT / rel, digest)
        if not rel.endswith("export_presets.cfg"):
            vb.verify(game / study.staged_name(rel), digest)
    return sources, pack


def launcher(mode):
    if mode not in ("tutorial", "operations"):
        raise ValueError("Unsupported launcher")
    return ('@echo off\r\nsetlocal DisableDelayedExpansion\r\n'
            f'"%~dp0CivicPulse.exe" -- --{mode}\r\n').encode("ascii")


README = """Ultimate Surveillance Survivor | Civic Pulse
Zero State LLC | Local engineering review only

Keep this unsigned Windows x64 study private. Release rights, human review,
Windows GPU and physical controller qualification remain pending.

Check the ZIP against the accompanying SHA-256 file. Extract all files into
a new folder. Keep the previous build intact for rollback. Open CivicPulse.exe
for the title, Tutorial.cmd for the guided route or Operations.cmd for the operation picker. Use Enter
or controller A to begin and Esc or Start to pause. No network is required.

Developer command lines from the extracted folder
  CivicPulse.exe -- --tutorial
  CivicPulse.exe -- --operations

Close all copies before switching builds. Back up the entire local profile
folder before testing and restore that copy with the previous build if needed.
  %APPDATA%\\ultimate-encounter-test\\ultimate-v3

See provenance.json for project originals, usage limits and exact build inputs.
Godot Engine and third-party notices are in Godot-notices.json.
"""


def notices(editor, work):
    script = work / "notices.gd"
    script.write_text("""extends SceneTree
func _initialize():
    var file := FileAccess.open("user://notices.json", FileAccess.WRITE)
    var data := {"engine": Engine.get_license_text(), "components": Engine.get_copyright_info(),
        "licenses": Engine.get_license_info()}
    file.store_string(JSON.stringify(data, "  ", true))
    file.close()
    quit()
""", encoding="utf8")
    run(editor, work, "notices", "--script", script)
    notice, = (work / "notices").rglob("notices.json")
    raw = notice.read_bytes()
    info = json.loads(raw)
    if not info["engine"] or not info["components"] or not info["licenses"]:
        raise ValueError("Missing Godot notices")
    return raw


def payload(editor, template, record, work):
    pin = vb.ENGINE["binaries_sha256"][TEMPLATE]
    vb.verify(template, pin)
    sources, pack = clean_export(editor, record, work)
    assets = study.procedural_assets(sources)
    files = {
        "CivicPulse.exe": template.read_bytes(), "CivicPulse.pck": pack.read_bytes(),
        "Godot-notices.json": notices(editor, work),
        "README.txt": README.replace("\n", "\r\n").encode("utf8"),
        "Tutorial.cmd": launcher("tutorial"), "Operations.cmd": launcher("operations"),
    }
    hashes = {name: sha256(data).hexdigest() for name, data in files.items()}
    if hashes["CivicPulse.exe"] != pin:
        raise ValueError("Release template changed during build")
    provenance = {
        "scope": "Private local engineering review only. No release or redistribution.",
        "assets": assets, "source_sha256": sources, "payload_sha256": hashes,
        "engine": {"origin": vb.ENGINE["origin"] + vb.ENGINE["exports"],
                   "version": vb.ENGINE["version"], "editor_sha256": vb.digest(editor),
                   "template": TEMPLATE, "license": "MIT", "notices": "Godot-notices.json"},
        "generated_presets_sha256": vb.digest(work / "game/export_presets.cfg"),
        "tooling_sha256": {rel: vb.digest(vb.ROOT / rel) for rel in (
            "contracts/build-lock.json", "scripts/private_desktop.py", "scripts/verify_build.py",
            "scripts/verify_encounter.py", "scripts/verify_relay.py", "scripts/check_platforms.py",
            "tests/contact/check.gd")},
    }
    files["provenance.json"] = (json.dumps(provenance, sort_keys=True, indent=2) + "\n").encode()
    return files


def smoke(editor, work, extracted):
    replay = vb.ROOT / "tests/contact/check.gd"
    reference = None
    for label, args in (("source", ("--path", work / "game")),
                        ("packed", ("--main-pack", extracted / "CivicPulse.pck"))):
        observed = []
        for mode in ("home", "tutorial", "operations"):
            output = run(editor, work, label + mode, *args, "--quit-after", "10", "--", "--" + mode)
            ready, = re.findall(r"^READY Civic Pulse [a-f0-9]{64}$", output, re.MULTILINE)
            if mode == "home" and "HOME Residential Wedge" not in output:
                raise ValueError("Missing title")
            observed.append(ready)
        output = run(editor, work, label + "replay", *args, "--script", replay)
        observed.extend(study.evidence("contact", "Contact failures 0", output))
        if reference is not None and observed != reference:
            raise ValueError("Source and extracted pack disagree")
        reference = observed
    print("PASS offline source and Unicode path ZIP smoke, tutorial, operations", reference[-1])


def build(record, editor, template, out):
    if out.exists() or out.is_relative_to(vb.ROOT):
        raise ValueError("Choose an unused output directory outside the repository")
    with TemporaryDirectory() as temp:
        work = Path(temp)
        files = payload(editor, template, record, work)
        archive = work / "CivicPulse-Windows-x64.zip"
        expected = write_zip(archive, files)
        verify_zip(archive, expected)
        extracted = work / "Civic review 夜"
        with zipfile.ZipFile(archive) as package:
            package.extractall(extracted)
        smoke(editor, work, extracted)
        digest = vb.digest(archive)
        out.mkdir(parents=True)
        shutil.copyfile(archive, out / archive.name)
        vb.verify(out / archive.name, digest)
        (out / (archive.name + ".sha256")).write_text(f"{digest}  {archive.name}\n", encoding="ascii")
        print("PASS private Windows template and data ZIP", digest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", type=Path, required=True, help="Staged game/, Windows.pck and Linux.pck")
    parser.add_argument("--godot", type=Path, required=True, help="Locked Linux x86_64 editor")
    parser.add_argument("--template", type=Path, required=True, help=TEMPLATE)
    parser.add_argument("--out", type=Path, required=True, help="Unused directory outside the repository")
    args = parser.parse_args()
    build(args.record.resolve(), args.godot.resolve(), args.template.resolve(), args.out.resolve())
