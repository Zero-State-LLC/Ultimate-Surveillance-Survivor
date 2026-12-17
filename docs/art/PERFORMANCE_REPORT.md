# Performance report

Hardware: NVIDIA GeForce RTX 5060 Ti 16 GB, Windows 11. Scene: the pinned 16,397-tick replay in the corridor lab. Each capture samples 300 frames, so these are short engineering observations, not a sustained soak.

## Packaged build

From [corridor-receipt.json](evidence/corridor-receipt.json), produced by `scripts/verify_corridor.py --capture`. Frame interval in milliseconds.

| Preset | p50 | p95 | p99 | Worst | Budget p95 / p99 |
| --- | --- | --- | --- | --- | --- |
| High, 2560 x 1440 | 4.25 | 4.87 | 5.26 | 30.2 | 16.67 / 22.22 |
| Performance, 1920 x 1080 | 1.45 | 3.23 | 4.74 | 24.8 | 8.33 / 12.50 |

Both presets are inside the A15 budgets in this run. No hitch reached 100 ms. This run generates the cast from code at load. Timing is unchanged from the model-file version within run-to-run noise. Building the whole cast takes 29 to 34 ms in three headless runs (nine opponent and prop meshes about 17 ms, courier mesh, skeleton and clips 12 to 16 ms), excluding GPU upload. The courier is built once at start. Each opponent kind is built on first appearance, about 2 ms each.

## Before and after, same session

Source runs through the editor binary, three alternating runs each. Raw lines are in [frame-timing.txt](evidence/frame-timing.txt).

| | Before | After |
| --- | --- | --- |
| High GPU time, p50 / p95 | 1.9 / 2.3 ms | 4.2 / 4.5 ms |
| Performance GPU time, p50 / p95 | 0.74 / 0.97 ms | 1.14 / 1.39 ms |
| Draw calls | 183 | 201 |
| Video memory, High / Performance | 325 / 123 MB | 376 / 155 MB |

The added cost in High is mostly soft shadow filtering, about 2 ms, which is why Performance does not use it. The rest is the unshadowed lamp lights and glow.

## Caveats

- One of three Performance source runs showed a frame interval p95 near 9 ms, both before and after the change, while GPU time stayed under 1.5 ms. It looks like desktop scheduling noise in windowed editor runs. It did not appear in the packaged run above, but it has not been explained.
- No stress scene beyond the replay's own peak, no long soak, no second machine and no minimum-spec hardware were measured.
