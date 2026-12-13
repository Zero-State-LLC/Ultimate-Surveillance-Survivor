"""Negative controls for sampling checks. These synthetic rows are never evidence."""
import unittest

from check_capture import samples


class CaptureRows(unittest.TestCase):
    def setUp(self):
        self.rows = [dict(frame=i, tick=max(0, i + 1), drawn=360 + i, wall_us=1000, gpu_ms=0.1,
                          render_cpu_ms=0.2, draws=5, primitives=72) for i in range(-60, 300)]

    def test_keeps_slow_frame(self):
        self.rows[70]["wall_us"] = 100001
        self.assertEqual(samples(self.rows)["p100"], 100.001)

    def test_rejects_gaps(self):
        with self.assertRaises(ValueError):
            samples(self.rows[:-1])
        for field, value in (("frame", 0), ("drawn", 0), ("tick", 0), ("gpu_ms", "nan"), ("draws", 0)):
            with self.subTest(field=field):
                copy = [dict(row) for row in self.rows]
                copy[100][field] = value
                with self.assertRaises(ValueError):
                    samples(copy)


if __name__ == "__main__":
    unittest.main()
