"""Stage the encounter and count rendered work at the live capture stations.

Runs tests/city/render_budget.gd windowed at 1920x1080 with a fresh isolated
profile for the import and another for the run (never the shared user folder).
Usage: python -B tests/city/run_budget.py --engine <godot-console.exe> --out <new dir>
       [--game <already staged dir>] [--baseline <counts.json>] [--detail]
"""
import argparse
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import verify_build as vb  # noqa: E402
import verify_encounter as ve  # noqa: E402


def diagnostics(*texts):
    """Godot diagnostics (as verify_build treats them) in any of the texts, in order."""
    return [line.strip() for text in texts for line in text.splitlines()
            if any(token in line for token in vb.DIAGNOSTICS)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--game", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--detail", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    if out.exists():
        raise SystemExit("Choose a new output directory")
    out.mkdir(parents=True)
    game = args.game.resolve() if args.game else out / "game"
    if not args.game:
        ve.stage(game)
    run = subprocess.run([str(args.engine), "--headless", "--path", str(game), "--import"],
                         capture_output=True, text=True, timeout=600,
                         env=vb.isolated_environment(out / "home-import"))
    print("import exit", run.returncode, flush=True)
    if run.returncode != 0:
        print(run.stdout + run.stderr)
        return run.returncode
    command = [str(args.engine), "--path", str(game), "--resolution", "1920x1080",
               "--log-file", str(out / "budget-engine.log"),
               "--script", str(ROOT / "tests/city/render_budget.gd"), "--", "--out", str(out)]
    if args.baseline:
        command += ["--baseline", str(args.baseline.resolve())]
    if args.detail:
        command.append("--detail")
    run = subprocess.run(command, capture_output=True, text=True, timeout=900,
                         env=vb.isolated_environment(out / "home-run"))
    (out / "budget-stdout.txt").write_text(run.stdout + run.stderr, encoding="utf8")
    print(run.stdout, flush=True)
    if run.stderr:
        print("STDERR:", run.stderr[-4000:], flush=True)
    log = out / "budget-engine.log"
    issues = diagnostics(log.read_text(encoding="utf-8", errors="replace") if log.is_file() else "",
                         run.stdout, run.stderr)
    if issues:
        print("FAIL engine diagnostic:", issues[0], flush=True)
        return run.returncode or 1
    return run.returncode


if __name__ == "__main__":
    sys.exit(main())
