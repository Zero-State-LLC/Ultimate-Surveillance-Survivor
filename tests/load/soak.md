# U-20 sustained Linux presentation probe

## Original pack at 15507f8

**Failed HUD check.** The process finished eight Standard operations in 1,880.798 seconds. Each matched the U-14 event and terminal state digests. Every return through Service Gate or Transit Exit raised 12 polygon triangulation errors while drawing enemy panels. Phoenix Steps had none. The [summary](soak-original.json) records all 60 errors and the [measurements](soak-original.samples.jsonl) contain one numeric row per five-second interval. Run indices start at zero.

The harness used one private Linux headless Godot 4.7.2 process, High quality and a 60 fps cap. It cycled Phoenix Steps, Service Gate and Transit Exit with Chorus on Assist, Standard seed 20261212 and all three side jobs. Scripted commands bypassed device sampling. The live scene advanced the kernel, feedback, presentation, archive and asynchronous replay workers. The 108,122 accepted commands include seven frozen choices per operation. The driver completed the last operation after the 60-second warmup and 30-minute target.

| Five-minute window after warmup | Median resident MiB | Median Godot static allocation MiB |
|---|---:|---:|
| 1 | 168.26 | 46.92 |
| 2 | 156.11 | 47.58 |
| 3 | 169.37 | 47.65 |
| 4 | 155.66 | 47.64 |
| 5 | 156.87 | 47.67 |
| 6 | 157.27 | 47.69 |

Sampled resident memory peaked at 201.32 MiB. The last sample came during terminal verification, when memory also rose on earlier runs. For a phase-matched check, median node count was 415 in every run across ticks 600–11,500. Godot static allocation over those ticks rose from 47,801,658 bytes in the first run to 49,976,098 in the eighth. This duration does not establish a long-term bound.

The largest measured command and presentation update was 60.364 ms. The timer includes journal polling and scene updates. It excludes frame pacing, actual drawing, terminal verification waits and resets. Other work, including separate soak processes with isolated profiles, overlapped this probe. GPU timing, VRAM, native Windows performance and A15 qualification remain open.

## Patched pack at 59b2771

The [patched run](soak-patched.json) completed the same eight operations
and 108,122 commands in 1,874.493 seconds. All eight pairs of digests
matched, with zero engine or polygon errors. The earlier driver from
59b2771 retained the summary and per-route digests only. The updated
driver also saves interval samples for future runs.

There were 363 samples after warmup. Peak sampled resident memory was
199.22 MiB. Its six five-minute medians fluctuated between 147 and 172 MiB.
Median Godot static allocation rose from 46.94 to 47.76 MiB between the
first and last window. The highest measured update took 72.767 ms.
These measurements cover a shared host with a concurrent balance grid.
The small upward change in median allocation warrants longer observation.
This run clears the reproduced HUD failure on Linux headless. A15 still
requires reference Windows hardware and real frame timing.

## Reproduce

Run these from the repository root. The short probe draws 600 ticks spanning the two affected Service Gate windows. The timed runner writes a new summary and numeric samples. A matching replay with engine errors still exits unsuccessfully.

```sh
python3 -B -m unittest discover -s tests/load -v
python3 -B tests/load/soak.py /path/to/Linux.pck --window
python3 -B tests/load/soak.py /path/to/Linux.pck soak-result.json
```

The original pack failed the short probe. Pack `3e20c291b667bae012747f00d4be6d70e5d96220cd4654c5f87ca67b10911005` passed it after the projection fix. An additional independent attempt on that pack received SIGTERM after the 635-second sample. Its first two routes matched and logged no engine errors before interruption. It is excluded from sustained qualification.

## Settings and setup follow-up at d0bbc1a

The [current playtest pack](soak-interface.json) repeated the eight
operations in 1,878.749 seconds. All digests matched with no engine errors.
Peak sampled RSS was 186.45 MiB and the slowest measured update took
30.704 ms. The [five-second samples](soak-interface.samples.jsonl) use the
column order and page size in the summary. Concurrent automation differed
between these runs, so the lower maximum cannot establish a speedup.
The [hosted build](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49095661817)
produced the same pack SHA-256 as the playtest. Inspection of frame 1741
confirmed the Settings help text on first open. Frame 1721 showed a solid
background behind the entire enlarged picker.

## Relay deadline and profile path follow-up

The [relay pack summary](soak-relay.json) and [samples](soak-relay.samples.jsonl)
cover 108,122 commands over 1,862.831 seconds. All eight operations matched
their expected event and state digests, with no engine errors. Peak sampled
resident memory was 200.14 MiB. The largest measured update took 29.540 ms.
The same shared-host and headless limitations apply.

All 117 checks agreed across source and both exported data packs, including
the relay prompt at ticks 7,732, 7,733 and 7,740 with and without accrued
progress. The [48 route examples](../balance/README.md) also matched.
The [previous capture](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49127494615)
shows the timely prompt in frame 7720 and the fallback in frame 7740.

An earlier run with a parent segment in the profile path failed all three
title settings checks. Godot wrote the file but enumerated the process
working directory. After resolving the archive root for enumeration, all
351 checks passed with the indirect path. The separate profile regression
also exercised backup recovery and a decoy working directory on both packs.
