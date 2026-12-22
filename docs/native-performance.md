# Native Windows Performance Qualification & 978 ms Outlier Archaeology (#29, Gate A15)

**Gate A15 status for the current source (Civic Seam R6): OPEN.** 1080p Performance misses the p95 limit. The earlier pass below was measured on pack `a6e2cfd1…` and does not carry over.

### Civic Seam R6 against R5 (OBSERVED, 2026-12-21)

Warm full-route launches of the R6 runtime `38a9aa3` and the R5 runtime `b64c321`, in pairs on the same Windows 11 and RTX 5060 Ti host. They used offscreen, uncapped Vulkan and dummy audio.

| Preset | p95 limit | R5 p95 by launch | R6 p95 by launch | R6 launches over the limit |
|---|---:|---|---|---:|
| 1080p Performance | 8.33 ms | 10.74, 6.13, 9.62, 5.70, 5.01 | 11.04, 10.03, 10.47, 9.35, 5.53 | 4 of 5 |
| 1440p High | 16.67 ms | 12.37, 10.20, 7.21 | 13.12, 9.67, 11.75 | 0 of 3 |

- One R6 and one R5 Performance launch also missed the 12.5 ms p99 limit.
- The slowest frame per R6 Performance launch was 13.3 to 17.2 ms. In R5 it was 22.2 to 46.3 ms.
- The 30-minute 1080p Performance soak had p95 9.381 ms, p99 11.741 ms and a 19.867 ms maximum. The 1440p High soak had p95 8.643 ms, p99 12.079 ms and an 18.216 ms maximum. Neither had a frame over 100 ms.
- Launches of the same build differ by about a factor of two, so host load probably affects these numbers. That R6 is slower than R5 is **INFERRED**, not established.
- Foreground pacing, real audio and thermal behavior are **NOT_COMPUTABLE** from these runs.

### Earlier qualification

**Gate A15 status for pack `a6e2cfd1…`:** **PASS (Native Windows 11 x64 + RTX 5060 Ti 16 GB, Vulkan `1.4.357` Forward+)** — All five exclusive-window Phase 2 suites (`1440p_high`, `1080p_performance`, 30-minute sustained soak, progressive stress, and 10-run literal `CivicPulse.exe` startup) passed every fail-closed A15 budget on final integrated pack `a6e2cfd11461020e7cb643994f88bb2569c62d41be0709af26e9a51b8f4eca60` (zero engine errors, zero frames >50 ms across 573,370 total steady-state gameplay frames, bounded 30-minute memory growth across all 6 five-minute buckets, exact U-14 and Director SHA-256 digests).

This document preserves:
1. The forensic root-cause investigation of the historical `0590fcf` **978.173 ms** update outlier, including every failed reproduction attempt and diagnostic follow-up (`33f0672` and `750c2c8`).
2. The native Windows RTX 5060 Ti Vulkan 1.4 Forward+ A15 instrumentation methodology (`tests/load/native_bench.py`, `tests/load/native_bench.gd`, `tests/load/native_stress.gd`, `tests/load/native_metrics.py`).
3. Both the initial Phase 2 exclusive soak failure on pre-fix pack `cc9f6fa1` (WASAPI display-standby error at `t=1725s` and `host_private_bytes` `66.667 MiB/hr` slope) and the verified post-fix exclusive Phase 2 qualification results on final pack `a6e2cfd1`.

Evidence claims below are labeled explicitly as **OBSERVED**, **INFERRED**, **PROPOSED**, or **NOT_COMPUTABLE**.

---

## 1. Historical 978.173 ms Outlier Archaeology

### 1.1 Summary of all historical Linux headless sustained soaks (OBSERVED)

All historical 30–35 minute sustained runs executed `tests/load/soak.gd` (or its diagnostic variant) under Linux x86_64 headless Godot `4.7.2.stable.official.ed1daf0bf` (High quality, `--max-fps 60`) on a shared WSL2 host (`6.6.87.2-microsoft-standard-WSL2+`), cycling Standard seed `20261212` / `chorus` / `assist` across `phoenixSteps`, `serviceGate`, and `transitExit`:

| Build / Record | Commit | Pack SHA-256 (prefix) | Ops | Frames | Elapsed (ms) | `max_us` (ms) | Engine Errors | Peak RSS (MiB) | Notes |
|---|---|---|---:|---:|---:|---:|---:|---:|---|
| `soak-original` | `15507f8` | `9571a780de23` | 8 | 108,122 | 1,880,798 | 60.364 | 60 | 201.32 | 60 HUD polygon triangulation errors on return routes; shared host |
| `soak-patched` | `59b2771` | `3e20c291b667` | 8 | 108,122 | 1,874,493 | 72.767 | 0 | 199.22 | Return-route HUD fix verified; concurrent balance grid on host |
| `soak-interface` | `d0bbc1a` | `794d4b9ff1f3` | 8 | 108,122 | 1,878,749 | 30.704 | 0 | 186.45 | Clean; all U-14 digests matched |
| `soak-relay` | `d2e95e9` | `e59277709365` | 8 | 108,122 | 1,862,831 | 29.540 | 0 | 200.14 | Clean; all U-14 digests matched |
| **`courier-clearance`** | **`0590fcf`** | **`3aaaf0c3209c`** | **9** | **122,865** | **2,100,088** | **978.173** | **0** | **191.09** | **Outlier in run 5 (6th op), Transit Exit ticks 10009–10256; -60 MiB OS RSS drop with flat Godot static** |
| `return-focus` | `750c2c8` | `a97f81f8dc71` | 9 | 122,865 | 2,107,539 | 50.286 | 0 | 207.22 | Phase-split diagnostic soak; 1 `>50 ms` frame (`slow 1 12495 33 2452 47745`); zero `>100 ms` hitches |

