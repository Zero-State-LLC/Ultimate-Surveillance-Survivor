"""Platform evidence should never turn a desktop probe into device qualification."""
import json
import subprocess
import sys
import tempfile
import unittest
from hashlib import sha256
from pathlib import Path

from scripts import check_platforms


def observed(host):
    # Source and PCK collect both inputs via the editor. A native launch is separate.
    phases = ["version", "import", "export", "source-accept", "source-cancel", "pack-accept",
              "pack-cancel", "close-source", "forced-source", "close-pack", "forced-pack",
              "export-Linux", "import-macOS", "export-macOS", "linux-accept", "linux-cancel",
              "macos-accept", "macos-cancel"]
    if host == "windows":
        phases.append("forced-standalone")
    if host == "linux":
        phases.append("linux-standalone")
    return [dict(phase=p, outcome="passed", exit=0) for p in phases]


class PlatformEvidence(unittest.TestCase):
    def test_recorded_shell_startup_and_export_observations(self):
        evidence = Path(__file__).resolve().parents[1] / "docs/evidence/u23"
        report = json.loads((evidence / "platforms.json").read_text(encoding="utf8"))
        logs = json.loads((evidence / "observations.json").read_text(encoding="utf8"))
        self.assertEqual(check_platforms.matrix(report["host"], report["phases"]), report["evidence"])
        manifest = (evidence / "sources.json").read_text(encoding="utf8").encode()
        self.assertEqual(sha256(manifest).hexdigest(), report["inventory_sha256"])
        for phase in report["phases"]:
            if phase["phase"].startswith("close-"):
                continue  # These two probes contain local paths. Only their hashes are retained.
            for suffix, key in ((".log", "log_sha256"), ("-engine.log", "engine_log_sha256")):
                if key in phase:
                    log = logs[phase["phase"] + suffix].encode()
                    self.assertEqual(sha256(log).hexdigest(), phase[key])
        self.assertIn("Completed load for: 'res://main.tscn'", logs["forced-standalone-engine.log"])

    def test_windows_pack_reader_cannot_claim_linux_or_phone(self):
        table = check_platforms.matrix("windows", observed("windows"))
        self.assertEqual(table["windows"], "headless-startup")
        self.assertEqual(table["linux"], "cross-export")
        self.assertEqual(table["macos"], "cross-export")
        self.assertEqual(table["iphone"], "unsupported")

    def test_linux_editor_does_not_run_windows(self):
        table = check_platforms.matrix("linux", observed("linux"))
        self.assertEqual(table["windows"], "cross-export")
        self.assertEqual(table["linux"], "headless-startup")
        self.assertEqual(table["macos"], "cross-export")
        with self.assertRaises(ValueError):
            check_platforms.matrix("iphone", observed("iphone"))

    def test_native_run_requires_the_right_executable(self):
        for host in ("windows", "linux"):
            with self.subTest(host=host), self.assertRaises(ValueError):
                check_platforms.matrix(host, observed("iphone"))

    def test_failed_duplicate_or_cross_host_run_cannot_qualify(self):
        runs = observed("linux")
        for changed in (runs + runs[:1],
                        observed("windows"),
                        runs[:-1] + [dict(runs[-1], outcome="failed")],
                        runs[:-1] + [dict(runs[-1], exit=1)]):
            with self.assertRaises(ValueError):
                check_platforms.matrix("linux", changed)

    @unittest.skipUnless(sys.platform in ("linux", "win32"), "engine checker host")
    def test_invalid_engine_is_rejected_before_staging(self):
        root = Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as tmp:
            cache = Path(tmp) / "cache"
            cache.mkdir()
            for name in ("Godot_v4.7.2-stable_linux.x86_64.zip", "Godot_v4.7.2-stable_win64.exe.zip"):
                (cache / name).write_bytes(b"wrong")
            out = Path(tmp) / "build"
            probe = subprocess.run([sys.executable, "-B", "scripts/check_platforms.py",
                                    "--engine", str(cache), "--out", str(out)], cwd=root,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            self.assertNotEqual(probe.returncode, 0)
            self.assertIn(b"SHA-512 mismatch", probe.stderr)
            self.assertFalse(out.exists())
