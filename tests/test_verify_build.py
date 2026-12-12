"""Run with python -m unittest discover -s tests. No engine or network required."""
import json
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

from scripts import verify_build
import check_oracle

CLI = Path(__file__).resolve().parents[1] / "scripts" / "verify_build.py"


class Admission(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)
        self.archive = self.root / "source.zip"
        self.out = self.root / "new run"
        self.cache = self.root / "cache"
        self.cache.mkdir()
        self.cli = CLI

    def check_rejected(self, *args, reason):
        previous = list(self.out.glob("*"))
        result = subprocess.run(
            [sys.executable, self.cli, *args, "--engine", self.cache, "--out", self.out],
            capture_output=True, text=True, timeout=10,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(reason, result.stderr)
        self.assertEqual(previous, list(self.out.glob("*")))

    def fixture(self):
        for item in ("scripts/verify_build.py", "contracts/build-lock.json"):
            path = self.root / item
            path.parent.mkdir()
            shutil.copyfile(CLI.parents[1] / item, path)
        self.cli = self.root / "scripts/verify_build.py"
        game = self.root / "game"
        game.mkdir()
        for name in verify_build.LOCK["game_files"]:
            self.assertEqual(Path(name).name, name)
            (game / name).touch()
        return game

    def test_unapproved_scene_rejected_before_import(self):
        (self.fixture() / "stray.tscn").write_text("[gd_scene format=3]")
        self.check_rejected("shell", reason="Unapproved game file: stray.tscn")

    @unittest.skipUnless(sys.platform == "win32", "Windows qualification is host specific")
    def test_windows_under_a_changed_python_lock_cannot_qualify(self):
        self.fixture()
        lock = self.root / "contracts/build-lock.json"
        data = json.loads(lock.read_text())
        data["python_windows_x64"] = {
            "version": "3.14.10", "exe_sha256": "0" * 64, "dll_sha256": "0" * 64
        }
        lock.write_text(json.dumps(data))
        self.check_rejected("shell", reason="Windows Python pin mismatch")

    def test_linked_project_tree_rejected(self):
        project = self.fixture()
        external = self.root / "outside"
        project.rename(external)
        try:
            if sys.platform == "win32":
                import _winapi
                _winapi.CreateJunction(str(external), str(project))
            else:
                project.symlink_to(external, target_is_directory=True)
        except PermissionError:
            self.skipTest("Host denied creation of a test junction")
        self.check_rejected("shell", reason="Linked game input")
        self.assertTrue((external / "main.gd").is_file())

    def test_linked_member_rejected_even_with_an_approved_name(self):
        member = self.fixture() / "main.gd"
        external = self.root / "outside"
        member.rename(external)
        try:
            member.hardlink_to(external)
        except PermissionError:
            self.skipTest("Host denied creation of a test hard link")
        self.check_rejected("shell", reason="Linked game input")

    def test_linked_filesystem_metadata(self):
        # Exercise Windows and Unix metadata on hosts that cannot create real links.
        for mode, attributes, links in ((stat.S_IFDIR, stat.FILE_ATTRIBUTE_REPARSE_POINT, 1),
                                        (stat.S_IFLNK, 0, 1), (stat.S_IFREG, 0, 2)):
            metadata = SimpleNamespace(st_mode=mode, st_file_attributes=attributes, st_nlink=links)
            with self.subTest(mode=mode), patch.object(Path, "lstat", return_value=metadata):
                with self.assertRaisesRegex(ValueError, "Linked game input"):
                    verify_build.admitted_game_files()

    def test_missing_oracle_names_the_required_archive(self):
        self.check_rejected("oracle", "--source", self.archive, reason="Missing input: " + str(self.archive))

    def test_unpinned_zip_fails_before_extraction(self):
        self.archive.write_bytes(b"other bytes")
        self.check_rejected("oracle", "--source", self.archive, reason="SHA-256 mismatch")

    def test_shell_requires_the_pinned_editor(self):
        self.check_rejected("shell", reason="Godot_v4.7.2-stable_")

    def test_corrupt_editor_is_never_launched(self):
        for host in ("win64.exe", "linux.x86_64"):
            (self.cache / f"Godot_v4.7.2-stable_{host}.zip").write_bytes(b"changed")
        self.check_rejected("shell", reason="SHA-512 mismatch")

    def test_shell_does_not_accept_an_oracle(self):
        self.check_rejected("shell", "--source", self.archive, reason="only for oracle mode")

    def test_no_staging_in_input_cache(self):
        self.out = self.cache / "build"
        self.check_rejected("shell", reason="outside the engine cache")

    def test_old_run_is_protected_before_staging(self):
        self.out.mkdir()
        marker = self.out / "receipt.json"
        marker.write_bytes(b"earlier run")
        self.check_rejected("shell", reason="Output already exists")
        self.assertEqual(marker.read_bytes(), b"earlier run")


class ProcessEvidence(unittest.TestCase):
    def test_historical_audio_failure_is_quarantined_only_in_the_oracle(self):
        observed = """Leaked instance: AudioStreamWAV:1 - Reference count: 1
Leaked instance: AudioStreamWAV:2 - Reference count: 1
Leaked instance: AudioStreamPlaybackWAV:3 - Reference count: 1
Leaked instance: AudioStreamPlaybackWAV:4 - Reference count: 1
Resource still in use: res://audio/ambience_civic_seam.wav (AudioStreamWAV)
Resource still in use: res://audio/music_explore.wav (AudioStreamWAV)
WARNING: 4 ObjectDB instances were leaked at exit (run with `--verbose` for details).
ERROR: 2 resources still in use at exit."""
        with tempfile.TemporaryDirectory() as out:
            build = verify_build.Build(Path(out), None)
            command = [sys.executable, "-c", f"import sys;print({observed!r},file=sys.stderr)"]
            with self.assertRaises(ValueError):
                build.run("ultimate", *command)
            build.run("historical", *command, historical_forced=True)
            command[-1] += ";print('ERROR: new diagnostic')"
            with self.assertRaises(ValueError):
                build.run("other", *command, historical_forced=True)
            results = [json.loads(row)["outcome"] for row in (Path(out) / "runs.jsonl").read_text().splitlines()]
            self.assertEqual(results, ["failed", "historical_defect", "failed"])

    def test_four_counterfeit_traces_are_not_evidence(self):
        with tempfile.TemporaryDirectory() as out:
            root = Path(out)
            for name, ticks in (("RM-001", 5), ("CR-001", 302), ("CR-002", 302), ("CR-003", 302)):
                (root / (name + ".godot.jsonl")).write_bytes(b"{}\n" * ticks)
            with self.assertRaisesRegex(SystemExit, "trace digest"):
                check_oracle.check_traces(root)

    def test_engine_log_is_checked_even_with_exit_zero(self):
        with tempfile.TemporaryDirectory() as out:
            folder = Path(out)
            build = verify_build.Build(folder, None)
            log = folder / "engine.log"
            for i, issue in enumerate(("Parse Error:", "Failed loading resource:", "ERROR:",
                                       "Leaked instance: AudioStreamWAV")):
                log.write_text("4.7.2.stable.official.ed1daf0bf\n" + issue, encoding="utf-8")
                with self.subTest(issue=issue), self.assertRaises(ValueError):
                    build.run(f"bad-{i}", sys.executable, "-c", "pass", engine_log=log)

    def test_invocation_failures_preserve_audit_log(self):
        with tempfile.TemporaryDirectory() as out:
            folder = Path(out)
            build = verify_build.Build(folder, None)
            with self.assertRaises(OSError):
                build.run("unavailable", folder / "missing-binary")
            with self.assertRaises(subprocess.TimeoutExpired):
                build.run("hung", sys.executable, "-c", "import time;time.sleep(20)", timeout=0.15)
            rows = [json.loads(x) for x in (folder / "runs.jsonl").read_text().splitlines()]
            self.assertEqual([row["outcome"] for row in rows], ["launch_error", "timeout"])
            for row in rows:
                self.assertIsNone(row["exit"])
                self.assertTrue(row["error"])
                self.assertTrue(row["log_sha256"])
