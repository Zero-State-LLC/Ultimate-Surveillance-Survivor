"""Fast balance matrix and evidence checks. Run with python3 -B tests/balance/check.py."""
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from scripts import balance


class GridTests(unittest.TestCase):
    def test_partition(self):
        self.assertEqual(len(balance.GRID), 7200)
        self.assertEqual(len(set(balance.GRID)), 7200)
        for count in (1, 3, 8, 100):
            shards = [balance.select(SimpleNamespace(smoke=False, case=None, shard=f"{i}/{count}"))
                      for i in range(count)]
            self.assertEqual(sorted(case for shard in shards for case in shard), list(range(7200)))

    def test_smoke(self):
        sample = [balance.GRID[i] for i in balance.SMOKE]
        self.assertEqual({r[1] for r in sample}, set(balance.KITS))
        self.assertEqual({r[2:4] for r in sample}, set(balance.PATHS))
        for row in sample:
            self.assertEqual({r[-1] for r in sample if r[:-1] == row[:-1]}, set(balance.POLICIES))

    def test_timing_does_not_change_ordered_evidence(self):
        a = {"case": 1, "ticks": 60, "wallSeconds": 42.0}
        b = {"case": 2, "ticks": 120, "wallSeconds": 22.0}
        evidence = balance.digest_rows([a, b])
        self.assertEqual(evidence, balance.digest_rows([b, dict(a, wallSeconds=10.0)]))
        self.assertNotEqual(evidence, balance.digest_rows([a, dict(b, ticks=119)]))

    def test_partial_append(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "runs.jsonl"
            path.write_bytes(b'{"case":1}\n{"case":')
            self.assertEqual(list(balance.recover(path)), [{"case": 1}])
            self.assertEqual(path.read_bytes(), b'{"case":1}\n')
            path.write_bytes(b'bad row\n')
            with self.assertRaises(ValueError):
                list(balance.recover(path))


if __name__ == "__main__":
    unittest.main()
