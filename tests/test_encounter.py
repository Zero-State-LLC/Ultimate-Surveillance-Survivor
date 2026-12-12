from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from scripts import verify_build, verify_relay


class EncounterIsolation(unittest.TestCase):
    def test_study_does_not_change_title_or_relay(self):
        with TemporaryDirectory() as output:
            game = Path(output) / "game"
            sources = verify_relay.stage(game)
            self.assertNotIn("game/pulse.gd", sources)
            self.assertNotIn("contact.gd", [p.name for p in verify_build.admitted_game_files()])
            self.assertFalse((game / "encounter.gd").exists())

    def test_replay_evidence(self):
        from scripts.verify_encounter import evidence
        lines = [f"Replay {index} {'a'*64}" for index in range(3)]
        marker = "Contact failures 0"
        for bad in ([], lines[:2], lines + lines, [*lines[:2], "Replay 2 " + "b"*64]):
            with self.assertRaises(ValueError):
                evidence("contact", marker, "\n".join([*bad, marker]))
        self.assertEqual(evidence("contact", marker, "\n".join([*lines, marker])), [marker, *lines])