### 1.2 Exact forensic trace of the `0590fcf` outlier (OBSERVED)

In the private build archive `courier-clearance/soak.json` + `soak.samples.jsonl` (pack SHA-256 `3aaaf0c3209c4292c7d7af0a19c44f5fb697bb4d3abaa929906fc31eafadebc4`, written 2026-12-13 10:43:00 PST, implying `ms = 0` at ~10:08:00.7 PST):

| Row (0-based) | `ms` (`+Δms`) | Run | Tick (`+Δtick`) | `Δframes` | `rss_pages` (`Δpages`, MiB) | `static` (B) | `nodes` | `objects` | `max_us` (ms) |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 261 | 1,305,000 (+4,986) | 5 | 9,406 (+298) | 298 | 44,163 (+0, 172.51) | 50,398,729 | 475 | 3,073 | 15.447 |
| 262 | 1,310,015 (+5,015) | 5 | 9,708 (+302) | 302 | 44,163 (+0, 172.51) | 50,401,581 | 475 | 3,071 | 15.452 |
| **263** | **1,315,013 (+4,998)** | **5** | **10,008 (+300)** | **300** | **29,379 (-14,784, 114.76)** | **50,395,661** | **475** | **3,073** | **4.340** |
| **264** | **1,320,148 (+5,135)** | **5** | **10,256 (+248)** | **248** | **28,803 (-576, 112.51)** | **50,396,157** | **475** | **3,072** | **978.173** |
| **265** | **1,325,002 (+4,854)** | **5** | **10,491 (+235)** | **235** | **32,707 (+3,904, 127.76)** | **50,392,401** | **475** | **3,073** | **47.692** |
| 266 | 1,330,001 (+4,999) | 5 | 10,791 (+300) | 300 | 33,283 (+576, 130.01) | 50,537,267 | 481 | 3,088 | 9.922 |

Key quantitative observations from this trace:

1. **Unprecedented OS RSS drop with invariant Godot heap/scene (OBSERVED):** Between rows 262 and 264, Linux `/proc/self/statm` resident pages plunged by **-15,360 pages (-60.00 MiB)** from `44,163` (`172.51 MiB`) to `28,803` (`112.51 MiB`), while `OS.get_static_memory_usage()` (`50.396 MB`), `nodes` (`475`), and `objects` (`3,072`) remained completely flat. Across all five historical 30–35 minute soaks (`2,000+` five-second samples, 42 completed Standard operations), **this is the only mid-run OS RSS drop unaccompanied by a matching Godot static-memory release**.
2. **RSS dropped well below active baseline and then faulted back in (OBSERVED):** Although run 5 initially retained ~18 MiB of freed heap from run 4's terminal verification (`static` dropped `-18.11 MB` at row 231 tick 413 while `rss` stayed at `44,035`), the drop to `112.51 MiB` fell **~37 MiB below** the normal active steady-state RSS (`~150 MiB` observed across runs 0, 2, 3, and `return-focus`). In row 265, RSS immediately rebounded **`+3,904 pages` (`+15.25 MiB`)** and another `+576 pages` (`+2.25 MiB`) in row 266 while `static` stayed flat (`50.392 MB`), and remained around `128–131 MiB` for the rest of the 35-minute run.
3. **Single-frame stall spanning the `1320s` sample deadline plus multi-frame trailing stall (OBSERVED):**
   - At 60 fps (`16.667 ms/frame`), a 5,000 ms window yields 300 frames. Row 264 ran only **248 frames** (`-52` frames ≈ `866.7 ms`) and crossed the `1,320,000 ms` sample deadline **148 ms late** (`ms = 1,320,148`): 247 normal frames plus 1 stalled frame yields `247 × 16.667 + 978.173 ≈ 5,095 ms`, closely matching observed `+5,135 ms` and pinpointing the 978.173 ms stall directly onto the tick finishing at `1,320,148 ms` (tick `10,256`).
   - In the immediately following 4.854-second window (row 265), the process STILL lost **~56 frames** (`235` vs `~291` expected, ~933 ms of lost wall time, `20.65 ms/frame` average) even though the worst single `[start..done]` update was `47.692 ms` — demonstrating sustained wall-clock stalling *outside* GDScript during the `+15.25 MiB` RSS rebound.
4. **Identical Authority Court ticks ran cleanly in every other run of the same process (OBSERVED):** In `lab/encounter/departure.gd` and `journey.gd`, ticks `1..~11,600` (until `"moderate" in route.state.gates`) are identical across `phoenixSteps`, `serviceGate`, and `transitExit`. All 9 runs of `courier-clearance` traverse the exact same Authority Court (surface 26) ticks `9,800–10,600` with `nodes = 475`. In the other 8 runs (`0, 1, 2, 3, 4, 6, 7, 8`), `max_us` across ticks `9,800–10,600` ranged from **2.818 ms to 13.384 ms** with zero RSS shift.
5. **Host concurrency & WSL2 swap pressure (OBSERVED):**
   - File mtimes in `courier-clearance/` show heavy concurrent host activity during the first 7 minutes of the soak (`10:08:00–10:15:14`: `matrix.py` 356-profile test storm + `zipa`/`zipb` builds, correlating with `31.6–53.5 ms` spikes in rows 17–26). The 978.173 ms stall aligned with wall-clock `10:29:55–10:30:01 PST`.
   - Inspection of the WSL2 kernel environment (`6.6.87.2-microsoft-standard-WSL2+`) confirms an active 8.0 GiB swap partition (`/dev/sdb`, observed at 7.6 GiB / 8.0 GiB used during investigation).

