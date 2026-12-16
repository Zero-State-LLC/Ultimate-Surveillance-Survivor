from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import zipfile

from scripts import private_desktop as desktop


class PrivatePackage(unittest.TestCase):
    def test_verifier_detects_changed_payload_and_extra_members(self):
        with TemporaryDirectory() as tmp:
            archive = Path(tmp) / "review.zip"
            inputs = {name: name.encode() for name in desktop.MEMBERS}
            expected = desktop.write_zip(archive, inputs)
            desktop.verify_zip(archive, expected)
            second = Path(tmp) / "repeat.zip"
            desktop.write_zip(second, dict(reversed(list(inputs.items()))))
            self.assertEqual(archive.read_bytes(), second.read_bytes())
            with zipfile.ZipFile(archive, "a") as z:
                z.writestr("../escape", b"unadmitted")
            with self.assertRaises(ValueError):
                desktop.verify_zip(archive, expected)
            inputs["CivicPulse.pck"] = b"replaced"
            alternate = Path(tmp) / "alternate.zip"
            desktop.write_zip(alternate, inputs)
            with self.assertRaises(ValueError):
                desktop.verify_zip(alternate, expected)
            with self.assertRaises(ValueError):
                desktop.write_zip(Path(tmp) / "bad.zip", inputs | {"private.zip": b"hidden"})

    def test_admission_compares_record_with_clean_stage_and_reexport(self):
        with TemporaryDirectory() as tmp:
            record = Path(tmp)
            clean = record / "clean"
            clean.mkdir()
            (clean / "project.godot").write_bytes(b"admitted")
            game = record / "game"
            game.mkdir()
            (game / "project.godot").write_bytes(b"admitted")
            reference = record / "rebuilt.pck"
            reference.write_bytes(b"clean export")
            packs = (record / "Linux.pck", record / "Windows.pck")
            for pack in packs:
                pack.write_bytes(reference.read_bytes())
            desktop.check_record(record, clean, reference)
            for pack in packs:
                pack.write_bytes(b"foreign pack")
                with self.assertRaises(ValueError):
                    desktop.check_record(record, clean, reference)
            for pack in packs:
                pack.write_bytes(reference.read_bytes())
            hidden = game / "private.txt"
            hidden.write_bytes(b"extra")
            with self.assertRaises(ValueError):
                desktop.check_record(record, clean, reference)
            hidden.unlink()
            (game / "project.godot").write_bytes(b"altered")
            with self.assertRaises(ValueError):
                desktop.check_record(record, clean, reference)

    def test_launchers_use_local_template_and_explicit_modes(self):
        for mode in ("tutorial", "operations"):
            launcher = desktop.launcher(mode)
            self.assertIn(b'"%~dp0CivicPulse.exe" -- --' + mode.encode() + b"\r\n", launcher)
            self.assertNotIn(b"%*", launcher)
        with self.assertRaises(ValueError):
            desktop.launcher("unsupported")
