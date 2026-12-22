"""#27 A11. Separate processes and disposable profiles for rollback and recovery."""
import argparse
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile


def run(editor, project, scratch):
    home = scratch / "profile 夜"
    home.mkdir()
    user = home / "ultimate-encounter-test"
    env = dict(os.environ, USS_RECORD_FIXTURE=str(user))
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME",
                "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "TMP", "TEMP", "TMPDIR"):
        env[key] = str(home)
    game = "--path" if project.is_dir() else "--main-pack"
    script = Path(__file__).with_name("storage.gd").resolve()

    def step(label, *flags):
        cmd = [editor, "--headless", game, project, "--script", script, "--", *flags, label]
        result = subprocess.run(cmd, cwd=scratch, env=env, timeout=60, capture_output=True,
                                text=True, encoding="utf-8", errors="replace")
        text = result.stdout + result.stderr
        print(text, flush=True)
        if result.returncode or "ERROR:" in text or f"PASS {label} " not in text:
            raise RuntimeError(f"{label} failed")

    def snapshot(root, version):
        files = {p.relative_to(root):p.read_bytes() for p in root.rglob("profile")}
        if not files or not all(body.startswith(version + b":") for body in files.values()):
            raise ValueError("Wrong save version")
        return {str(p):hashlib.sha256(body).hexdigest() for p, body in files.items()}

    legacy, civic = user / "ultimate-v3", user / "ultimate-v3-civic"
    step("legacy")
    before = snapshot(legacy, b"uss-save-001")
    step("civic", "--civic-seam", "--density")
    snapshot(civic, b"uss-save-002")
    step("legacy-read", "--density")

    # Leave a partial staging file as if the prior writer never reached rename.
    orphan = civic / "stage-999999-10-1"
    orphan.mkdir()
    (orphan / "profile").write_bytes(b"uss-save-002:2\nincomplete")
    step("civic-read", "--civic-seam")
    step("civic-interrupt", "--civic-seam")
    primary = civic / "generation-2" / "profile"
    if not primary.is_file():
        raise ValueError("Missing second generation")
    primary.write_bytes((legacy / "generation-1" / "profile").read_bytes())
    step("civic-recover", "--civic-seam")
    step("civic-read", "--civic-seam")
    step("civic-read", "--civic-seam")
    for generation in [1, 3]:
        target = civic / f"generation-{generation}" / "profile"
        if not target.is_file():
            raise ValueError("Missing recovered generation")
        target.write_bytes(b"corrupt")
    step("civic-invalid", "--civic-seam")
    step("legacy-read")
    if snapshot(legacy, b"uss-save-001") != before:
        raise ValueError("Rollback changed legacy saves or backups")
    print("PASS Civic rollback, staged interruption, backup and recovery", before)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("editor", type=Path)
    parser.add_argument("project", type=Path, help="Staged source directory or export PCK")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        run(args.editor.resolve(), args.project.resolve(), Path(folder).resolve())