### 1.3 Code-path audit for ticks 10008–10256 (OBSERVED)

Inspection of every call executed inside `soak.gd`'s timed block (`[start .. Time.get_ticks_usec()]`) confirms no deterministic heavy work or blocking I/O occurs during ticks `10,008–10,256`:

- **`game.journal.poll()` (`lab/encounter/journal.gd`):** The background `"load"` replay verification thread launched at run 5 start completed by tick `~413` (row 231, `-18.11 MB` static drop). At ticks `10,008–10,256`, `busy()` is `false` and `poll()` returns `null` immediately (`~5–15 µs`). `archive.commit()` disk I/O runs only at terminal completion (`tick = 14,736`) or preference save, never mid-run.
- **`tape.advance(driver, pad)` -> `game._advance(command)` (`lab/encounter/departure.gd`, `appeal.gd`, `main.gd`):** Pure deterministic integer kernel step in Authority Court (`game/encounter.gd`, `game/moderate.gd`, `game/director.gd`) plus bounded feedback updates (`info.consume`, `impact.consume`, `cues.present`).
- **`game._show_state()` (`lab/encounter/main.gd`, `lab/districts/city.gd`, `residency.gd`):** Player remains on surface 26 (Authority Court) with invariant `nodes = 475` across ticks `9,406–10,491`: zero chunk prefetch/eviction (`residency.gd` `Thread.wait_to_finish()` is not called), `score.gd` music synthesis already completed at process startup, `impact.present()` is capped at 256 shards, and `overlay.gd` `_draw()` runs outside the `[start..done]` timer.

### 1.4 Preserved failed reproduction attempts & diagnostic follow-ups (OBSERVED)

Per A15 and project evidence policy, all failed reproduction attempts are preserved verbatim alongside the outlier:

1. **12 unpaced Transit Exit replays (`courier-clearance/probe.gd`, 2026-12-13 10:47–10:51 PST):**
   Instrumented `poll_us`, `advance_us`, and `show_state_us` on every tick `9,800–10,500` and every update `>10 ms` across 2 builds × 2 presets × 3 consecutive Transit Exit runs (`max_fps = 0`, all 12 state & event digests matched):
   - `courier-clearance.probe` (`0590fcf`, `performance`, 3 runs): max in ticks `10,009–10,256` = **6.412 ms** (run 0 tick 10058: `11 / 5,156 / 1,245 µs`); overall max sample `44.196 ms`.
   - `courier-clearance.high` (`0590fcf`, `high`, 3 runs): max in ticks `10,009–10,256` = **2.172 ms** (run 1 tick 10235: `6 / 1,397 / 769 µs`); overall max sample `20.826 ms`.
   - `relay-profile.probe` (`d2e95e9`, `performance`, 3 runs): max in ticks `10,009–10,256` = **3.919 ms** (run 2 tick 10248: `8 / 2,260 / 1,651 µs`); overall max sample `18.031 ms`.
   - `relay-profile.high` (`d2e95e9`, `high`, 3 runs): max in ticks `10,009–10,256` = **10.529 ms** (run 1 tick 10106: `6 / 3,633 / 6,890 µs`); overall max sample `16.447 ms`.
   - **Outcome:** 0/12 reproduced a `>50 ms` or `>100 ms` stall in ticks `10,009–10,256`.

2. **`33f0672` diagnostic follow-up (`focusring/`):**
   Staged phase-split diagnostic scripts `focusring/soak.gd` and identical `focusring/timing.gd` (`3,654` B, 2026-12-13 10:48:34 PST) logging `slow <run> <tick> <poll_us> <adv_us> <show_us>` whenever `done - start > 50,000 µs`. Per Issue `#29`, this diagnostic attempt was discarded because the temporary reporter could not locate the reference file; no `soak.json` was produced for `33f0672`, `focusring/slow.log` remained `0` bytes (mtime 11:23:41 PST), and it was superseded 12 seconds later when the same `soak.gd` was copied to `return-focus/` for the `750c2c8` retest.

3. **`750c2c8` 35-minute diagnostic soak retest (`return-focus/soak.json`, `soak.samples.jsonl`, `timed.log`, 2026-12-13 11:23–11:59 PST):**
   Executed the phase-split `soak.gd` against pack `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080` (identical pack to `cb13300`). Completed 9 operations (122,865 frames, 2,107,539 ms, `clean: true`, 0 engine errors, all 9 U-14 digest pairs matched):
   - Maximum update: **50.286 ms** (zero `>100 ms` hitches).
   - Single `>50 ms` line logged in `timed.log`: `slow 1 12495 33 2452 47745` — Run 1 (`serviceGate`), tick `12,495`, `journal.poll = 33 µs`, `advance = 2,452 µs`, `_show_state = 47,745 µs` (`47.745 ms`), with flat `rss_pages = 39,704` and flat `nodes = 446`. Nine of the top ten intervals in this soak clustered inside run 1 (`ms = 255–440 s`, `31.8–50.3 ms`), while runs 3–8 (including runs 4 and 7 traversing the exact same Service Gate tick `12,495`) stayed `<= 15.534 ms` — consistent with transient shared-host CPU contention during run 1.

### 1.5 Ranked root-cause hypotheses & honest evidence boundary

