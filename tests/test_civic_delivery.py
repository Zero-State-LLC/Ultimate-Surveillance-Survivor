"""Civic Seam launch, pinned Windows builds and replay evidence."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from scripts import audit_package as audit, private_desktop as desktop, verify_encounter as study


class CivicDelivery(unittest.TestCase):
    def test_launch_is_explicit_and_auditable(self):
        label = "Civic Seam.cmd"
        self.assertIn(label, desktop.MEMBERS)
        self.assertEqual(desktop.MEMBERS, audit.EXPECTED_ZIP_MEMBERS)
        blob = desktop.launcher("civic-seam")
        self.assertEqual(blob, audit.EXPECTED_LAUNCHERS[label])
        self.assertTrue(blob.endswith(b'"%~dp0CivicPulse.exe" -- --civic-seam\r\n'))
        self.assertNotIn(b"%*", blob)
        self.assertIn(label, desktop.README)
        self.assertIn("ultimate-v3-civic", desktop.README)
        self.assertIn("ultimate-v3-civic", desktop.RELEASE_README)

    def test_reject_unlocked_editor_pair(self):
        with TemporaryDirectory() as tmp:
            editor = Path(tmp) / "Godot_v4.7.2-stable_win64_console.exe"
            editor.write_bytes(b"unverified")
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                desktop.verify_editor(editor, "win32")
            with self.assertRaises(ValueError):
                desktop.verify_editor(editor.with_name("foreign.exe"), "win32")

    def test_verifier_runs_civic_cases_in_edition(self):
        cases = {case: test for case, test, marker in study.encounter_cases()}
        self.assertEqual(len(cases), len(study.encounter_cases()))
        for name in ("launch", "fields", "baseline", "identity", "street", "priority", "calendar",
                     "tape", "guard", "receipt", "journal", "practice", "paired"):
            task = "civic-" + name
            self.assertIn(task, cases)
            args = study.encounter_flags(task, cases[task], Path("."), "x")
            self.assertIn("--civic-seam", args)
            self.assertNotIn("--cards", args)
        for length in (1, 3, 4, 5):
            with self.assertRaises(ValueError):
                study.evidence("civic-priority", "TACTIC bait ", "TACTIC bait bogus\n" * length)
        with self.assertRaises(ValueError):
            study.evidence("civic-fields", "PASS A04 ", "PASS A04 fake")
        with self.assertRaises(ValueError):
            study.evidence("civic-practice", "PASS Civic practice", "PASS Civic practice")
        for task in ("field-notes", "watchworks"):
            self.assertIn(task, cases)
