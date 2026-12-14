"""TDD tests for native Windows RTX 5060 Ti A15 metrics, outlier, gap & soak-drift validation."""
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest import mock

try:
    import native_metrics as nm
    import native_bench as nb
except ImportError:
    from tests.load import native_metrics as nm
    from tests.load import native_bench as nb


class NativeMetricsTests(unittest.TestCase):
    def test_nearest_rank_quantiles_retains_extreme_outliers_and_rejects_empty(self):
        # 999 steady frames at 4,000 us + one 978,173 us outlier (exact 0590fcf figure).
        values = [4000] * 999 + [978173]
        stats = nm.nearest_rank_quantiles(values)
        self.assertEqual(stats["n"], 1000)
        self.assertEqual(stats["p50"], 4000)
        self.assertEqual(stats["p95"], 4000)
        self.assertEqual(stats["p99"], 4000)
        self.assertEqual(stats["p999"], 4000)
        self.assertEqual(stats["max"], 978173)
        self.assertEqual(stats["min"], 4000)
        self.assertAlmostEqual(stats["mean"], (999 * 4000 + 978173) / 1000.0, places=3)

        # Known exact nearest-rank distribution on 1..1000 shuffled/reversed.
        ordered = nm.nearest_rank_quantiles(list(range(1000, 0, -1)))
        self.assertEqual(ordered["p50"], 500)
        self.assertEqual(ordered["p95"], 950)
        self.assertEqual(ordered["p99"], 990)
        self.assertEqual(ordered["p999"], 999)
        self.assertEqual(ordered["max"], 1000)

        with self.assertRaises(ValueError):
            nm.nearest_rank_quantiles([])

    def _frame(self, frame_idx, tick, elapsed_ms, wall_us=4200, poll_us=10, adv_us=800,
               pres_us=600, cpu_us=900, gpu_us=1400, draws=210, prims=7400,
               vram=210_000_000, static=50_000_000, nodes=420, objects=2950):
        return {
            "frame": frame_idx,
            "tick": tick,
            "elapsed_ms": elapsed_ms,
            "wall_us": wall_us,
            "poll_us": poll_us,
            "advance_us": adv_us,
            "present_us": pres_us,
            "render_cpu_us": cpu_us,
            "render_gpu_us": gpu_us,
            "draws": draws,
            "prims": prims,
            "vram_bytes": vram,
            "static_bytes": static,
            "nodes": nodes,
            "objects": objects,
        }

    def test_validate_frame_series_rejects_gaps_and_allows_frozen_choices(self):
        # 3 ticks + 1 frozen choice at tick 2 -> 4 frames: ticks [1, 2, 2, 3].
        good = [
            self._frame(0, 1, 60004),
            self._frame(1, 2, 60008),
            self._frame(2, 2, 60012),
            self._frame(3, 3, 60016),
        ]
        nm.validate_frame_series(good, expected_ticks=3, choices=1)

        # Missing frame index (gap 0 -> 2).
        bad_frame = [dict(r) for r in good]
        bad_frame[1]["frame"] = 2
        with self.assertRaisesRegex(ValueError, "frame index"):
            nm.validate_frame_series(bad_frame, expected_ticks=3, choices=1)

        # Skipped tick (1 -> 3).
        bad_tick = [
            self._frame(0, 1, 60004),
            self._frame(1, 3, 60008),
            self._frame(2, 3, 60012),
            self._frame(3, 3, 60016),
        ]
        with self.assertRaisesRegex(ValueError, "tick"):
            nm.validate_frame_series(bad_tick, expected_ticks=3, choices=1)

        # Non-monotonic elapsed_ms.
        bad_time = [dict(r) for r in good]
        bad_time[2]["elapsed_ms"] = 60005
        with self.assertRaisesRegex(ValueError, "elapsed_ms"):
            nm.validate_frame_series(bad_time, expected_ticks=3, choices=1)

        # Negative timing.
        bad_neg = [dict(r) for r in good]
        bad_neg[0]["wall_us"] = -1
        with self.assertRaisesRegex(ValueError, "negative"):
            nm.validate_frame_series(bad_neg, expected_ticks=3, choices=1)

        # Missing sample count (truncated).
        with self.assertRaisesRegex(ValueError, "count"):
            nm.validate_frame_series(good[:-1], expected_ticks=3, choices=1)

        # Smoke mode permits a bounded prefix of 1:1 rendered frames.
        smoke_rows = [self._frame(i, i + 1, 2000 + i * 4) for i in range(120)]
        nm.validate_frame_series(smoke_rows, expected_ticks=12164, choices=7, allow_batched_smoke=True)

    def test_detect_slow_frames_flags_50ms_and_100ms_with_memory_and_host_correlation(self):
        rows = [
            self._frame(0, 10008, 1315000, wall_us=4100, vram=210_000_000, static=50_400_000),
            self._frame(1, 10009, 1315060, wall_us=62_500, poll_us=20, adv_us=1400, pres_us=58_000,
                        cpu_us=1200, gpu_us=1800, vram=212_000_000, static=50_500_000),
            self._frame(2, 10010, 1316040, wall_us=978_173, poll_us=15, adv_us=1500, pres_us=975_000,
                        cpu_us=1100, gpu_us=1700, vram=212_000_000, static=50_500_496),
            self._frame(3, 10011, 1316044, wall_us=4000, vram=212_000_000, static=50_500_496),
        ]
        host = [
            {"elapsed_ms": 1314000, "working_set_bytes": 180_000_000, "private_bytes": 160_000_000,
             "page_faults": 10000, "gpu_util_pct": 35.0, "gpu_vram_mib": 410.0, "gpu_temp_c": 52.0,
             "gpu_power_w": 38.0, "gpu_clock_mhz": 2610.0},
            {"elapsed_ms": 1316000, "working_set_bytes": 120_000_000, "private_bytes": 159_000_000,
             "page_faults": 24784, "gpu_util_pct": 12.0, "gpu_vram_mib": 410.0, "gpu_temp_c": 51.0,
             "gpu_power_w": 24.0, "gpu_clock_mhz": 2610.0},
        ]
        result = nm.detect_slow_frames(rows, run_index=5, pad="transitExit", host_samples=host)
        self.assertEqual(result["over_50ms_count"], 2)
        self.assertEqual(result["over_100ms_count"], 1)
        self.assertEqual(len(result["events"]), 2)

        first, second = result["events"]
        self.assertEqual(first["severity"], "warn_50ms")
        self.assertEqual(first["tick"], 10009)
        self.assertEqual(first["vram_delta_bytes"], 2_000_000)
        self.assertEqual(first["static_delta_bytes"], 100_000)

        self.assertEqual(second["severity"], "fail_100ms")
        self.assertEqual(second["run"], 5)
        self.assertEqual(second["pad"], "transitExit")
        self.assertEqual(second["tick"], 10010)
        self.assertEqual(second["wall_us"], 978_173)
        self.assertEqual(second["host"]["working_set_bytes"], 120_000_000)
        self.assertEqual(second["host"]["working_set_delta_bytes"], -60_000_000)
        self.assertEqual(second["host"]["page_faults_delta"], 14784)

    def test_summarize_soak_buckets_computes_5min_medians_slope_and_rejects_gaps(self):
        # 31 minutes = 372 samples at 5000ms (12 warmup + 360 live = 6 five-min buckets).
        intervals = []
        host = []
        mib = 1024 * 1024
        for i in range(372):
            ms = i * 5000 + 5
            bucket = max(0, (ms - 60_000) // 300_000)
            intervals.append({
                "ms": ms,
                "run": i // 50,
                "tick": (i % 50) * 300,
                "frames": i * 300,
                "static_bytes": (50 + bucket) * mib,
                "vram_bytes": (210 + bucket * 2) * mib,
                "nodes": 420,
                "objects": 2950,
                "max_wall_us": 6200,
            })
            host.append({
                "elapsed_ms": ms,
                "working_set_bytes": (400 + bucket * 4) * mib,
                "private_bytes": (350 + bucket * 3) * mib,
                "gpu_vram_mib": 410.0 + bucket * 2.0,
                "gpu_temp_c": 55.0,
                "gpu_power_w": 65.0,
                "gpu_clock_mhz": 2610.0,
            })

        report = nm.summarize_soak_buckets(intervals, host_samples=host)
        self.assertEqual(report["live_samples"], 360)
        self.assertEqual(report["bucket_count"], 6)
        self.assertEqual(report["static_bytes"]["median_5min_mib"], [50.0, 51.0, 52.0, 53.0, 54.0, 55.0])
        # +1 MiB per 5-minute bucket = +12.0 MiB/hour linear slope.
        self.assertAlmostEqual(report["static_bytes"]["slope_mib_per_hour"], 12.0, places=2)
        self.assertEqual(report["vram_bytes"]["median_5min_mib"], [210.0, 212.0, 214.0, 216.0, 218.0, 220.0])
        self.assertAlmostEqual(report["vram_bytes"]["slope_mib_per_hour"], 24.0, places=2)
        self.assertEqual(report["host_working_set_bytes"]["median_5min_mib"], [400.0, 404.0, 408.0, 412.0, 416.0, 420.0])
        self.assertAlmostEqual(report["host_working_set_bytes"]["slope_mib_per_hour"], 48.0, places=2)

        # Missing interval must fail closed.
        with self.assertRaisesRegex(ValueError, "interval"):
            nm.summarize_soak_buckets(intervals[:40] + intervals[41:], host_samples=host)

        # Too short (<30 min after warmup) must fail closed unless allow_short=True.
        with self.assertRaisesRegex(ValueError, "30 minutes"):
            nm.summarize_soak_buckets(intervals[:200], host_samples=host)
        short = nm.summarize_soak_buckets(intervals[:200], host_samples=host, allow_short=True)
        self.assertEqual(short["bucket_count"], 3)

    def _golden_pins(self):
        return json.loads((Path(__file__).parents[1] / "extraction/editor-packs.json").read_text())

    def _make_native_run_fixture(self, preset="1440p_high", wall_us=4200, adapter="NVIDIA GeForce RTX 5060 Ti",
                                 fb_size=None, warm_ms=60_250, hitch_us=None, engine_err=False,
                                 adapter_api="1.4.357", rendering_driver="vulkan", scaling_3d_scale=1.0,
                                 vram_bytes=210_000_000, working_set_bytes=512 * 1024 * 1024,
                                 private_bytes=420 * 1024 * 1024, pads=("phoenixSteps", "serviceGate", "transitExit"),
                                 p99_spike_us=None):
        pins = self._golden_pins()
        if fb_size is None:
            fb_size = [2560, 1440] if preset == "1440p_high" else [1920, 1080]
        meta = {
            "preset": preset,
            "quality": "high" if preset == "1440p_high" else "performance",
            "os": "Windows",
            "adapter_name": adapter,
            "adapter_vendor": "NVIDIA" if "NVIDIA" in adapter else "AMD",
            "adapter_api": adapter_api,
            "rendering_driver": rendering_driver,
            "rendering_method": "forward_plus",
            "scaling_3d_scale": scaling_3d_scale,
            "window_size": fb_size,
            "fb_size": fb_size,
            "content_scale_mode": 1,
            "vsync_mode": 0,
            "max_fps": 0,
            "engine": "Godot Engine v4.7.2.stable.official.ed1daf0bf",
            "recipe_digest": "9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5",
            "warmup_ms": warm_ms,
        }
        warmup_rows = [self._frame(i, i + 1, i * 10, wall_us=8000 if i < 5 else 4200) for i in range(10)]
        run_records = []
        frames_by_run = []
        custom_pins = {}
        elapsed = warm_ms
        frame_cursor = 0
        for run_idx, pad in enumerate(pads):
            _, _, _, _, events, digest = pins["windows-exit-" + pad][0].split()
            ticks = 20
            custom_pins["windows-exit-" + pad] = [f"PASS Extraction {pad} {ticks} {events} {digest}"]
            rows = []
            # 20 ticks + 7 frozen choices at ticks 2..8 = 27 frames.
            tick_seq = [1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8] + list(range(9, 21))
            for k, t in enumerate(tick_seq):
                w = wall_us
                if hitch_us is not None and run_idx == len(pads) - 1 and k == 10:
                    w = hitch_us
                elif p99_spike_us is not None and run_idx == 0 and k == 25:
                    w = p99_spike_us
                elapsed += max(1, w // 1000)
                rows.append(self._frame(frame_cursor, t, elapsed, wall_us=w, vram=vram_bytes))
                frame_cursor += 1
            run_records.append({
                "run": run_idx,
                "pad": pad,
                "ticks": ticks,
                "frames": len(rows),
                "digest": digest,
                "events": events,
                "ms": elapsed,
            })
            frames_by_run.append(rows)
        host_samples = [
            {"elapsed_ms": warm_ms + 10, "working_set_bytes": working_set_bytes,
             "private_bytes": private_bytes, "page_faults": 5000,
             "gpu_util_pct": 42.0, "gpu_vram_mib": vram_bytes / (1024 * 1024), "gpu_temp_c": 54.0,
             "gpu_power_w": 55.0, "gpu_clock_mhz": 2610.0},
        ]
        api_header = (
            f"Vulkan {adapter_api} - Forward+ - Using Device #0: {meta['adapter_vendor']} - {adapter}"
            if rendering_driver == "vulkan"
            else f"{rendering_driver.upper()} {adapter_api} - Forward+ - Using Device #0: {meta['adapter_vendor']} - {adapter}"
        )
        log_lines = [
            "Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org",
            api_header,
            f"PASS native_bench {len(pads)}",
        ]
        if engine_err:
            log_lines.append("ERROR: Vulkan pipeline error")
        return meta, warmup_rows, run_records, frames_by_run, host_samples, custom_pins, log_lines

    def test_summarize_native_run_and_a15_gates_fail_closed_on_all_violations(self):
        # 1. Clean 1440p High passes all A15 gates.
        args = self._make_native_run_fixture(preset="1440p_high", wall_us=4200)
        summary = nm.summarize_native_run(*args)
        self.assertTrue(summary["a15"]["passed"])
        self.assertEqual(summary["steady_state"]["wall_us"]["p95"], 4200)
        self.assertEqual(summary["slow_frames"]["over_100ms_count"], 0)
        self.assertEqual(len(summary["runs"]), 3)

        # 2. 1080p Performance fails at 9.1 ms p95 (> 8.33 ms budget).
        args_1080_slow = self._make_native_run_fixture(preset="1080p_performance", wall_us=9100)
        s_1080 = nm.summarize_native_run(*args_1080_slow)
        self.assertFalse(s_1080["a15"]["passed"])
        self.assertFalse(s_1080["a15"]["checks"]["p95_within_budget"])

        # 3. Upscaled 1920x1080 framebuffer fails 1440p_high native resolution check.
        args_upscaled = self._make_native_run_fixture(preset="1440p_high", fb_size=[1920, 1080])
        s_up = nm.summarize_native_run(*args_upscaled)
        self.assertFalse(s_up["a15"]["passed"])
        self.assertFalse(s_up["a15"]["checks"]["native_fb_resolution"])

        # 4. Integrated AMD GPU fails discrete RTX target check.
        args_amd = self._make_native_run_fixture(preset="1440p_high", adapter="AMD Radeon(TM) 8060S Graphics")
        s_amd = nm.summarize_native_run(*args_amd)
        self.assertFalse(s_amd["a15"]["passed"])
        self.assertFalse(s_amd["a15"]["checks"]["discrete_target_gpu"])

        # 5. Single >100ms hitch fails A15 even when p95/p99 pass!
        args_hitch = self._make_native_run_fixture(preset="1440p_high", wall_us=4200, hitch_us=105_000)
        s_hitch = nm.summarize_native_run(*args_hitch)
        self.assertFalse(s_hitch["a15"]["passed"])
        self.assertFalse(s_hitch["a15"]["checks"]["no_hitch_over_100ms"])
        self.assertEqual(s_hitch["slow_frames"]["over_100ms_count"], 1)

        # 6. Engine error fails A15 even when all digests match.
        args_err = self._make_native_run_fixture(preset="1440p_high", engine_err=True)
        s_err = nm.summarize_native_run(*args_err)
        self.assertFalse(s_err["a15"]["passed"])
        self.assertFalse(s_err["a15"]["checks"]["zero_engine_errors"])

        # 7. Cold warmup (<60s) raises ValueError in non-smoke mode.
        args_cold = self._make_native_run_fixture(preset="1440p_high", warm_ms=59_000)
        with self.assertRaisesRegex(ValueError, "warmup"):
            nm.summarize_native_run(*args_cold)

        # 8. Corrupted U-14 digest raises ValueError.
        args_bad = list(self._make_native_run_fixture(preset="1440p_high"))
        args_bad[2][0]["digest"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "digest"):
            nm.summarize_native_run(*args_bad)

    def test_summarize_native_stress_validates_scales_digests_and_fails_closed(self):
        expected_digests = {
            25: "5bb9433ea3e4ca8194e0543ed42c0b76017629f9590681c8ac39d98bd1aec5f7",
            100: "895d6500c6c3cdeda7e6e740ee4b124df35006b08b4d88afebed17096bd00a92",
            500: "a711ae3b6f8415e1c6a144f3e95f096091a7151390fd8fe43851dd3f100ccc3b",
            1000: "273a1a9e83712b4d59c419b2b79c183277b6cd423dbe3b23459d1d93c3ba5e75",
        }
        meta = {
            "os": "Windows",
            "adapter_name": "NVIDIA GeForce RTX 5060 Ti",
            "adapter_vendor": "NVIDIA",
            "adapter_api": "1.4.357",
            "rendering_method": "forward_plus",
            "fb_size": [2560, 1440],
        }
        static_steps = [
            {"count": c, "chunks": 6, "setup_us": c * 2, "wall_us": [2500 + c // 20] * 30,
             "render_cpu_us": [700] * 30, "render_gpu_us": [1100 + c // 25] * 30,
             "draws": 24, "prims": c * 12, "vram_bytes": 180_000_000 + c * 64}
            for c in (10000, 25000, 50000, 100000)
        ]
        entity_steps = [
            {"count": c, "digest": expected_digests.get(c, "a" * 64),
             "coord_us": [c * 25] * 24, "wall_us": [c * 30 + 2000] * 24,
             "render_cpu_us": [800] * 24, "render_gpu_us": [1200] * 24,
             "vram_bytes": 200_000_000}
            for c in (25, 100, 250, 500, 1000)
        ]
        log_lines = [
            "Vulkan 1.4.357 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 5060 Ti",
            "PASS native_stress",
        ]
        report = nm.summarize_native_stress(meta, static_steps, entity_steps, [], log_lines, expected_digests)
        self.assertTrue(report["clean"])
        self.assertTrue(report["all_digests_matched"])
        self.assertEqual(len(report["static_multimesh"]), 4)
        self.assertEqual(len(report["simulated_entities"]), 5)
        self.assertEqual(report["static_multimesh"][-1]["count"], 100000)
        self.assertEqual(report["simulated_entities"][-1]["count"], 1000)
        # At 500 entities, wall_us = 17,000 us (> 16.67ms), while at 250 wall_us = 9,500 us (<= 16.67ms).
        self.assertEqual(report["capacity"]["entities_max_within_60hz"], 250)
        self.assertEqual(report["capacity"]["entities_max_within_120hz"], 100)

        # Bad Director digest must fail closed.
        bad_entities = [dict(e) for e in entity_steps]
        bad_entities[-1]["digest"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "digest"):
            nm.summarize_native_stress(meta, static_steps, bad_entities, [], log_lines, expected_digests)

        # Missing frame sample must fail closed.
        bad_static = [dict(s) for s in static_steps]
        bad_static[-1]["wall_us"] = []
        with self.assertRaisesRegex(ValueError, "empty"):
            nm.summarize_native_stress(meta, bad_static, entity_steps, [], log_lines, expected_digests)

    def test_parse_release_startup_log_verifies_rtx_forward_plus_and_rejects_errors(self):
        good_log = [
            "Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org",
            "Vulkan 1.4.357 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 5060 Ti",
            "",
            "READY Civic Pulse 9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5",
        ]
        parsed = nm.parse_release_startup_log(good_log)
        self.assertEqual(parsed["adapter_name"], "NVIDIA GeForce RTX 5060 Ti")
        self.assertEqual(parsed["vulkan_api"], "1.4.357")
        self.assertEqual(parsed["renderer"], "Forward+")
        self.assertEqual(parsed["recipe_digest"], "9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5")
        self.assertEqual(parsed["engine_errors"], 0)

        # Reject software/AMD GPU or missing READY or engine error.
        with self.assertRaisesRegex(ValueError, "READY"):
            nm.parse_release_startup_log(good_log[:2])
        with self.assertRaisesRegex(ValueError, "ERROR"):
            nm.parse_release_startup_log(good_log + ["ERROR: shader compile failed"])
        with self.assertRaisesRegex(ValueError, "RTX 5060 Ti"):
            nm.parse_release_startup_log([
                good_log[0],
                "Vulkan 1.4.357 - Forward+ - Using Device #1: AMD - AMD Radeon(TM) 8060S Graphics",
                good_log[3],
            ])

    def test_merge_host_telemetry_handles_utf8_bom_and_aligns_nvidia_smi(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp)
            proc_csv = p / "proc.csv"
            gpu_csv = p / "gpu.csv"
            # Write UTF-8 BOM intentionally to guard against PowerShell StreamWriter BOM.
            proc_csv.write_bytes(
                b"\xef\xbb\xbflocal_ts,elapsed_ms,working_set_bytes,peak_working_set_bytes,private_bytes,page_faults,cpu_ms\r\n"
                b"2026/12/13 17:30:40.000,1000,500000000,520000000,450000000,12000,1500\r\n"
            )
            gpu_csv.write_text(
                "2026/12/13 17:30:39.950, 28, 14, 2610, 16311, 49.5, 58.2, 2617\n"
                "2026/12/13 17:30:45.000, 10, 5, 2500, 16311, 46.0, 25.0, 2407\n",
                encoding="utf-8",
            )
            merged = nb.merge_host_telemetry(proc_csv, gpu_csv, nb._parse_local_ms("2026/12/13 17:30:39.000"))
            self.assertEqual(len(merged), 1)
            self.assertEqual(merged[0]["working_set_bytes"], 500_000_000)
            self.assertEqual(merged[0]["page_faults"], 12000)
            self.assertAlmostEqual(merged[0]["gpu_vram_mib"], 2610.0)
            self.assertAlmostEqual(merged[0]["gpu_temp_c"], 49.5)
            self.assertAlmostEqual(merged[0]["gpu_clock_mhz"], 2617.0)

    def test_soak_mode_rejects_empty_intervals_unbounded_growth_and_preserves_all_buckets(self):
        mib = 1024 * 1024
        args = self._make_native_run_fixture(preset="1440p_high", wall_us=4200)

        # 1. soak_mode=True MUST fail closed if interval_rows is missing or empty.
        with self.assertRaisesRegex(ValueError, "interval"):
            nm.summarize_native_run(*args, interval_rows=None, soak_mode=True)
        with self.assertRaisesRegex(ValueError, "interval"):
            nm.summarize_native_run(*args, interval_rows=[], soak_mode=True)

        # 2. 35 minutes after warmup (7 full 5-min buckets = 420 intervals starting at ms=0 steady-state)
        # must preserve ALL 7 buckets (not truncate to 6!).
        flat_intervals = []
        flat_host = []
        for i in range(420):
            ms = i * 5000 + 10
            flat_intervals.append({
                "ms": ms, "elapsed_ms": 60_250 + ms, "run": i // 60, "tick": (i % 60) * 200,
                "frames": i * 200, "static_bytes": 50 * mib, "vram_bytes": 260 * mib,
                "nodes": 420, "objects": 2950, "max_wall_us": 5500,
            })
            flat_host.append({
                "elapsed_ms": 60_250 + ms, "working_set_bytes": 800 * mib,
                "private_bytes": 700 * mib, "page_faults": 10000,
                "gpu_vram_mib": 260.0, "gpu_temp_c": 54.0, "gpu_power_w": 55.0, "gpu_clock_mhz": 2610.0,
            })
        clean_soak = nm.summarize_native_run(
            args[0], args[1], args[2], args[3], flat_host, args[5], args[6],
            interval_rows=flat_intervals, soak_mode=True,
        )
        self.assertEqual(clean_soak["soak_buckets"]["bucket_count"], 7)
        self.assertEqual(len(clean_soak["soak_buckets"]["static_bytes"]["median_5min_mib"]), 7)
        self.assertTrue(clean_soak["a15"]["checks"]["soak_memory_bounded"])
        self.assertTrue(clean_soak["a15"]["passed"])

        # 3. Unbounded monotonic memory growth across 6+ buckets must fail A15 soak_memory_bounded!
        leaky_intervals = []
        leaky_host = []
        for i in range(360):
            ms = i * 5000 + 10
            bucket = i // 60
            leaky_intervals.append({
                "ms": ms, "elapsed_ms": 60_250 + ms, "run": i // 60, "tick": (i % 60) * 200,
                "frames": i * 200,
                "static_bytes": (50 + bucket * 2) * mib,  # +24 MiB/hr strictly monotonic leak!
                "vram_bytes": 260 * mib,
                "nodes": 420, "objects": 2950, "max_wall_us": 5500,
            })
            leaky_host.append({
                "elapsed_ms": 60_250 + ms, "working_set_bytes": 800 * mib,
                "private_bytes": 700 * mib, "page_faults": 10000,
                "gpu_vram_mib": 260.0, "gpu_temp_c": 54.0, "gpu_power_w": 55.0, "gpu_clock_mhz": 2610.0,
            })
        leaky_soak = nm.summarize_native_run(
            args[0], args[1], args[2], args[3], leaky_host, args[5], args[6],
            interval_rows=leaky_intervals, soak_mode=True,
        )
        self.assertFalse(leaky_soak["a15"]["checks"]["soak_memory_bounded"])
        self.assertFalse(leaky_soak["a15"]["passed"])

        # 4. Monotonic node leak (even with flat memory) must also fail soak_memory_bounded.
        node_leak_intervals = []
        for i in range(360):
            ms = i * 5000 + 10
            bucket = i // 60
            node_leak_intervals.append({
                "ms": ms, "elapsed_ms": 60_250 + ms, "run": i // 60, "tick": (i % 60) * 200,
                "frames": i * 200, "static_bytes": 50 * mib, "vram_bytes": 260 * mib,
                "nodes": 420 + bucket * 5, "objects": 2950, "max_wall_us": 5500,
            })
        node_leak_soak = nm.summarize_native_run(
            args[0], args[1], args[2], args[3], leaky_host, args[5], args[6],
            interval_rows=node_leak_intervals, soak_mode=True,
        )
        self.assertFalse(node_leak_soak["a15"]["checks"]["soak_memory_bounded"])
        self.assertFalse(node_leak_soak["a15"]["soak_growth"]["checks"]["nodes"])
        self.assertFalse(node_leak_soak["a15"]["passed"])

    def test_a15_gates_fail_closed_on_budgets_caps_vulkan_scaling_routes_pass_marker_and_smoke(self):
        gib = 1024 * 1024 * 1024

        # 1. 1440p_high p95 > 16.67 ms fails.
        s = nm.summarize_native_run(*self._make_native_run_fixture(preset="1440p_high", wall_us=17_500))
        self.assertFalse(s["a15"]["checks"]["p95_within_budget"])
        self.assertFalse(s["a15"]["passed"])

        # 2. 1440p_high p95 OK (4.2ms), p99 > 22.22 ms (25.0ms) fails p99_within_budget!
        s = nm.summarize_native_run(*self._make_native_run_fixture(preset="1440p_high", wall_us=4200, p99_spike_us=25_000))
        self.assertTrue(s["a15"]["checks"]["p95_within_budget"])
        self.assertFalse(s["a15"]["checks"]["p99_within_budget"])
        self.assertFalse(s["a15"]["passed"])

        # 3. 1080p_performance p95 OK (4.2ms), p99 > 12.50 ms (14.0ms) fails p99_within_budget!
        s = nm.summarize_native_run(*self._make_native_run_fixture(preset="1080p_performance", wall_us=4200, p99_spike_us=14_000))
        self.assertTrue(s["a15"]["checks"]["p95_within_budget"])
        self.assertFalse(s["a15"]["checks"]["p99_within_budget"])
        self.assertFalse(s["a15"]["passed"])

        # 4. Peak VRAM > 12 GiB fails.
        s = nm.summarize_native_run(*self._make_native_run_fixture(vram_bytes=13 * gib))
        self.assertFalse(s["a15"]["checks"]["peak_vram_within_budget"])
        self.assertFalse(s["a15"]["passed"])

        # 5. Peak RAM (WorkingSet/Private) > 16 GiB fails.
        s = nm.summarize_native_run(*self._make_native_run_fixture(working_set_bytes=17 * gib))
        self.assertFalse(s["a15"]["checks"]["peak_ram_within_budget"])
        self.assertFalse(s["a15"]["passed"])

        # 6. Non-Vulkan driver (D3D12) or non-1.0 scaling_3d_scale fails forward_plus_vulkan.
        s_d3d = nm.summarize_native_run(*self._make_native_run_fixture(rendering_driver="d3d12", adapter_api="12.0"))
        self.assertFalse(s_d3d["a15"]["checks"]["forward_plus_vulkan"])
        self.assertFalse(s_d3d["a15"]["passed"])

        s_scaled = nm.summarize_native_run(*self._make_native_run_fixture(scaling_3d_scale=0.75))
        self.assertFalse(s_scaled["a15"]["checks"]["forward_plus_vulkan"])
        self.assertFalse(s_scaled["a15"]["passed"])

        # 7. Missing one of the 3 distinct routes raises ValueError in non-smoke mode.
        args_dup = self._make_native_run_fixture(pads=("phoenixSteps", "phoenixSteps", "phoenixSteps"))
        with self.assertRaisesRegex(ValueError, "routes"):
            nm.summarize_native_run(*args_dup)

        # 8. Missing PASS native_bench marker or FAIL native_bench line raises ValueError.
        args_no_pass = list(self._make_native_run_fixture())
        args_no_pass[6] = args_no_pass[6][:-1]
        with self.assertRaisesRegex(ValueError, "PASS native_bench"):
            nm.summarize_native_run(*args_no_pass)

        args_fail_line = list(self._make_native_run_fixture())
        args_fail_line[6] = args_fail_line[6] + ["FAIL native_bench run 2"]
        with self.assertRaisesRegex(ValueError, "FAIL native_bench"):
            nm.summarize_native_run(*args_fail_line)

        # 9. Smoke mode NEVER passes A15 qualification.
        s_smoke = nm.summarize_native_run(*self._make_native_run_fixture(warm_ms=2000), allow_smoke=True)
        self.assertFalse(s_smoke["a15"]["checks"]["qualifies_a15_not_smoke"])
        self.assertFalse(s_smoke["a15"]["passed"])

    def test_prepare_work_dir_rejects_git_repo_and_nonempty_win_work(self):
        with tempfile.TemporaryDirectory() as tmp:
            ext_out = Path(tmp) / "out1"
            ext_out2 = Path(tmp) / "out2"
            ext_work = Path(tmp) / "existing_work"
            ext_work.mkdir()
            (ext_work / "stale.txt").write_text("stale", encoding="utf-8")

            # Reject --out inside Git repo.
            with self.assertRaisesRegex(ValueError, "Git repository"):
                nb._prepare_work_dir(nb.ROOT / "tmp_forbidden_out", None)

            # Reject --win-work inside Git repo.
            with self.assertRaisesRegex(ValueError, "Git repository"):
                nb._prepare_work_dir(ext_out, nb.ROOT / "tmp_forbidden_work")

            # Reject non-empty --win-work.
            with self.assertRaisesRegex(ValueError, "non-empty"):
                nb._prepare_work_dir(ext_out2, ext_work)

            # Reject USS_WIN_WORK_DIR inside Git repo.
            with mock.patch.dict(os.environ, {"USS_WIN_WORK_DIR": str(nb.ROOT / "tmp_env_work")}):
                with self.assertRaisesRegex(ValueError, "Git repository"):
                    nb._prepare_work_dir(Path(tmp) / "out3", None)

    def test_load_frame_csv_validates_headers_and_integer_fields(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp)
            good_csv = p / "good.csv"
            good_csv.write_text(
                ",".join(nm.FRAME_CSV_COLUMNS) + "\n"
                + "0,1,60004,4200,10,800,600,900,1400,210,7400,210000000,50000000,420,2950\n",
                encoding="utf-8",
            )
            rows = nm.load_frame_csv(good_csv)
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]["wall_us"], 4200)

            bad_hdr = p / "bad_hdr.csv"
            bad_hdr.write_text("frame,tick,wall_us\n0,1,4200\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "CSV columns"):
                nm.load_frame_csv(bad_hdr)

            bad_val = p / "bad_val.csv"
            bad_val.write_text(
                ",".join(nm.FRAME_CSV_COLUMNS) + "\n"
                + "0,1,60004,not_an_int,10,800,600,900,1400,210,7400,210000000,50000000,420,2950\n",
                encoding="utf-8",
            )
            with self.assertRaises(ValueError):
                nm.load_frame_csv(bad_val)

    def test_clock_skew_alignment_uses_origin_unix_ms_for_sub_100ms_correlation(self):
        # Simulate 4.5s startup gap between PowerShell Process.Start (unix_ms=1_700_000_000_000)
        # and Godot origin_ms (origin_unix_ms=1_700_000_004_500), end-to-end through CSV merge.
        origin_unix_ms = 1_700_000_004_500
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp)
            proc_csv = p / "proc.csv"
            gpu_csv = p / "gpu.csv"
            proc_csv.write_text(
                "unix_ms,local_ts,elapsed_ms,working_set_bytes,peak_working_set_bytes,private_bytes,page_faults,cpu_ms\n"
                "1700000002000,2026/12/13 17:30:02.000,2000,100000000,100000000,90000000,1000,50\n"
                "1700000009480,2026/12/13 17:30:09.480,9480,500000000,500000000,450000000,20000,900\n"
                "1700000010520,2026/12/13 17:30:10.520,10520,440000000,500000000,450000000,35000,920\n",
                encoding="utf-8",
            )
            gpu_csv.write_text(
                "2026/12/13 17:30:10.500, 31, 12, 2600, 16311, 50.0, 60.0, 2610\n",
                encoding="utf-8",
            )
            raw_host = nb.merge_host_telemetry(proc_csv, gpu_csv, nb._parse_local_ms("2026/12/13 17:30:00.000"))

        aligned = nm.align_host_telemetry_to_origin(raw_host, origin_unix_ms)
        # Sample at unix 1_700_000_010_520 is 6020 ms after Godot origin (NOT 10520 ms!).
        self.assertEqual(aligned[1]["elapsed_ms"], 4980)
        self.assertEqual(aligned[1]["proc_elapsed_ms"], 9480)
        self.assertEqual(aligned[2]["elapsed_ms"], 6020)
        self.assertEqual(aligned[2]["proc_elapsed_ms"], 10520)

        rows = [
            self._frame(0, 100, 6000, wall_us=4000),
            self._frame(1, 101, 6015, wall_us=120_000),
        ]
        slow = nm.detect_slow_frames(rows, run_index=0, pad="phoenixSteps", host_samples=aligned)
        self.assertEqual(slow["over_100ms_count"], 1)
        corr = slow["events"][0]["host"]
        self.assertLessEqual(abs(corr["offset_ms"]), 100)
        self.assertEqual(corr["working_set_bytes"], 440_000_000)
        self.assertEqual(corr["working_set_delta_bytes"], -60_000_000)
        self.assertEqual(corr["page_faults_delta"], 15000)


if __name__ == "__main__":
    unittest.main()
