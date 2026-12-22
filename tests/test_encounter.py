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

    def test_private_builds_choose_one_silent_score(self):
        from scripts.verify_encounter import stage
        with TemporaryDirectory() as output:
            game = Path(output) / "game"
            with self.assertRaises(ValueError):
                stage(game, without_score=True, silent_study=True)
            self.assertFalse(game.exists())

    def test_silent_score_stand_ins_keep_the_score_interface(self):
        root = Path(__file__).resolve().parents[1]
        stock = (root / "lab/encounter/score.gd").read_text(encoding="utf-8")
        for rel in ("sdk/runtime/sdk_silent.gd", "studies/tatami/score.gd"):
            silent = (root / rel).read_text(encoding="utf-8")
            for name in ("set_level", "present", "shutdown"):
                self.assertIn(f"func {name}(", stock)
                self.assertIn(f"func {name}(", silent, rel)

    def test_each_silent_flag_replaces_only_the_score(self):
        from scripts.verify_encounter import stage
        for flag, rel in (("without_score", "sdk/runtime/sdk_silent.gd"), ("silent_study", "studies/tatami/score.gd")):
            with self.subTest(flag=flag), TemporaryDirectory() as output:
                game = Path(output) / "game"
                sources = stage(game, **{flag: True})
                self.assertIn(rel, sources)
                self.assertNotIn("lab/encounter/score.gd", sources)
                self.assertEqual((game / "score.gd").read_bytes(), (Path(__file__).resolve().parents[1] / rel).read_bytes())

    def test_audio_modules_are_staged_and_recorded_as_generated_audio(self):
        from scripts.verify_encounter import procedural_assets, stage
        modules = ("synth", "soundscape", "mix", "ambience")
        with TemporaryDirectory() as output:
            game = Path(output) / "game"
            sources = stage(game)
            for name in modules:
                self.assertIn(f"lab/encounter/{name}.gd", sources)
                self.assertTrue((game / f"{name}.gd").is_file())
                self.assertTrue((game / f"{name}.gd.uid").is_file())
            records = {r["id"]: r for r in procedural_assets(sources)["records"]}
            for name in ("score", "cues", "spatial") + modules:
                self.assertEqual(records[f"encounter.{name}"]["kind"], "audio", name)
            # Code-only synthesis: no audio media enters the staged game.
            self.assertFalse([p for p in game.rglob("*") if p.suffix.lower() in (".wav", ".ogg", ".mp3", ".flac", ".opus")])

    def test_audio_tasks_exist_and_silent_builds_skip_the_score_task(self):
        from scripts.verify_encounter import encounter_cases, encounter_flags
        root = Path(__file__).resolve().parents[1]
        audio = {task: test for task, test, _ in encounter_cases() if task.startswith("audio-")}
        self.assertEqual(set(audio), {"audio-model", "audio-ambience", "audio-cues", "audio-score", "audio-shell"})
        for test in audio.values():
            self.assertTrue((root / test).is_file(), test)
        self.assertEqual(encounter_flags("audio-shell", audio["audio-shell"], Path("."), "x"), ("--", "--home"))
        sdk = (root / "scripts/sdk/test.py").read_text(encoding="utf-8")
        self.assertIn('"audio-score"', sdk)
        # Only the score task reads score.gd; the rest must pass where the score is a stand-in.
        for task, test in audio.items():
            body = (root / test).read_text(encoding="utf-8")
            self.assertEqual('res://score.gd' in body, task == "audio-score", task)
