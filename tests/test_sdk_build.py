"""P6 · SDK-A01–12. The SDK builder and the package audit must agree, without Godot.

`scripts/verify_sdk.py` needs the pinned Windows editor, so hosted CI cannot run it.
These tests stage the real sources, stand in for the Godot export with a small
synthetic pack, and send it through the builder's own audit call.
"""
import contextlib
import io
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "tests")]
from scripts import audit_package as audit  # noqa: E402
from scripts.sdk import build as sdk_build  # noqa: E402
from test_package_audit import build_pck_v4  # noqa: E402

ENGINE = sdk_build.v.ENGINE["version"]


def pack_of(staged: Path) -> bytes:
    """The entries Godot would export for a staged project, with stand-in bytecode."""
    entries = {
        "project.binary": b"ECFG",
        ".godot/uid_cache.bin": b"uids",
        ".godot/global_script_class_cache.cfg": b"list=[]\n",
    }
    for path in staged.iterdir():
        if path.suffix == ".gd":
            entries[path.stem + ".gdc"] = b"GDSC" + path.stem.encode()
            entries[path.name + ".remap"] = f'[remap]\n\npath="res://{path.stem}.gdc"\n'.encode()
        elif path.suffix == ".gdshader":
            entries[path.name] = path.read_bytes()
        elif path.suffix == ".tscn":
            scene = f".godot/exported/133200997/export-0123456789abcdef-{path.stem}.scn"
            entries[scene] = b"RSRC"
            entries[path.name + ".remap"] = f'[remap]\n\npath="res://{scene}"\n'.encode()
    return build_pck_v4(entries)


class StandInBuild:
    """Replaces only the two Godot calls that `export` makes."""

    def __init__(self, out, editor):
        self.out = out
        self.game = out / "game"

    def run(self, name, *command):
        return ENGINE + "\n"

    def export(self, name):
        packed = self.out / (name + ".pck")
        packed.write_bytes(pack_of(self.game))
        packed.with_suffix(".exe").write_bytes(b"MZ")
        return packed


class BuilderAuditContract(unittest.TestCase):
    def export(self, folder, studio):
        out = Path(folder) / ("studio" if studio else "game")
        with mock.patch.object(sdk_build.v, "Build", StandInBuild), \
                contextlib.redirect_stdout(io.StringIO()):
            packed = sdk_build.export(Path("editor.exe"), out, studio)
        return packed, json.loads((out / "audit.json").read_text())

    def test_game_and_studio_packs_reconcile_with_their_staged_sources(self):
        for studio, scene in ((False, "lab/relay/main.tscn"), (True, "sdk/studio/studio.tscn")):
            with self.subTest(studio=studio), TemporaryDirectory() as folder:
                _, report = self.export(folder, studio)
                self.assertEqual(report["failures"], [])
                scenes = {row["source"] for row in report["inventory"] if row["category"] == "compiled_scene"}
                self.assertEqual(scenes, {scene})

    def test_a_studio_pack_is_not_accepted_as_the_game(self):
        with TemporaryDirectory() as folder:
            packed, _ = self.export(folder, True)
            manifest = json.loads((packed.parent / "build.json").read_text())
            failures = []
            audit._reconcile_pck(audit.parse_pck(packed.read_bytes()), manifest["sources"], failures,
                                 expected_engine_version=ENGINE)
            self.assertTrue(any("studio.tscn.remap" in row for row in failures), failures)

    def test_two_sources_with_one_staged_name_are_reported(self):
        failures = []
        audit._reconcile_pck(audit.parse_pck(build_pck_v4({"main.gdc": b"abc"})),
                             {"game/main.gd": "0" * 64, "lab/encounter/main.gd": "1" * 64}, failures)
        self.assertIn("Ambiguous staged name: main.gd", failures)


if __name__ == "__main__":
    unittest.main()
