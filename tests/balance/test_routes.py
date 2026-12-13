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


if __name__ == "__main__":
    unittest.main()
