"""Civic Seam steering regressions for the Standard grid driver (U-21, A06 A08-A10).

The 002 arena puts fixed Camera fields beside the Plaza pad and Camera mounts
beside the lanes the 001 driver was written for. These cases come from the
first uss-rules-003 grid (docs/balance-analysis.md section 8).

Needs a Godot 4.7.2 console binary in USS_GODOT (or godot on PATH). The test
stages the encounter game unless USS_CIVIC_GAME names a staged directory.
Run with: python -B tests/balance/test_civic_policy.py
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT))
from scripts import balance  # noqa: E402

GODOT = os.environ.get("USS_GODOT") or shutil.which("godot")
# Grid case 1818: the Plaza pulse pad sits at z = 0, so the 001 rule always
# dodged +z into rosettes 77 and 78, then walked east into mount 78.
PLAZA = 1818
# Grid case 25: the Daemon fell while the courier was one dodge north of the
# lane; the x-first leg pinned it against the Grid pad edge beside the link.
COURT_LINK = 25


def attempt(game, inputs, civic=True):
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ)
        for key in "HOME USERPROFILE APPDATA LOCALAPPDATA XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME".split():
            env[key] = home
        command = [GODOT, "--headless", "--single-threaded-scene", "--path", str(game),
                   "--script", str(HERE / "attempt.gd"), "--", *inputs, *(["--civic-seam"] if civic else [])]
        result = subprocess.run(command, cwd=home, env=env, capture_output=True, text=True, timeout=400)
    rows = [line[8:] for line in result.stdout.splitlines() if line.startswith("ATTEMPT ")]
    if result.returncode or len(rows) != 1 or "ERROR:" in result.stdout + result.stderr:
        raise AssertionError(f"Driver failed for {inputs}: {result.stderr[-400:]}")
    return json.loads(rows[0])


@unittest.skipUnless(GODOT, "Set USS_GODOT to a Godot 4.7.2 console binary")
class CivicSteering(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        staged = os.environ.get("USS_CIVIC_GAME")
        if staged:
            cls.game = Path(staged)
        else:
            from scripts.verify_encounter import stage
            cls.game = Path(cls.folder.name) / "game"
            stage(cls.game)
        cls.rows = {}

    @classmethod
    def tearDownClass(cls):
        cls.folder.cleanup()

    def civic(self, case):
        if case not in self.rows:
            self.rows[case] = attempt(self.game, balance.GRID[case])
            self.assertEqual(self.rows[case]["identity"]["rulesetVersion"], "uss-rules-003")
        return self.rows[case]

    def test_cases_keep_their_grid_inputs(self):
        self.assertEqual(balance.GRID[PLAZA], ("20261237", "chorus", "signalJammer", "deadAir", "quiet"))
        self.assertEqual(balance.GRID[COURT_LINK], ("20261212", "chorus", "ricochetPulse", "longWire", "jobs"))

    def test_wave_dodge_does_not_enter_a_visible_field(self):
        # A dodge that starts outside every live field must not end in one
        # when the opposite direction is clear.
        self.assertEqual(self.civic(PLAZA)["dodgesIntoFields"], 0)

    def test_drifted_courier_returns_to_its_lane(self):
        # One second against a solid is a slide. The 003 grid recorded 1,096
        # and 3,495 consecutive blocked ticks in these cases.
        for case in (PLAZA, COURT_LINK):
            with self.subTest(case=case):
                self.assertLess(self.civic(case)["longestStall"], 60)

    def test_stock_driver_still_matches_its_route_witness(self):
        # Without --civic-seam the driver must replay the 001 oracle exactly.
        witness = next(r for r in json.loads((HERE / "routes.json").read_text())
                       if (r["kit"], r["specialization"], r["policy"], r["driver"]) ==
                       ("afterimage", "closedCircuit", "quiet", "attempt"))
        row = attempt(self.game, (witness["seed"], "afterimage", "ricochetPulse", "closedCircuit", "quiet"), civic=False)
        self.assertEqual((row["eventDigest"], row["stateDigest"], row["ticks"], row["hp"]),
                         (witness["events"], witness["state"], witness["ticks"], witness["hp"]))
        self.assertNotIn("dodgesIntoFields", row)


if __name__ == "__main__":
    unittest.main()