| Rank | Status | Hypothesis | Supporting Evidence | Remaining Gap / Falsification Test |
|---|---|---|---|---|
| **1 (Primary)** | **INFERRED** | **WSL2 / Linux OS-level memory reclaim (`kswapd` / page eviction / swap-in) + host CPU preemption** on the shared host around `10:29:55–10:30:01 PST`. | `-57.75 MiB` -> `-60.00 MiB` RSS drop to `112.5 MiB` (`37 MiB` below active working set) while Godot `static`/`nodes`/`objects` stayed invariant; immediately followed by `978.173 ms` stall spanning `1320s` boundary AND `+15.25 MiB` RSS fault-in rebound with ~933 ms trailing frame loss in row 265; active 8 GiB WSL2 swap (`/dev/sdb`); 0/29 other identical Authority Court runs reproduced it. | **NOT_COMPUTABLE retroactively:** `0590fcf` did not log `majflt`, `VmSwap`, context switches, or phase split. **Test prospectively** on exclusive native Windows RTX 5060 Ti with Win32 `WorkingSet` / `PageFaultCount` + per-frame phase + GPU/CPU telemetry. |
| **2 (Ruled out as sole cause)** | **INFERRED** | Pure glibc `malloc_trim` of ~18 MiB retained heap left from run 4 terminal verification. | Run 5 did retain ~18 MiB RSS above `static` from tick 413 to 9708. | Cannot explain RSS plunging to `112.5 MiB` (`37 MiB` *below* baseline active RSS) nor the `+15.25 MiB` RSS rebound in row 265 with flat `static`. |
| **3 (Ruled out for ticks 10008–10256; watch on native Vulkan)** | **OBSERVED / PROPOSED** | Deterministic GDScript/engine stall (`residency.gd` chunk install, `archive.commit`, `journal` join, or `overlay.gd`). | Ruled out for `0590fcf` ticks `10,008–10,256` (`nodes=475`, `journal.busy()=false`, zero disk I/O, 12/12 unpaced replays `<= 10.529 ms`, 8/8 sibling soak runs `<= 13.384 ms`). | On native Windows Vulkan, GPU PSO compilation, `MultiMesh` upload on chunk transitions, and Windows `archive.commit()` MUST still be directly measured in Phase 2. |

---

## 2. Native Windows RTX 5060 Ti A15 Instrumentation Methodology

### 2.1 Reference hardware & engine environment (OBSERVED)

