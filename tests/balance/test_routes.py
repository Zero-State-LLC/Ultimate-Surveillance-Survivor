import copy
import unittest

import routes


class WitnessTests(unittest.TestCase):
    def test_routes_cover_each_build_once_per_policy(self):
        runs = routes.read()
        self.assertEqual(len(runs), 48)
        keys = {(r["kit"], r["specialization"], r["policy"]) for r in runs}
        self.assertEqual(keys, {(kit, spec, policy) for kit in routes.balance.KITS
                                for _, spec in routes.balance.PATHS for policy in ("quiet", "blackout")})
        for row in runs:
            self.assertIn(row["driver"], ("attempt", "alternate"))
            self.assertEqual(len(row["events"]), 64)
            self.assertEqual(len(row["state"]), 64)
            self.assertGreater(row["hp"], 0)
            self.assertGreater(row["ticks"], 0)

    def test_grid_and_routes_stay_distinct_and_accounted(self):
        grid = routes.read_grid()
        runs = routes.read()
        routes.validate_separation(grid, runs)

        # Counting an alternate witness as a baseline grid win must fail separation.
        conflated = copy.deepcopy(grid)
        bo = conflated["byPolicy"]["blackout"]
        bo["winsByBuild"]["afterimage"]["deadAir"] = 1
        bo["policyWins"] += 1
        bo["allCameraWins"] += 1
        bo["outcomes"]["extracted"] += 1
        bo["outcomes"]["death"] -= 1
        bo["failureTargets"]["daemon"] -= 1
        bo["fatalSources"]["relayWarden"] -= 1
        with self.assertRaises(ValueError):
            routes.validate_separation(conflated, runs)

        # Using alternate on a build that already has baseline wins must fail.
        extra_alt = copy.deepcopy(runs)
        for row in extra_alt:
            if (row["kit"], row["specialization"], row["policy"]) == ("civicPulse", "deadAir", "blackout"):
                row["driver"] = "alternate"
        with self.assertRaises(ValueError):
            routes.validate_separation(grid, extra_alt)

        # Adding extra attempts beyond the 7,200 baseline grid must fail.
        inflated = copy.deepcopy(grid)
        inflated["count"] = 7203
        with self.assertRaises(ValueError):
            routes.validate_separation(inflated, runs)

        # Failure target or fatal source mismatch must fail.
        skewed = copy.deepcopy(grid)
        skewed["byPolicy"]["blackout"]["failureTargets"]["daemon"] += 1
        with self.assertRaises(ValueError):
            routes.validate_separation(skewed, runs)

        bad_source = copy.deepcopy(grid)
        bad_source["byPolicy"]["blackout"]["fatalSources"]["relayWarden"] -= 1
        with self.assertRaises(ValueError):
            routes.validate_separation(bad_source, runs)


if __name__ == "__main__":
    unittest.main()
