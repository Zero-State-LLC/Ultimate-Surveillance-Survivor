"""Exercise the exported archive with a valid noncanonical Linux data directory."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def exercise(editor, pack):
    with tempfile.TemporaryDirectory() as scratch:
        base = Path(scratch)
        (base / "parent").mkdir()
        (base / "generation-99").mkdir()
        home = base / "parent" / ".." / "private profile 夜"
        home.mkdir()
        env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(home),
                   XDG_CONFIG_HOME=str(home), XDG_CACHE_HOME=str(home))
        for script, marker in [("access/title.gd", "PASS title options"), ("archive/storage.gd", "PASS storage")]:
            data = home / Path(script).stem
            data.mkdir()
            env["XDG_DATA_HOME"] = str(data)
            result = subprocess.run([editor, "--headless", "--main-pack", pack.resolve(),
                                     "--script", Path(__file__).resolve().parents[1] / script,
                                     "--", "--home"], env=env, cwd=base, timeout=60,
                                    capture_output=True, text=True)
            log = result.stdout + result.stderr
            if result.returncode or "ERROR:" in log or marker not in log.splitlines():
                raise SystemExit(f"{script} failed in indirect data directory\n{log}")
            if not list(data.glob("*/ultimate-v3/generation-*/profile")):
                raise SystemExit("Profile written outside requested data directory")
        if not (base / "generation-99").is_dir():
            raise SystemExit("Working directory was mistaken for a profile")
    print("PASS noncanonical profile persistence and recovery")


if __name__ == "__main__":
    exercise(sys.argv[1], Path(sys.argv[2]))
