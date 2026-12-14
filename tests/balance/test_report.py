"""Validate balanced comparisons even when merging interrupted grid shards."""
import sys
from pathlib import Path
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from scripts import balance, balance_report


def sample(case):
    seed, kit, branch, spec, policy = balance.GRID[case]
    kills = 14 if policy == "blackout" else 0
    row = dict(case=case, identity=dict(seed=seed, loadout=kit, mode="standard", difficulty="normal"),
               side=dict.fromkeys(("rescue","restore","token"),"complete"), manifest={"sha256":"example"}, wanted=[branch, spec], actual=[branch, spec],
               cameraTotal=14, cameraKills=kills, blackout=kills == 14, policy=policy,
               outcome="extracted", exit="phoenixSteps", ticks=100, hp=1, lastDamage={})
    row["digest"] = balance.digest_rows([row])
    return row


class ReportTests(unittest.TestCase):
    def test_missing_or_mixed(self):
        rows = [sample(i) for i in range(72)]
        for bad in (rows[:-1], rows+[rows[0]], rows[::-1]+rows, [sample(-1)]+rows):
            with self.assertRaises(ValueError):
                balance_report.validate(bad, 1)
        rows[-1]["manifest"] = {"sha256":"other"}
        rows[-1]["digest"] = balance.digest_rows([rows[-1]])
        with self.assertRaises(ValueError):
            balance_report.validate(rows, 1)

    def test_coverage_requires_requested_path(self):
        rows = [sample(i) for i in reversed(range(72))]
        ordered = balance_report.validate(rows, 1)
        self.assertEqual(ordered[0]["case"], 0)
        for i in range(3):
            self.assertTrue(balance_report.success(ordered[i]))
        ordered[0]["cameraKills"] = 1
        ordered[1]["actual"][1] = ""
        ordered[2]["blackout"] = False
        for i in range(3):
            self.assertFalse(balance_report.success(ordered[i]))


if __name__ == "__main__":
    unittest.main()
