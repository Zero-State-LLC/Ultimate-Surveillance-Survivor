"""U-20. Fail closed on partial traces before quoting quantiles."""
import json
from pathlib import Path
import unittest
from scripts.encounter_load import quantiles, validate_ticks, stress_results, summarize


class Distribution(unittest.TestCase):
    def test_nearest_rank_keeps_outliers(self):
        result = quantiles(list(range(1000, 0, -1)))
        self.assertEqual(result, dict(p50=500, p95=950, p99=990, p999=999, maximum=1000))

    def test_frozen_choices_are_not_missing_ticks(self):
        validate_ticks([1, 2, 2, 3], 3, 1)
        for gap in ([1, 3, 3, 3], [1, 2, 3], [1, 2, 2, 2], [0, 1, 2, 3]):
            with self.assertRaises(ValueError):
                validate_ticks(gap, 3, 1)

    def test_published_distribution_matches_samples(self):
        folder = Path(__file__).parent
        report = json.loads((folder / "summary.json").read_text())
        samples = [json.loads(line) for line in (folder / "samples.jsonl").read_text().splitlines()]
        for run in report["runs"]:
            times = []
            for block in samples:
                if block["pad"] == run["pad"]:
                    self.assertEqual(block["first"], len(times) + 1)
                    times.extend(block["us"])
            self.assertEqual(len(times), run["ticks"] + 7)
            self.assertEqual(dict(n=len(times), **quantiles(times)), run["timing_us"]["all"])

    def test_fail_closed_on_missing_stress_sample(self):
        lines = ["PASS load stress"]
        for size in [10000, 50000, 100000]:
            lines.append("static " + json.dumps({"count": size}))
        for size in [25, 100, 500, 1000]:
            lines.append("coordinate " + json.dumps({"count": size, "us": [5]*24}))
        self.assertEqual(stress_results("\n".join(lines))["coordinate"][-1]["timing_us"]["p95"], 5)
        lines[-1] = 'coordinate {"count":1000,"us":[]}'
        with self.assertRaises(ValueError):
            stress_results("\n".join(lines))

    def test_reject_cold_and_unmatched_tapes(self):
        lines = ["warm_us 59000000", "PASS load traces"]
        for pad in ["phoenixSteps", "serviceGate", "transitExit"]:
            lines.append("trace " + json.dumps(dict(pad=pad, ticks=1, events="bad", digest="bad")))
        with self.assertRaisesRegex(ValueError, "warmup"):
            summarize(Path(), "\n".join(lines))
        lines[0] = "warm_us 60000000"
        with self.assertRaisesRegex(ValueError, "trace mismatch"):
            summarize(Path(), "\n".join(lines))


if __name__ == "__main__":
    unittest.main()
