"""Pure A15 native Windows telemetry aggregation, outlier, gap & soak-drift validation."""
import csv
import re
import statistics


def nearest_rank_quantiles(values):
    """Return exact nearest-rank distribution without discarding outliers."""
    if not values:
        raise ValueError("cannot compute quantiles of an empty sample sequence")
    ordered = sorted(values)
    n = len(ordered)

    def rank(fraction_thousandths):
        idx = max(0, (n * fraction_thousandths + 999) // 1000 - 1)
        return ordered[min(idx, n - 1)]

    return {
        "n": n,
        "min": ordered[0],
        "p50": rank(500),
        "p95": rank(950),
        "p99": rank(990),
        "p999": rank(999),
        "max": ordered[-1],
        "mean": round(sum(ordered) / n, 3),
    }


NON_NEGATIVE_FIELDS = (
    "wall_us",
    "poll_us",
    "advance_us",
    "present_us",
    "render_cpu_us",
    "render_gpu_us",
    "draws",
    "prims",
    "vram_bytes",
    "static_bytes",
    "nodes",
    "objects",
)


def validate_frame_series(rows, expected_ticks, choices=7, allow_batched_smoke=False):
    """Fail closed on missing frames, tick gaps, non-monotonic time or negative counters."""
    if not rows:
        raise ValueError("empty frame sample series (count=0)")
    if not allow_batched_smoke and len(rows) != expected_ticks + choices:
        raise ValueError(
            f"unexpected frame sample count: got {len(rows)}, expected {expected_ticks + choices}"
        )
    if rows[0]["tick"] != 1:
        raise ValueError(f"first tick must be 1, got {rows[0]['tick']}")
    if not allow_batched_smoke and rows[-1]["tick"] != expected_ticks:
        raise ValueError(
            f"terminal tick mismatch: got {rows[-1]['tick']}, expected {expected_ticks}"
        )
    start_frame = rows[0]["frame"]
    prev_elapsed = None
    prev_tick = None
    for idx, row in enumerate(rows):
        if row["frame"] != start_frame + idx:
            raise ValueError(
                f"missing or duplicate frame index at row {idx}: got {row['frame']}, expected {start_frame + idx}"
            )
        for field in NON_NEGATIVE_FIELDS:
            if row[field] < 0:
                raise ValueError(f"negative measurement for {field} at frame {row['frame']}: {row[field]}")
        elapsed = row["elapsed_ms"]
        if prev_elapsed is not None and elapsed < prev_elapsed:
            raise ValueError(f"non-monotonic elapsed_ms at frame {row['frame']}: {elapsed} < {prev_elapsed}")
        prev_elapsed = elapsed
        tick = row["tick"]
        if prev_tick is not None and (tick - prev_tick) not in (0, 1):
            raise ValueError(f"missing or invalid tick jump at frame {row['frame']}: {prev_tick} -> {tick}")
        prev_tick = tick


def align_host_telemetry_to_origin(host_samples, origin_unix_ms):
    """Align external host telemetry elapsed_ms to Godot's exact origin_unix_ms clock."""
    if not host_samples or not origin_unix_ms:
        return list(host_samples or [])
    aligned = []
    for sample in host_samples:
        entry = dict(sample)
        if "unix_ms" in entry and entry["unix_ms"] is not None:
            if "proc_elapsed_ms" not in entry and "elapsed_ms" in entry:
                entry["proc_elapsed_ms"] = entry["elapsed_ms"]
            entry["elapsed_ms"] = int(entry["unix_ms"]) - int(origin_unix_ms)
        aligned.append(entry)
    return aligned


def _correlate_host(elapsed_ms, host_samples):
    if not host_samples:
        return None
    best_idx = min(range(len(host_samples)), key=lambda i: abs(host_samples[i]["elapsed_ms"] - elapsed_ms))
    cur = host_samples[best_idx]
    prev = host_samples[best_idx - 1] if best_idx > 0 else None
    return {
        "sample_elapsed_ms": cur["elapsed_ms"],
        "offset_ms": cur["elapsed_ms"] - elapsed_ms,
        "working_set_bytes": cur.get("working_set_bytes", 0),
        "private_bytes": cur.get("private_bytes", 0),
        "working_set_delta_bytes": (
            cur.get("working_set_bytes", 0) - prev.get("working_set_bytes", 0) if prev else 0
        ),
        "page_faults": cur.get("page_faults", 0),
        "page_faults_delta": (
            cur.get("page_faults", 0) - prev.get("page_faults", 0) if prev else 0
        ),
        "gpu_util_pct": cur.get("gpu_util_pct"),
        "gpu_vram_mib": cur.get("gpu_vram_mib"),
        "gpu_temp_c": cur.get("gpu_temp_c"),
        "gpu_power_w": cur.get("gpu_power_w"),
        "gpu_clock_mhz": cur.get("gpu_clock_mhz"),
    }


def detect_slow_frames(rows, run_index=0, pad="", warn_us=50_000, fail_us=100_000, host_samples=None):
    """Record every steady-state frame exceeding warn_us (50ms) or fail_us (100ms)."""
    events = []
    over_50 = 0
    over_100 = 0
    ordered_host = sorted(host_samples, key=lambda s: s["elapsed_ms"]) if host_samples else None
    for idx, row in enumerate(rows):
        wall_us = row["wall_us"]
        if wall_us <= warn_us:
            continue
        prev = rows[idx - 1] if idx > 0 else row
        is_fail = wall_us > fail_us
        over_50 += 1
        if is_fail:
            over_100 += 1
        event = {
            "severity": "fail_100ms" if is_fail else "warn_50ms",
            "run": run_index,
            "pad": pad,
            "frame": row["frame"],
            "tick": row["tick"],
            "elapsed_ms": row["elapsed_ms"],
            "wall_us": wall_us,
            "wall_ms": round(wall_us / 1000.0, 3),
            "poll_us": row["poll_us"],
            "advance_us": row["advance_us"],
            "present_us": row["present_us"],
            "render_cpu_ms": round(row["render_cpu_us"] / 1000.0, 3),
            "render_gpu_ms": round(row["render_gpu_us"] / 1000.0, 3),
            "draws": row["draws"],
            "prims": row["prims"],
            "vram_bytes": row["vram_bytes"],
            "vram_delta_bytes": row["vram_bytes"] - prev["vram_bytes"],
            "static_bytes": row["static_bytes"],
            "static_delta_bytes": row["static_bytes"] - prev["static_bytes"],
            "nodes": row["nodes"],
            "objects": row["objects"],
        }
        if ordered_host:
            event["host"] = _correlate_host(row["elapsed_ms"], ordered_host)
        events.append(event)
    return {
        "warn_threshold_us": warn_us,
        "fail_threshold_us": fail_us,
        "over_50ms_count": over_50,
        "over_100ms_count": over_100,
        "events": events,
    }


MIB = 1024 * 1024
GIB = 1024 * 1024 * 1024
REQUIRED_PADS = frozenset(("phoenixSteps", "serviceGate", "transitExit"))

# Documented A15 sustained 30-minute bounded-growth limits (post-warmup 5-min bucket medians).
SOAK_GROWTH_LIMITS = {
    "static_bytes": {"max_slope_mib_per_hour": 8.0, "monotonic_noise_floor_mib": 4.0},
    "vram_bytes": {"max_slope_mib_per_hour": 16.0, "monotonic_noise_floor_mib": 4.0},
    "host_working_set_bytes": {"max_slope_mib_per_hour": 64.0, "monotonic_noise_floor_mib": 16.0},
    "host_private_bytes": {"max_slope_mib_per_hour": 64.0, "monotonic_noise_floor_mib": 16.0},
    "nodes": {"max_median_drift": 64, "monotonic_noise_floor": 16},
    "objects": {"max_median_drift": 256, "monotonic_noise_floor": 64},
}


def _linear_slope_per_hour(bucket_medians_mib, bucket_ms):
    k = len(bucket_medians_mib)
    if k < 2:
        return 0.0
    xs = [i * (bucket_ms / 3_600_000.0) for i in range(k)]
    mx = sum(xs) / k
    my = sum(bucket_medians_mib) / k
    denom = sum((x - mx) ** 2 for x in xs)
    if denom == 0:
        return 0.0
    slope = sum((x - mx) * (y - my) for x, y in zip(xs, bucket_medians_mib)) / denom
    return round(slope, 3)


def _strictly_increasing(values):
    return len(values) >= 4 and all(b > a for a, b in zip(values, values[1:]))


def summarize_soak_buckets(
    interval_rows,
    warmup_ms=60_000,
    interval_ms=5_000,
    bucket_ms=300_000,
    required_buckets=6,
    host_samples=None,
    allow_short=False,
    host_origin_ms=None,
):
    """Validate continuous soak intervals and aggregate ALL complete 5-min memory-growth buckets."""
    if not interval_rows:
        raise ValueError("missing interval samples")
    prev_frames = -1
    for idx, row in enumerate(interval_rows):
        expected_lo = idx * interval_ms
        if not 0 <= row["ms"] - expected_lo < interval_ms:
            raise ValueError(
                f"missing or duplicate sampling interval at index {idx}: ms={row['ms']}, expected in [{expected_lo}, {expected_lo + interval_ms})"
            )
        if row["frames"] < prev_frames or row["static_bytes"] <= 0:
            raise ValueError(f"inconsistent interval sample at index {idx}")
        prev_frames = row["frames"]

    live = [r for r in interval_rows if r["ms"] >= warmup_ms]
    per_bucket = bucket_ms // interval_ms
    if not live:
        raise ValueError("no live samples after warmup")
    completed_buckets = len(live) // per_bucket
    if not allow_short and completed_buckets < required_buckets:
        raise ValueError(
            f"less than 30 minutes after warmup: got {completed_buckets} full 5-min buckets ({len(live)} samples), need {required_buckets}"
        )

    # Preserve ALL complete 5-minute buckets (never truncate bucket 7+ on >31 min soaks).
    bucket_count = completed_buckets if completed_buckets >= 1 else 1
    report = {
        "warmup_ms": warmup_ms,
        "interval_ms": interval_ms,
        "bucket_ms": bucket_ms,
        "live_samples": len(live),
        "bucket_count": bucket_count,
        "max_wall_us": max(r["max_wall_us"] for r in live),
    }

    def bucket_stats(values, is_bytes=False):
        if completed_buckets >= 1:
            slices = [values[b * per_bucket : (b + 1) * per_bucket] for b in range(bucket_count)]
        else:
            slices = [values]
        meds = [statistics.median(s) for s in slices if s]
        out = {
            "start": values[0],
            "peak": max(values),
            "end": values[-1],
            "median_5min": meds,
        }
        if is_bytes:
            meds_mib = [round(m / MIB, 3) for m in meds]
            out["median_5min_mib"] = meds_mib
            out["peak_mib"] = round(out["peak"] / MIB, 3)
            out["drift_mib"] = round((out["end"] - out["start"]) / MIB, 3)
            out["slope_mib_per_hour"] = _linear_slope_per_hour(meds_mib, bucket_ms)
        else:
            out["median_drift"] = round(meds[-1] - meds[0], 3) if len(meds) >= 2 else 0.0
        return out

    for key, is_bytes in (("static_bytes", True), ("vram_bytes", True), ("nodes", False), ("objects", False)):
        report[key] = bucket_stats([r[key] for r in live], is_bytes=is_bytes)

    if host_samples:
        h_origin = warmup_ms if host_origin_ms is None else host_origin_ms
        live_host = [h for h in host_samples if h["elapsed_ms"] >= h_origin]
        if live_host:
            for src_key, out_key in (("working_set_bytes", "host_working_set_bytes"),
                                     ("private_bytes", "host_private_bytes")):
                vals = [h[src_key] for h in live_host if src_key in h and h[src_key] is not None]
                if vals:
                    buckets_vals = [[] for _ in range(bucket_count)]
                    for h in live_host:
                        if src_key not in h or h[src_key] is None:
                            continue
                        b = int((h["elapsed_ms"] - h_origin) // bucket_ms)
                        if 0 <= b < bucket_count:
                            buckets_vals[b].append(h[src_key])
                    meds = [statistics.median(b) for b in buckets_vals if b]
                    meds_mib = [round(m / MIB, 3) for m in meds]
                    report[out_key] = {
                        "start": vals[0],
                        "peak": max(vals),
                        "end": vals[-1],
                        "peak_mib": round(max(vals) / MIB, 3),
                        "drift_mib": round((vals[-1] - vals[0]) / MIB, 3),
                        "median_5min": meds,
                        "median_5min_mib": meds_mib,
                        "slope_mib_per_hour": _linear_slope_per_hour(meds_mib, bucket_ms),
                    }
    return report


def evaluate_soak_growth(soak_buckets):
    """Evaluate A15 bounded-growth invariants across all 5-minute soak buckets."""
    checks = {}
    details = {}
    for key in ("static_bytes", "vram_bytes", "host_working_set_bytes", "host_private_bytes"):
        if key not in soak_buckets:
            continue
        series = soak_buckets[key]
        lim = SOAK_GROWTH_LIMITS[key]
        meds = series.get("median_5min_mib", [])
        slope = float(series.get("slope_mib_per_hour", 0.0))
        mono = _strictly_increasing(meds) and (meds[-1] - meds[0]) > lim["monotonic_noise_floor_mib"]
        within_slope = slope <= lim["max_slope_mib_per_hour"]
        ok = within_slope and not mono
        checks[key] = ok
        details[key] = {
            "slope_mib_per_hour": slope,
            "max_slope_mib_per_hour": lim["max_slope_mib_per_hour"],
            "monotonic_unbounded": mono,
            "passed": ok,
        }
    for key in ("nodes", "objects"):
        if key not in soak_buckets:
            continue
        series = soak_buckets[key]
        lim = SOAK_GROWTH_LIMITS[key]
        meds = series.get("median_5min", [])
        drift = (meds[-1] - meds[0]) if len(meds) >= 2 else 0.0
        mono = _strictly_increasing(meds) and drift > lim["monotonic_noise_floor"]
        within_drift = drift <= lim["max_median_drift"]
        ok = within_drift and not mono
        checks[key] = ok
        details[key] = {
            "median_drift": drift,
            "max_median_drift": lim["max_median_drift"],
            "monotonic_unbounded": mono,
            "passed": ok,
        }
    return {
        "passed": bool(checks) and all(checks.values()),
        "checks": checks,
        "details": details,
    }


A15_BUDGETS = {
    "1440p_high": {
        "fb_size": [2560, 1440],
        "quality": "high",
        "p95_ms": 16.67,
        "p99_ms": 22.22,
        "hitch_ms": 100.0,
        "peak_vram_gib": 12.0,
        "peak_ram_gib": 16.0,
    },
    "1080p_performance": {
        "fb_size": [1920, 1080],
        "quality": "performance",
        "p95_ms": 8.33,
        "p99_ms": 12.50,
        "hitch_ms": 100.0,
        "peak_vram_gib": 12.0,
        "peak_ram_gib": 16.0,
    },
}

_VULKAN_API_RE = re.compile(r"^1\.\d+(\.\d+)?$")


def _distribution_block(rows):
    out = {}
    for key in ("wall_us", "poll_us", "advance_us", "present_us", "render_cpu_us", "render_gpu_us"):
        q = nearest_rank_quantiles([r[key] for r in rows])
        out[key] = q
        if key in ("wall_us", "render_cpu_us", "render_gpu_us"):
            ms_key = key.replace("_us", "_ms")
            out[ms_key] = {k: (v if k == "n" else round(v / 1000.0, 3)) for k, v in q.items()}
    out["draws"] = nearest_rank_quantiles([r["draws"] for r in rows])
    out["prims"] = nearest_rank_quantiles([r["prims"] for r in rows])
    out["vram_bytes"] = {
        "start": rows[0]["vram_bytes"],
        "peak": max(r["vram_bytes"] for r in rows),
        "end": rows[-1]["vram_bytes"],
    }
    out["static_bytes"] = {
        "start": rows[0]["static_bytes"],
        "peak": max(r["static_bytes"] for r in rows),
        "end": rows[-1]["static_bytes"],
    }
    out["nodes"] = {
        "start": rows[0]["nodes"],
        "peak": max(r["nodes"] for r in rows),
        "end": rows[-1]["nodes"],
    }
    out["objects"] = {
        "start": rows[0]["objects"],
        "peak": max(r["objects"] for r in rows),
        "end": rows[-1]["objects"],
    }
    return out


def evaluate_a15_gates(summary, preset, target_gpu_substring="RTX 5060 Ti", vulkan_log_verified=True):
    """Evaluate A15 frame, hitch, VRAM, RAM, hardware, Vulkan, soak-growth and cleanliness gates."""
    if preset not in A15_BUDGETS:
        raise ValueError(f"unknown A15 preset: {preset}")
    budget = A15_BUDGETS[preset]
    meta = summary["meta"]
    steady = summary["steady_state"]
    host = summary.get("host_summary") or {}
    adapter = str(meta.get("adapter_name", ""))
    adapter_lower = adapter.lower()
    disallowed = any(tok in adapter_lower for tok in ("llvmpipe", "swiftshader", "microsoft basic", "radeon", "intel"))
    gpu_ok = bool(target_gpu_substring.lower() in adapter_lower and not disallowed)

    driver_name = str(meta.get("rendering_driver", "")).lower()
    api_str = str(meta.get("adapter_api", "")).strip()
    has_scale = "scaling_3d_scale" in meta and meta["scaling_3d_scale"] is not None
    scale_3d = float(meta["scaling_3d_scale"]) if has_scale else 0.0
    forward_plus_vulkan = (
        meta.get("rendering_method") == "forward_plus"
        and driver_name == "vulkan"
        and bool(_VULKAN_API_RE.match(api_str))
        and bool(vulkan_log_verified)
        and has_scale
        and abs(scale_3d - 1.0) < 1e-6
    )

    peak_vram_bytes = steady["vram_bytes"]["peak"]
    if host.get("gpu_vram_peak_mib"):
        peak_vram_bytes = max(peak_vram_bytes, int(host["gpu_vram_peak_mib"] * MIB))
    peak_ram_bytes = max(
        steady["static_bytes"]["peak"],
        host.get("working_set_peak_bytes", 0),
        host.get("private_peak_bytes", 0),
    )

    distinct_pads = {r["pad"] for r in summary.get("runs", [])}
    routes_ok = summary.get("smoke", False) or REQUIRED_PADS.issubset(distinct_pads)

    checks = {
        "native_windows_os": meta.get("os") == "Windows",
        "forward_plus_vulkan": forward_plus_vulkan,
        "discrete_target_gpu": gpu_ok,
        "native_fb_resolution": list(meta.get("fb_size", [])) == budget["fb_size"],
        "quality_matches_preset": meta.get("quality") == budget["quality"],
        "all_three_routes_covered": routes_ok,
        "p95_within_budget": steady["wall_ms"]["p95"] <= budget["p95_ms"],
        "p99_within_budget": steady["wall_ms"]["p99"] <= budget["p99_ms"],
        "no_hitch_over_100ms": summary["slow_frames"]["over_100ms_count"] == 0,
        "peak_vram_within_budget": peak_vram_bytes <= budget["peak_vram_gib"] * GIB,
        "peak_ram_within_budget": peak_ram_bytes <= budget["peak_ram_gib"] * GIB,
        "zero_engine_errors": summary["engine_errors"] == 0,
        "all_digests_matched": summary["all_digests_matched"],
        "qualifies_a15_not_smoke": not summary.get("smoke", False),
    }

    soak_growth = None
    if summary.get("soak_mode"):
        buckets = summary.get("soak_buckets")
        if buckets:
            soak_growth = evaluate_soak_growth(buckets)
            checks["soak_memory_bounded"] = soak_growth["passed"]
        else:
            checks["soak_memory_bounded"] = False

    out = {
        "preset": preset,
        "budget": budget,
        "measured": {
            "p95_ms": steady["wall_ms"]["p95"],
            "p99_ms": steady["wall_ms"]["p99"],
            "max_ms": steady["wall_ms"]["max"],
            "over_100ms_count": summary["slow_frames"]["over_100ms_count"],
            "peak_vram_gib": round(peak_vram_bytes / GIB, 4),
            "peak_ram_gib": round(peak_ram_bytes / GIB, 4),
        },
        "checks": checks,
        "passed": all(checks.values()),
    }
    if soak_growth is not None:
        out["soak_growth"] = soak_growth
    return out


def summarize_host_telemetry(host_samples):
    """Aggregate external Windows process and nvidia-smi GPU telemetry."""
    if not host_samples:
        return {}
    out = {"samples": len(host_samples)}
    for src, prefix in (
        ("working_set_bytes", "working_set"),
        ("private_bytes", "private"),
        ("gpu_vram_mib", "gpu_vram"),
        ("gpu_util_pct", "gpu_util"),
        ("gpu_temp_c", "gpu_temp_c"),
        ("gpu_power_w", "gpu_power_w"),
        ("gpu_clock_mhz", "gpu_clock_mhz"),
    ):
        vals = [s[src] for s in host_samples if s.get(src) is not None]
        if not vals:
            continue
        if prefix in ("working_set", "private"):
            out[f"{prefix}_start_bytes"] = vals[0]
            out[f"{prefix}_peak_bytes"] = max(vals)
            out[f"{prefix}_end_bytes"] = vals[-1]
        elif prefix == "gpu_vram":
            out["gpu_vram_start_mib"] = vals[0]
            out["gpu_vram_peak_mib"] = max(vals)
            out["gpu_vram_end_mib"] = vals[-1]
        else:
            out[f"{prefix}_min"] = min(vals)
            out[f"{prefix}_median"] = round(statistics.median(vals), 2)
            out[f"{prefix}_max"] = max(vals)
    pf = [s["page_faults"] for s in host_samples if s.get("page_faults") is not None]
    if pf:
        out["page_faults_start"] = pf[0]
        out["page_faults_end"] = pf[-1]
        out["page_faults_delta"] = pf[-1] - pf[0]
    return out


def summarize_native_run(
    meta,
    warmup_rows,
    run_records,
    frames_by_run,
    host_samples,
    golden_pins,
    log_lines,
    allow_smoke=False,
    interval_rows=None,
    soak_mode=False,
    target_gpu_substring="RTX 5060 Ti",
):
    """Validate and aggregate a full native Windows benchmark or soak capture."""
    if not allow_smoke and meta.get("warmup_ms", 0) < 60_000:
        raise ValueError(f"cold warmup rejected: warmup_ms={meta.get('warmup_ms')} < 60000")
    if not run_records or len(run_records) != len(frames_by_run):
        raise ValueError("mismatched run records and frame series")
    if not allow_smoke and len(run_records) < 3:
        raise ValueError(f"incomplete benchmark: got {len(run_records)} runs, need at least 3")
    if not allow_smoke:
        distinct_pads = {r["pad"] for r in run_records}
        if not REQUIRED_PADS.issubset(distinct_pads):
            raise ValueError(
                f"missing required extraction routes: got {sorted(distinct_pads)}, need {sorted(REQUIRED_PADS)}"
            )
    if any("FAIL native_bench" in line for line in log_lines):
        raise ValueError("incomplete run: FAIL native_bench recorded in engine log")
    expected_pass = f"PASS native_bench {len(run_records)}"
    if log_lines.count(expected_pass) != 1:
        raise ValueError(f"incomplete run: missing exact '{expected_pass}' marker in engine log")
    if soak_mode and not interval_rows:
        raise ValueError("missing interval samples in soak mode")

    aligned_host = align_host_telemetry_to_origin(host_samples, meta.get("origin_unix_ms"))

    engine_errors = sum(
        ("ERROR:" in line or "SCRIPT ERROR:" in line)
        for line in log_lines
    )
    vulkan_log_verified = any(
        _VULKAN_RE.match(line.strip()) and _VULKAN_RE.match(line.strip()).group("renderer") == "Forward+"
        for line in log_lines
    )

    all_steady_rows = []
    slow_events = []
    over_50 = 0
    over_100 = 0
    runs_summary = []
    for idx, (rec, rows) in enumerate(zip(run_records, frames_by_run)):
        pad = rec["pad"]
        pin_key = "windows-exit-" + pad
        if pin_key not in golden_pins:
            raise ValueError(f"unknown extraction pad: {pad}")
        actual_pin = "PASS Extraction {pad} {ticks} {events} {digest}".format(**rec)
        if golden_pins[pin_key] != [actual_pin]:
            raise ValueError(f"U-14 replay digest mismatch for {pad}: got {actual_pin}")
        validate_frame_series(rows, expected_ticks=rec["ticks"], choices=7, allow_batched_smoke=allow_smoke)
        slow = detect_slow_frames(rows, run_index=idx, pad=pad, host_samples=aligned_host)
        over_50 += slow["over_50ms_count"]
        over_100 += slow["over_100ms_count"]
        slow_events.extend(slow["events"])
        all_steady_rows.extend(rows)
        runs_summary.append({
            "run": idx,
            "pad": pad,
            "ticks": rec["ticks"],
            "rendered_frames": len(rows),
            "ms": rec["ms"],
            "digest": rec["digest"],
            "events": rec["events"],
            "timing": _distribution_block(rows),
            "slow_over_50ms": slow["over_50ms_count"],
            "slow_over_100ms": slow["over_100ms_count"],
        })

    summary = {
        "smoke": bool(allow_smoke),
        "soak_mode": bool(soak_mode),
        "meta": meta,
        "engine_errors": engine_errors,
        "clean": engine_errors == 0,
        "all_digests_matched": True,
        "warmup": _distribution_block(warmup_rows) if warmup_rows else {},
        "steady_state": _distribution_block(all_steady_rows),
        "slow_frames": {
            "warn_threshold_us": 50_000,
            "fail_threshold_us": 100_000,
            "over_50ms_count": over_50,
            "over_100ms_count": over_100,
            "events": slow_events,
        },
        "runs": runs_summary,
        "host_summary": summarize_host_telemetry(aligned_host),
    }
    if interval_rows is not None and (soak_mode or len(interval_rows) > 0):
        # Steady-state intervals emitted by native_bench.gd start at ms=0 after warmup
        # and carry elapsed_ms >= warmup_ms; legacy/combined series include warmup at ms=0.
        steady_based = (
            "steady_origin_offset_ms" in meta
            or ("elapsed_ms" in interval_rows[0] and interval_rows[0]["elapsed_ms"] >= meta.get("warmup_ms", 0) and interval_rows[0]["ms"] < 5000)
        )
        if steady_based:
            bucket_warmup_ms = 0
            host_origin_ms = meta.get("steady_origin_offset_ms", interval_rows[0].get("elapsed_ms", meta.get("warmup_ms", 60_000)))
        else:
            bucket_warmup_ms = meta.get("warmup_ms", 60_000)
            host_origin_ms = bucket_warmup_ms
        summary["soak_buckets"] = summarize_soak_buckets(
            interval_rows,
            warmup_ms=bucket_warmup_ms,
            host_samples=aligned_host,
            allow_short=allow_smoke or not soak_mode,
            host_origin_ms=host_origin_ms,
        )
    summary["a15"] = evaluate_a15_gates(
        summary,
        meta["preset"],
        target_gpu_substring=target_gpu_substring,
        vulkan_log_verified=vulkan_log_verified,
    )
    return summary


EXPECTED_STRESS_DIGESTS = {
    25: "5bb9433ea3e4ca8194e0543ed42c0b76017629f9590681c8ac39d98bd1aec5f7",
    100: "895d6500c6c3cdeda7e6e740ee4b124df35006b08b4d88afebed17096bd00a92",
    500: "a711ae3b6f8415e1c6a144f3e95f096091a7151390fd8fe43851dd3f100ccc3b",
    1000: "273a1a9e83712b4d59c419b2b79c183277b6cd423dbe3b23459d1d93c3ba5e75",
}


def summarize_native_stress(
    meta,
    static_steps,
    entity_steps,
    host_samples,
    log_lines,
    expected_digests=None,
):
    """Validate and aggregate progressive 100k static MultiMesh and 1k entity GPU stress runs."""
    if expected_digests is None:
        expected_digests = EXPECTED_STRESS_DIGESTS
    if "PASS native_stress" not in log_lines:
        raise ValueError("incomplete native stress run (missing PASS marker)")
    if not static_steps or not entity_steps:
        raise ValueError("missing static or entity stress series")
    engine_errors = sum(("ERROR:" in line or "SCRIPT ERROR:" in line) for line in log_lines)
    aligned_host = align_host_telemetry_to_origin(host_samples, meta.get("origin_unix_ms"))

    def ms_quantiles(us_values):
        q = nearest_rank_quantiles(us_values)
        return {k: (v if k == "n" else round(v / 1000.0, 3)) for k, v in q.items()}

    static_out = []
    for step in static_steps:
        wall_ms = ms_quantiles(step["wall_us"])
        cpu_ms = ms_quantiles(step["render_cpu_us"])
        gpu_ms = ms_quantiles(step["render_gpu_us"])
        static_out.append({
            "count": step["count"],
            "chunks": step["chunks"],
            "setup_ms": round(step["setup_us"] / 1000.0, 3),
            "wall_ms": wall_ms,
            "render_cpu_ms": cpu_ms,
            "render_gpu_ms": gpu_ms,
            "draws": step["draws"],
            "prims": step["prims"],
            "vram_bytes": step["vram_bytes"],
        })

    entity_out = []
    for step in entity_steps:
        count = step["count"]
        if count in expected_digests and step.get("digest") != expected_digests[count]:
            raise ValueError(
                f"Director stress digest mismatch at count={count}: got {step.get('digest')}, expected {expected_digests[count]}"
            )
        if len(step.get("coord_us", [])) != 24:
            raise ValueError(f"missing Director coordination samples at count={count}")
        entity_out.append({
            "count": count,
            "digest": step["digest"],
            "coord_ms": ms_quantiles(step["coord_us"]),
            "wall_ms": ms_quantiles(step["wall_us"]),
            "render_cpu_ms": ms_quantiles(step["render_cpu_us"]),
            "render_gpu_ms": ms_quantiles(step["render_gpu_us"]),
            "vram_bytes": step["vram_bytes"],
        })

    def max_within(entries, p95_limit_ms):
        passing = [e["count"] for e in entries if e["wall_ms"]["p95"] <= p95_limit_ms]
        return max(passing) if passing else 0

    return {
        "disclosure": "Synthetic GPU/CPU stress benchmark; not a shipping gameplay density guarantee.",
        "meta": meta,
        "engine_errors": engine_errors,
        "clean": engine_errors == 0,
        "all_digests_matched": True,
        "static_multimesh": static_out,
        "simulated_entities": entity_out,
        "capacity": {
            "static_max_within_60hz": max_within(static_out, 16.67),
            "static_max_within_120hz": max_within(static_out, 8.33),
            "entities_max_within_60hz": max_within(entity_out, 16.67),
            "entities_max_within_120hz": max_within(entity_out, 8.33),
        },
        "host_summary": summarize_host_telemetry(aligned_host),
    }


FRAME_CSV_COLUMNS = (
    "frame",
    "tick",
    "elapsed_ms",
    "wall_us",
    "poll_us",
    "advance_us",
    "present_us",
    "render_cpu_us",
    "render_gpu_us",
    "draws",
    "prims",
    "vram_bytes",
    "static_bytes",
    "nodes",
    "objects",
)


def load_frame_csv(path):
    """Parse a per-frame numeric CSV emitted by native_bench.gd."""
    rows = []
    with open(path, newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        if tuple(reader.fieldnames or ()) != FRAME_CSV_COLUMNS:
            raise ValueError(f"unexpected CSV columns in {path}: {reader.fieldnames}")
        for raw in reader:
            rows.append({col: int(raw[col]) for col in FRAME_CSV_COLUMNS})
    return rows


_VULKAN_RE = re.compile(
    r"^Vulkan\s+(?P<api>[0-9.]+)\s+-\s+(?P<renderer>Forward\+|Mobile|Compatibility)\s+-\s+Using Device #(?P<index>\d+):\s+(?P<vendor>[^-]+?)\s+-\s+(?P<name>.+?)\s*$"
)
_READY_RE = re.compile(r"^READY Civic Pulse ([a-f0-9]{64})$")


def parse_release_startup_log(lines, target_gpu_substring="RTX 5060 Ti"):
    """Verify native CivicPulse.exe Vulkan Forward+ startup log and reject engine errors."""
    errors = [line for line in lines if "ERROR:" in line or "SCRIPT ERROR:" in line]
    if errors:
        raise ValueError(f"engine ERROR recorded during native startup: {errors[0]}")
    engine = lines[0].split(" - ")[0].strip() if lines else ""
    vulkan_match = None
    ready_digest = None
    for raw in lines:
        line = raw.strip()
        m = _VULKAN_RE.match(line)
        if m:
            vulkan_match = m
        rm = _READY_RE.match(line)
        if rm:
            ready_digest = rm.group(1)
    if not vulkan_match:
        raise ValueError("missing Vulkan Forward+ device line in startup log")
    if ready_digest is None:
        raise ValueError("missing READY Civic Pulse marker in startup log")
    adapter_name = vulkan_match.group("name").strip()
    if target_gpu_substring and target_gpu_substring.lower() not in adapter_name.lower():
        raise ValueError(f"unexpected GPU adapter '{adapter_name}', expected '{target_gpu_substring}'")
    if vulkan_match.group("renderer") != "Forward+":
        raise ValueError(f"unexpected renderer '{vulkan_match.group('renderer')}', expected Forward+")
    return {
        "engine": engine,
        "vulkan_api": vulkan_match.group("api"),
        "renderer": vulkan_match.group("renderer"),
        "device_index": int(vulkan_match.group("index")),
        "adapter_vendor": vulkan_match.group("vendor").strip(),
        "adapter_name": adapter_name,
        "recipe_digest": ready_digest,
        "engine_errors": 0,
    }
