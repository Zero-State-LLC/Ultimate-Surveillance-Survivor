"""Behavioral checks for the offline evidence reader. Inputs here are synthetic."""
import unittest
import struct
import audit


def series():
    return [dict(frame=i, drawn=i+360, us=1000, pose_us=10, setup_ms=0.01,
                 render_cpu_ms=0.12, gpu_ms=0.9, draws=7, primitives=22,
                 video_bytes=65536) for i in range(-360, 2160)]


class Audit(unittest.TestCase):
    def test_tail_is_not_silently_trimmed(self):
        rows = series()
        rows[-1]["us"] = 100001
        rows[-2]["us"] = 100000
        rows[-3]["us"] = 22000
        stats = audit.summarize(rows)
        self.assertEqual(stats["frame_ms"], [1, 1, 1, 22, 100.001])
        self.assertEqual(stats["over_100_ms"], 1)
        self.assertEqual(stats["duration_us"], 2379001)

    def test_malformed_sweeps_fail_even_with_a_recomputed_file_hash(self):
        for key, value in [("us", 0), ("us", -1), ("frame", 1), ("drawn", 359),
                           ("draws", 0), ("primitives", 0), ("gpu_ms", "nan"),
                           ("render_cpu_ms", "inf"), ("video_bytes", 0),
                           ("pose_us", -1), ("setup_ms", -1), ("gpu_ms", 0)]:
            rows = series()
            rows[360][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                audit.summarize(rows)
        with self.assertRaises(ValueError):
            audit.summarize(series()[:-1])

    def test_unavailable_early_queries_are_counted_as_missing(self):
        rows = series()
        rows[0].update(gpu_ms=0, render_cpu_ms=0, video_bytes=0)
        self.assertEqual(audit.summarize(rows)["warm_gpu_zero"], 1)

    def test_street_matches_landmarks(self):
        # Pixel estimates read from the 2560x1440 pose-zero capture.
        for xyz, target in [((2.45, .023, 9), (1144, 1295)), ((-2.45, .023, -9), (1378, 307))]:
            uv = audit.project(*xyz, 0, 2560)
            for got, want in zip(uv, target):
                self.assertLess(abs(got - want), 1)
        for fill in (0, 255):
            with self.subTest(fill=fill), self.assertRaises(ValueError):
                audit.stripe(bytes([fill]) * (1920 * 1080 * 3), 1920, 0, 2.45, 9)

    def test_preview_size_and_truncated_data_do_not_count_as_capture(self):
        for data in (b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + struct.pack(">II", 160, 90), b""):
            with self.assertRaises(ValueError):
                audit.check_png(data, [2560, 1440])

    def test_pinned_receipt_prevents_edited_timing_substitution(self):
        with self.assertRaises(ValueError):
            audit.verify(b"changed data", "0"*64)


if __name__ == "__main__":
    unittest.main()
