"""Use absolute paths to a separate checkout, Blender and Godot. Run outside both repos."""
import hashlib
import os
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
earth, blender, godot = (Path(arg).resolve(strict=True) for arg in sys.argv[1:])
subprocess.run([sys.executable, here / "inventory.py", earth], check=True)
for exe in [blender, godot]:
    print(exe.name, hashlib.sha256(exe.read_bytes()).hexdigest())
expected = None
for case in ["base", "repeat", "negative"]:
    with tempfile.TemporaryDirectory(dir=".") as tmp:
        root = Path(tmp).resolve()
        profile = root / "profile"
        profile.mkdir()
        env = os.environ.copy()
        for var in ["APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "BLENDER_USER_CONFIG",
                    "BLENDER_USER_SCRIPTS", "BLENDER_USER_DATAFILES"]:
            env[var] = str(profile)
        (root / "project.godot").write_text('config_version=5\n[application]\nconfig/name="WF02 isolated geometry"\n')
        shutil.copyfile(here / "roundtrip.gd", root / "roundtrip.gd")
        print("Case", case, flush=True)
        subprocess.run([blender, "--background", "--factory-startup", "--disable-autoexec",
                        "--offline-mode", "--python-exit-code", "1", "--python", here / "box.py",
                        "--", earth], cwd=root, env=env, check=True, timeout=90)
        box = root / "earth.glb"
        if case == "negative":
            # The pinned fixture contains exactly 12 little-endian 126.0f values.
            raw = box.read_bytes()
            marker = struct.pack("<f", 126)
            if raw.count(marker) != 12:
                raise ValueError("unexpected control fixture")
            box.write_bytes(raw.replace(marker, struct.pack("<f", 125)))
        result = subprocess.run([godot, "--headless", "--path", ".", "--script", "res://roundtrip.gd"],
                                cwd=root, env=env, capture_output=True, text=True, timeout=60)
        print(result.stdout.strip(), result.stderr.strip(), "exit", result.returncode)
        negative = case == "negative"
        if (result.returncode != int(negative) or result.stdout.count("valid=true") != 2 - int(negative)
                or result.stdout.count("valid=false") != int(negative)
                or not result.stdout.strip().endswith("valid=true") or result.stderr.strip()):
            raise RuntimeError("unexpected Godot result")
        pair = [f.read_bytes() for f in [box, root / "godot.glb"]]
        print("GLB byte lengths", *map(len, pair))
        if case == "repeat" and pair != expected:
            raise RuntimeError("repeat GLB changed")
        expected = pair