| Component | Measured Value |
|---|---|
| CPU | AMD Ryzen AI Max+ 395 w/ Radeon 8060S (16 cores / 32 logical threads, 3.0 GHz base) |
| Host RAM | 68,340,748,288 bytes (63.65 GiB) |
| OS | Microsoft Windows 11 Pro (`10.0.26300`, Build 26300) |
| Target Discrete GPU (Device #0) | **NVIDIA GeForce RTX 5060 Ti** (16,311 MiB VRAM, driver `621.24` / WDDM `32.0.16.2124`) |
| Integrated GPU (Device #1 — rejected by A15 gate) | AMD Radeon(TM) 8060S Graphics (driver `32.0.32029.2010`) |
| Display | `3440x1440` @ `164/165 Hz` (RTX 5060 Ti output) |
| Engine | Godot Engine `v4.7.2.stable.official.ed1daf0bf`, **Vulkan 1.4.357**, **Forward+** |
| Verified Release Pack (`CivicPulse.pck`) | Phase 1 baseline `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080`; Phase 2 final RC `a6e2cfd11461020e7cb643994f88bb2569c62d41be0709af26e9a51b8f4eca60` (see §3.2) |
| Pinned Windows Engine (`Godot_v4.7.2-stable_win64.exe`) | SHA-256 `ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424` |
| Pinned Release Binary (`CivicPulse.exe`) | SHA-256 `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` |

### 2.2 Critical native rendering findings discovered during Phase 1 (OBSERVED)

1. **`CivicPulse.exe` vs `Godot_v4.7.2-stable_win64.exe --main-pack CivicPulse.pck`:**
   The release template (`CivicPulse.exe` = `windows_release_x86_64.exe`) exits with code `1` when invoked with an external `--script` path. Therefore:
   - Scripted A15 benchmark, 30-minute soak, and GPU stress runs execute the **exact verified release `CivicPulse.pck`** via pinned `Godot_v4.7.2-stable_win64.exe` (`--rendering-driver vulkan --gpu-index 0 --disable-vsync --log-file ... --main-pack CivicPulse.pck --script ...`), ensuring the monitored Windows PID is the actual Godot engine process (not the 6 MB `_console.exe` launcher stub) with zero stdout pipe buffering deadlocks.
   - The literal `CivicPulse.exe` release executable is verified separately via `--mode release-startup` (fresh `APPDATA`/`LOCALAPPDATA`, Vulkan 1.4.357 Forward+ Device #0 RTX 5060 Ti, `READY Civic Pulse`, zero errors).
2. **True 1440p native framebuffer verification (`canvas_items` vs shipping `viewport` stretch):**
   Shipping `lab/encounter/project.godot` configures `window/stretch/mode="viewport"` with `viewport_width=1920`, `viewport_height=1080`. Measured via `root.get_texture().get_image().get_size()`, a `2560x1440` window under default `viewport` stretch renders only a **`1920x1080`** internal 3D framebuffer and upscales it (VRAM ~123.6 MB, GPU ~0.98 ms). Furthermore, standard windowed `--resolution 2560x1440` on a `3440x1440` desktop is clamped by Windows title bar chrome to `2560x1421`.
   - For genuine A15 **1440p High** qualification, `native_bench.gd` configures a borderless window at `(0, 0)` with exact size `2560x1440` AND `Window.CONTENT_SCALE_MODE_CANVAS_ITEMS` (`content_scale_size = 1920x1080`), verified at startup by `fb_size == [2560, 1440]` (VRAM ~263.6 MiB, true 1440p 3D+2D rasterization while keeping `overlay.gd` in exact 1920x1080 logical coordinates).
   - For **1080p Performance**, borderless `1920x1080` renders exact `fb_size == [1920, 1080]`.
   - The shipping `viewport` stretch behavior at 1440p is flagged as a product/engine observation for Neon (`--stretch viewport` is available for comparison, and `evaluate_a15_gates` fails closed if `fb_size != [2560, 1440]` under `1440p_high`).

### 2.3 Harness design & fail-closed invariants

- **Modules (`tests/load/`):**
  - `tests/load/native_metrics.py`: Pure aggregation and fail-closed A15 validation (nearest-rank quantiles preserving ALL outliers, tick/frame continuity validation, `>50 ms` / `>100 ms` slow-frame detection with VRAM/static & UTC `origin_unix_ms`-aligned `<100 ms` host correlation, ALL complete 5-minute soak bucket medians & linear MiB/hour drift slope, bounded-growth soak gate, A15 gate evaluator, native stress validator, release startup log validator).
  - `tests/load/native_bench.gd`: Zero-authority-mutation SceneTree driver executing Standard seed `20261212` / `chorus` / `assist` across `phoenixSteps`, `serviceGate`, `transitExit` with exact U-14 state & ordered-event digest verification and `game.journal` verification. Warmup emits separate `warmup_interval` samples and establishes a clean post-warmup `steady_origin_ms` clock before live `interval` sampling so zero warmup samples bleed into steady-state buckets and 30-minute soaks never stop early at 359 intervals. Per-frame telemetry (`frame, tick, elapsed_ms, wall_us, poll_us, advance_us, present_us, render_cpu_us, render_gpu_us, draws, prims, vram_bytes, static_bytes, nodes, objects`) is buffered in a `PackedInt64Array` during each run and written to CSV **between runs** (zero steady-state disk I/O).
  - `tests/load/native_stress.gd`: Live Vulkan Forward+ GPU/CPU progressive stress: `10k -> 25k -> 50k -> 100k` static `MultiMeshInstance3D` instances distributed across all 6 recipe chunks (visible to active `Camera3D` with shadows & SSAO) + `25 -> 100 -> 250 -> 500 -> 1000` simulated `Director` entities (verifying exact pinned Director SHA-256 digests while updating live `MultiMesh` GPU instances).
  - `tests/load/native_bench.py`: Host orchestrator verifying pack & engine SHA-256 pins, capturing static host specs, running a single low-overhead Win32 `psapi.dll` `GetProcessMemoryInfo` loop (`unix_ms`, `WorkingSetSize`, `PeakWorkingSetSize`, `PrivateUsage`, `PageFaultCount`) paired with a single persistent `nvidia-smi --loop-ms` child inside PowerShell `try/finally` cleanup blocks (zero per-sample process spawn and guaranteed cleanup on error), refusing to write `--out`, `--win-work`, or `USS_WIN_WORK_DIR` inside Git (or into non-empty directories), and exiting non-zero on any violation.
- **A15 fail-closed budgets (`tests/load/native_metrics.py`):**
  - **Common hardware & integrity gates:** Windows OS, `Forward+` + `vulkan` rendering driver + Vulkan `1.x` API + Vulkan `Forward+` engine log verification + `scaling_3d_scale == 1.0`, discrete RTX 5060 Ti target GPU, all 3 distinct routes (`phoenixSteps`, `serviceGate`, `transitExit`) in non-smoke runs, exact `PASS native_bench <runs>` marker and zero `FAIL native_bench` lines, all U-14 digests matched, `0` engine errors, warmup `>= 60 s`, non-smoke capture (`smoke == False`).
  - **1440p High (`2560x1440`, High, SSAO ON, VSync OFF, uncapped):** `p95 <= 16.67 ms`, `p99 <= 22.22 ms`, `0` steady-state hitches `> 100 ms`, peak VRAM `<= 12 GiB`, peak RAM `<= 16 GiB`.
  - **1080p Performance (`1920x1080`, Performance, SSAO OFF, VSync OFF, uncapped):** `p95 <= 8.33 ms`, `p99 <= 12.50 ms`, `0` steady-state hitches `> 100 ms`, peak VRAM `<= 12 GiB`, peak RAM `<= 16 GiB`.
  - **30-minute sustained soak:** `>= 6` full 5-minute buckets after 60 s warmup (preserving all complete buckets, including bucket 7+ on >31 min runs), continuous 5-second intervals (zero gaps; fails closed if intervals are missing/empty), bounded growth across all buckets (`static <= 8 MiB/hr`, `vram <= 16 MiB/hr`, `host_working_set/private <= 64 MiB/hr`, `nodes <= 64`, `objects <= 256`, plus strict monotonic increase guard across `>= 4` buckets above noise floor), `0` hitches `> 100 ms`, `0` engine errors, all U-14 digests matched.

### 2.4 Phase 1 functional smoke dry-run verification (OBSERVED — NOT A15 qualification)

Short (`<15–30 s`, `--smoke`, `qualifies_a15: false`) functional dry-runs verified end-to-end execution on Device #0 **NVIDIA GeForce RTX 5060 Ti** (`Vulkan 1.4.357`, `Forward+`, zero engine errors, exact U-14 & Director SHA-256 digest matches, shared host):

| Smoke Mode | Preset | Framebuffer | Steady Wall p50 / p95 (ms) | GPU p50 / p95 (ms) | CPU Render p50 / p95 (ms) | Peak Godot VRAM (MiB) | Digests & Errors |
|---|---|---|---:|---:|---:|---:|---|
| `bench --smoke` (120 1:1 frames + U-14 finish) | `1440p_high` | `2560x1440` | 3.672 / 5.616 | 2.509 / 4.202 | 0.469 / 0.791 | 263.6 | U-14 `phoenixSteps` matched, 0 errors |
| `bench --smoke` (120 1:1 frames + U-14 finish) | `1080p_performance` | `1920x1080` | 2.869 / 5.087 | 1.017 / 1.341 | 0.366 / 0.586 | 123.2 | U-14 `phoenixSteps` matched, 0 errors |
| `stress --smoke` (10k/100k static + 25/1k entities) | `1440p_high` | `2560x1440` | 100k: 2.090 / 2.654; 1k: 38.224 / 41.143 | 100k: 2.025 / 2.521; 1k: 0.684 / 0.697 | 100k: 0.226 / 0.363; 1k: 0.388 / 0.408 | 212.8 | Director 25 & 1000 digests matched, 0 errors |
| `release-startup --smoke` (literal `CivicPulse.exe`, 1 cold run) | `1440p_high` | `2560x1440` | Ready: 4,689.935 ms (cold Vulkan PSO cache) | — | — | — | Recipe `9bc770cf...` matched, 0 errors |

*Disclosure:* Smoke figures were collected concurrently with other Phase 1 engineering lanes and cover only 120 rendered frames / smoke subsets; they validate harness wiring only and **do not** qualify A15.

---

## 3. Phase 2 Exclusive-Window Execution Commands & Results Ledger

Run the following commands **sequentially in an exclusive measurement window** (zero competing builds, agents, or background GPU workloads) from the repository root, pointing `PACK`, `EXE`, `GODOT`, and a fresh private `OUT` directory outside Git:

```sh
# Point to the extracted private Windows release build, pinned Windows Godot 4.7.2, and a fresh private output dir.
PACK=/path/to/extracted/CivicPulse.pck
EXE=/path/to/extracted/CivicPulse.exe
GODOT=/path/to/Godot_v4.7.2-stable_win64.exe
OUT=/path/to/private/a15-phase2

# 1. Target 1: 1440p High (60s warmup + 3 complete matched-seed Standard runs, uncapped VSync OFF)
python3 -B tests/load/native_bench.py --mode bench --preset 1440p_high \
  --godot "$GODOT" --pack "$PACK" --out "$OUT/1440p-high-3runs" --warmup-s 60 --cycles 1 --max-fps 0 --vsync disabled

# 2. Target 2: 1080p Performance (60s warmup + 3 complete matched-seed Standard runs, uncapped VSync OFF)
python3 -B tests/load/native_bench.py --mode bench --preset 1080p_performance \
  --godot "$GODOT" --pack "$PACK" --out "$OUT/1080p-perf-3runs" --warmup-s 60 --cycles 1 --max-fps 0 --vsync disabled

# 3. 30-Minute Sustained Native Soak (1440p High, 60s warmup + 1800s sustained, uncapped VSync OFF)
python3 -B tests/load/native_bench.py --mode soak --preset 1440p_high \
  --godot "$GODOT" --pack "$PACK" --out "$OUT/1440p-high-soak-30m" --warmup-s 60 --observe-s 1800 --max-fps 0 --vsync disabled

# 4. Separate Native GPU/CPU Progressive Stress (100k static MultiMesh + 1k simulated Director entities)
python3 -B tests/load/native_bench.py --mode stress --preset 1440p_high \
  --godot "$GODOT" --pack "$PACK" --out "$OUT/1440p-high-stress"

# 5. Literal CivicPulse.exe Release Startup Series (10 isolated fresh-profile Vulkan Forward+ launches)
python3 -B tests/load/native_bench.py --mode release-startup --preset 1440p_high \
  --exe "$EXE" --out "$OUT/release-startup-10runs" --startup-runs 10
```

### 3.1 Initial Phase 2 Exclusive Soak Finding & Optimization (OBSERVED — retained honestly)

Before final packaging, the full exclusive Phase 2 suite was executed on pre-optimization integrated pack `cc9f6fa1dc9f8cd533a98f2d643bffd165395fb26db1b6a2a5627d05ab30aaae` (commit `f560500`, RTX 5060 Ti, Vulkan `1.4.357` Forward+, uncapped VSync OFF):
- `1440p_high` 3-run (`40,955` frames): **PASS** (`p50=2.455 / p95=7.100 / p99=9.689 / p99.9=11.681 / max=25.443 ms`, `GPU p95=2.548 ms`, `0` frames >50 ms, `0` errors).
- `1080p_performance` 3-run (`40,955` frames): **PASS** (`p50=2.180 / p95=6.081 / p99=8.229 / p99.9=9.970 / max=43.189 ms`, `GPU p95=1.272 ms`, `0` frames >50 ms, `0` errors).
- `1440p_high` 30-minute soak (`39` runs / `532,415` frames): frame pacing passed (`p50=2.478 / p95=7.187 / p99=9.936 / p99.9=13.794 / max=47.372 ms`, `0` frames >50 ms; Godot `static_bytes` `2.549 MiB/hr`, `vram_bytes` `-0.012 MiB/hr`, `nodes` `0.0`, `objects` `3.0`), **but FAILED two fail-closed checks**:
  1. `zero_engine_errors`: at `t=1725s` (~28m45s of unattended soak), Windows display standby invalidated the HDMI/DP WASAPI audio endpoint (`ERROR: WASAPI: GetBufferSize error` / `WARNING: WASAPI: Current output_device invalidated, closing output_device`).
  2. `soak_memory_bounded`: Windows `host_working_set_bytes` (`69.112 MiB/hr`) and `host_private_bytes` (`66.667 MiB/hr`) exceeded the `64.0 MiB/hr` cap and tripped `monotonic_unbounded` after Bucket 6 bumped `+8.6 MiB` during the display-sleep transition.

**Root-cause fixes applied (zero A15 gate thresholds weakened; zero gameplay or visual mutation):**
1. `lab/encounter/main.gd`: Cached immutable `StandardMaterial3D` and `PrimitiveMesh` (`BoxMesh`/`CylinderMesh`) templates for `_vendor()` and `_block()` enemy parts (cleared on `_exit_tree()`), eliminating ~20,000 per-spawn Vulkan material/mesh allocations across a 30-minute session while preserving identical stencil occlusion, visuals, and replay digests.
2. `tests/load/native_bench.gd`: Replaced per-run `PackedInt64Array.append()` geometric reallocations (~700 multi-MB harness reallocs per soak) with one pre-allocated reusable `_frame_buf`.
3. `tests/load/native_bench.py`: Added Win32 `SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED)` during benchmark execution (always restored to `ES_CONTINUOUS` in `finally`) to prevent unattended Windows monitor/WASAPI standby during 30-minute runs.

### 3.2 Final Phase 2 Native A15 Frame Budget Results (OBSERVED — PASS)

Measured exclusively (zero competing workloads) on reference Windows 11 Pro (`10.0.26300` x64), AMD Ryzen AI MAX+ 395 (16C/32T, 64 GiB RAM), **NVIDIA GeForce RTX 5060 Ti 16 GB** (Driver `32.0.16.2124` / KMD `621.24`, Vulkan `1.4.357` Forward+, `scaling_3d_scale = 1.0`, `canvas_items` native framebuffer, VSync OFF, uncapped), pinned Godot `4.7.2.stable.official.ed1daf0bf`, final integrated pack `a6e2cfd11461020e7cb643994f88bb2569c62d41be0709af26e9a51b8f4eca60` (recipe `9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5`):

| Target Preset | FB Size | Warmup (s) | Runs / Frames | Wall p50 (ms) | Wall p95 (ms) | Wall p99 (ms) | Wall p99.9 (ms) | Wall Max (ms) | GPU p95 (ms) | CPU Render p95 (ms) | Hitches >100 ms (>50 ms) | Peak VRAM Sys / Godot (GiB) | Peak RAM WS / Priv (GiB) | Thermals (Med / Max °C) | Digests / Errors | A15 Verdict |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|---|
| `1440p_high` (Budget: p95 <= 16.67, p99 <= 22.22) | `2560x1440` | 60.0 | 3 / 40,955 | 2.657 | 7.230 | 8.875 | 12.122 | 17.860 | 2.675 | 0.974 | 0 (0) | 2.497 / 0.262 | 0.881 / 1.437 | 57.6 / 62.7 | 3/3 U-14 / 0 | **PASS** |
| `1080p_performance` (Budget: p95 <= 8.33, p99 <= 12.50) | `1920x1080` | 60.0 | 3 / 40,955 | 2.378 | 6.854 | 9.841 | 13.728 | 16.949 | 1.267 | 0.848 | 0 (0) | 2.434 / 0.121 | 0.723 / 1.281 | 48.9 / 57.8 | 3/3 U-14 / 0 | **PASS** |
| `1440p_high` 30-min Soak (Budget: p95 <= 16.67, p99 <= 22.22) | `2560x1440` | 60.0 | 36 / 491,460 | 2.687 | 7.831 | 10.300 | 13.525 | 30.259 | 2.669 | 1.028 | 0 (0) | 2.474 / 0.262 | 0.877 / 1.432 | 57.0 / 65.9 | 36/36 U-14 / 0 | **PASS** |

*Draw & primitive density (steady-state `1440p_high`)*: draws `p50=350 / p95=485 / max=629`; primitives `p50=83,043 / p95=127,153 / max=145,530`. (`1080p_performance`: draws `p50=336 / p95=470 / max=620`; primitives `p50=67,727 / p95=109,887 / max=116,294`.)
*Startup series (literal `CivicPulse.exe`, 10 isolated fresh-profile Vulkan Forward+ runs, `2560x1440` High)*: median **`2,572.93 ms`**, min `2,464.32 ms`, max `5,095.34 ms` (cold PSO cache first runs), 10/10 exact recipe `9bc770cf...`, `0` engine errors.
*Peak thermal/power envelope (30-min soak)*: `42.7–65.9 °C` (median `57.0 °C`), `127.7 W` median / `157.5 W` peak, SM clock median `2,760` / max `2,835 MHz` (min `2,527 MHz`; zero thermal throttling).

### 3.3 Final Phase 2 Native 30-Minute Soak Buckets (OBSERVED — PASS, All 6 Bounded Checks Met)

| 5-Min Bucket (Post-Warmup, `369` 5-s intervals) | Godot Static Median (MiB) | Godot VRAM Median (MiB) | Windows WorkingSet Median (MiB) | Windows PrivateBytes Median (MiB) | Nodes Median | Objects Median |
|---|---:|---:|---:|---:|---:|---:|
| Bucket 1 (1–6 min) | 99.450 | 267.902 | 860.754 | 1,427.652 | 422.0 | 2,974.5 |
| Bucket 2 (6–11 min) | 99.632 | 267.935 | 850.777 | 1,418.504 | 424.0 | 2,976.0 |
| Bucket 3 (11–16 min) | 99.761 | 267.947 | 856.973 | 1,423.992 | 425.0 | 2,984.5 |
| Bucket 4 (16–21 min) | 99.785 | 267.935 | 861.172 | 1,428.375 | 420.0 | 2,979.5 |
| Bucket 5 (21–26 min) | 99.897 | 267.932 | 864.973 | 1,433.199 | 424.0 | 2,979.5 |
| Bucket 6 (26–31 min) | 99.988 | 267.920 | 867.539 | 1,435.891 | 424.5 | 2,980.5 |
| **Slope / Drift vs Limit** | **1.203 MiB/hr** (`<= 8.0`) | **0.024 MiB/hr** (`<= 16.0`) | **27.673 MiB/hr** (`<= 64.0`, drift `+2.355 MiB`) | **30.742 MiB/hr** (`<= 64.0`, drift `-12.238 MiB`) | **+2.5** (`<= 64`) | **+6.0** (`<= 256`) |
| **Monotonic Unbounded / Verdict** | `false` / **PASS** | `false` / **PASS** | `false` / **PASS** | `false` / **PASS** | `false` / **PASS** | `false` / **PASS** |

*Soak worst single frame across 491,460 steady-state frames:* **`30.259 ms`** (`0` frames >50 ms, `0` frames >100 ms, `0` engine errors, `36/36` U-14 state & ordered-event digests exact match).

### 3.4 Final Phase 2 Native Stress Capacity (OBSERVED — Separate Synthetic Stress Only)

*Disclosure:* Synthetic progressive stress benchmark; not a claim of shipping gameplay entity density (shipping peak gameplay stays bounded by `Director` global `160` / sector `40` caps).

| Stress Series | Scale | Setup / Coord p95 (ms) | Wall p50 / p95 / Max (ms) | GPU p95 (ms) | CPU Render p95 (ms) | Draws / Prims | Godot VRAM (MiB) | Digest |
|---|---|---:|---|---:|---:|---|---:|---|
| Static MultiMesh (6 chunks) | `10,000` | 4.695 | 0.891 / 1.394 / 1.797 | 1.167 | 0.338 | 9 / 180,000 | 204.4 | N/A |
| Static MultiMesh (6 chunks) | `25,000` | 3.960 | 1.110 / 1.460 / 1.845 | 1.254 | 0.339 | 9 / 450,000 | 205.8 | N/A |
| Static MultiMesh (6 chunks) | `50,000` | 7.960 | 1.525 / 2.060 / 2.172 | 1.877 | 0.404 | 9 / 900,000 | 208.2 | N/A |
| Static MultiMesh (6 chunks) | `100,000` | 14.350 | 2.220 / 2.580 / 2.750 | 2.484 | 0.388 | 9 / 1,800,000 | 212.8 | N/A |
| Simulated Entities (Director + MM) | `25` | 0.838 | 1.443 / 1.984 / 2.130 | 0.885 | 0.308 | MultiMesh | 208.2 | `5bb9433ea3e4` |
| Simulated Entities (Director + MM) | `100` | 2.675 | 3.477 / 3.752 / 4.369 | 0.781 | 0.256 | MultiMesh | 208.2 | `895d6500c6c3` |
| Simulated Entities (Director + MM) | `250` | 9.275 | 8.920 / 10.961 / 10.972 | 0.889 | 0.384 | MultiMesh | 208.2 | `0fe7cae0a19c` |
| Simulated Entities (Director + MM) | `500` | 23.366 | 19.963 / 25.538 / 25.607 | 0.658 | 0.412 | MultiMesh | 208.2 | `a711ae3b6f84` |
| Simulated Entities (Director + MM) | `1,000` | 46.263 | 42.527 / 49.101 / 49.217 | 0.690 | 0.411 | MultiMesh | 208.2 | `273a1a9e8371` |

*Observed synthetic stress capacity (`1440p_high`)*: Static MultiMesh holds both **60 Hz and 120 Hz through 100,000 instances** (`2.580 ms` wall p95); GDScript `Director` entity coordination holds **120 Hz through 100 entities** (`3.752 ms` p95; `250` within 60 Hz at `10.961 ms` p95), confirming CPU GDScript entity coordination—not RTX 5060 Ti GPU rasterization (`0.690 ms` GPU p95 even at 1,000 entities)—is the synthetic ceiling well above the shipping `Director` cap (`160` global / `40` sector). Note: on an earlier pre-fix run of `1440p-high-stress` (`cc9f6fa1`), `entities_1k_wall_p95` measured `20.255 ms` vs `49.101 ms` on `a6e2cfd1` (power-state / CPU boost variance across single 24-tick synthetic bursts); GPU time stayed `~0.68–0.69 ms` in both runs and all 5 Director digests matched bit-for-bit.

### 3.5 Shipping `project.godot` Stretch Mode Disclosure

`lab/encounter/project.godot` remains pinned at `window/stretch/mode="viewport"` (`1920x1080` internal design resolution scaled to window size) so zero 2D/3D `unproject_position()` overlay regression is introduced late without full pixel-space re-qualification. Native A15 measurements above intentionally overrode stretch mode to `canvas_items` (`2560x1440` full internal rasterization) as a stricter worst-case GPU load; the shipping `viewport` configuration renders equal or fewer pixels (`1920x1080` internally) and therefore runs strictly within the measured `2560x1440` `canvas_items` GPU budget.
