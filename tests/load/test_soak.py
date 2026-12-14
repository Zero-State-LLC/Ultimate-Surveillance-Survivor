"""U-20. Validate the measurement protocol independently of the clock."""
import json
from pathlib import Path
import unittest

from soak import measurements, summarize, validate_window


def fixture():
    pins = json.loads((Path(__file__).parents[1] / "extraction/editor-packs.json").read_text())
    lines = ["start high 60"]
    start = 0
    frames = 0
    samples = 0
    for run, pad in enumerate(("phoenixSteps", "serviceGate", "transitExit") * 3):
        _, _, _, ticks, events, digest = pins["source-exit-" + pad][0].split()
        win = int(ticks)
        end = start + (win + 7) * 17
        while samples * 5000 < end:
            elapsed = samples * 5000
            tick = min(win, (elapsed-start)//17)
            lines.append("sample " + json.dumps(dict(ms=elapsed, run=run, tick=tick,
                frames=frames+tick, rss_pages=32000 + run, static=10, objects=10, nodes=2, max_us=4567)))
            samples += 1
        frames += win + 7
        lines.append("win " + json.dumps(dict(ms=end, pad=pad, ticks=win,
            digest=digest, events=events, frames=frames)))
        start = end
    return lines + ["PASS soak 9"]


class Soak(unittest.TestCase):
    def test_complete_repeated_routes(self):
        result = summarize(fixture(), 4096)
        self.assertEqual(len(result["runs"]), 9)
        self.assertEqual(result["rss"]["peak"], 32008*4096)
        self.assertEqual(result["max_us"], 4567)

    def test_engine_errors_are_not_cleared_by_successful_replay(self):
        error = "ERROR: Invalid polygon data, triangulation failed."
        with self.assertRaises(ValueError):
            validate_window([error, "PASS return route"])
        validate_window(["PASS return route"])
        result = summarize([error] + fixture(), 4096)
        self.assertFalse(result["clean"])
        self.assertEqual(result["engine_errors"], 1)
        self.assertEqual(result["polygon_errors"], 1)

    def test_measurements_exclude_log_text(self):
        lines = fixture()
        lines.insert(1, "READY private diagnostic")
        rows = list(measurements(lines))
        self.assertEqual(rows[0], [0, 0, 0, 0, 32000, 10, 2, 10, 4567])
        self.assertNotIn("private", json.dumps(rows))

    def test_original_measurements_match_report(self):
        folder = Path(__file__).parent
        report = json.loads((folder / "soak-original.json").read_text())
        raw = (folder / "soak-original.samples.jsonl").read_text().splitlines()
        rows = [dict(zip(report["columns"], json.loads(line), strict=True)) for line in raw]
        for index, row in enumerate(rows):
            self.assertEqual(row["ms"] // report["interval_ms"], index)
        live = [row for row in rows if row["ms"] >= report["warmup_ms"]]
        self.assertEqual(len(live), report["samples"])
        self.assertEqual(max(row["max_us"] for row in live), report["max_us"])
        self.assertEqual(max(row["rss_pages"] for row in live) * report["page_bytes"], report["rss"]["peak"])
        self.assertFalse(report["clean"])
        self.assertEqual(report["polygon_errors"], 60)

    def test_reject_gap_and_truncation(self):
        rows = fixture()
        for broken in (rows[:-1], rows[:20] + rows[21:], rows[:55] + ["PASS soak 1"]):
            with self.assertRaises(ValueError):
                summarize(broken, 4096)

    def test_reject_stale_or_corrupt_replay(self):
        for field in ("digest", "events", "ticks", "frames", "pad"):
            rows = fixture()
            index = next(i for i, line in enumerate(rows) if line.startswith("win "))
            win = json.loads(rows[index][4:])
            win[field] = 0
            rows[index] = "win " + json.dumps(win)
            with self.assertRaises(ValueError):
                summarize(rows, 4096)
