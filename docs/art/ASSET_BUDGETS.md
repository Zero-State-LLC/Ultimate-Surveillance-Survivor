# Asset budgets

Enforced by [assets.gd](../../tests/corridor/assets.gd), an engine test that builds the cast and measures it. The [corridor verifier](../../scripts/verify_corridor.py) runs it on source and on the packaged build. Frame budgets come from acceptance gate A15.

| Item | Budget | Current |
| --- | --- | --- |
| Courier triangles | 2,500 | 992 |
| Opponent triangles, each | 1,800 | 456 to 1,508 |
| Boss triangles | 2,500 | 1,192 |
| Courier bones | 24 | 17 |
| Model and media files | none. The cast is generated from code at load | none |
| Surfaces per mesh | `matte`, `glow` only | met |
| Planted foot slip in the run | 2 cm | 1.1 cm |
| Textures | none | none |
| Feet on ground | lowest point within 6 cm of zero | met |

| Frame budget | High, 2560 x 1440 | Performance, 1920 x 1080 |
| --- | --- | --- |
| p95 frame interval | 16.67 ms | 8.33 ms |
| p99 frame interval | 22.22 ms | 12.50 ms |
| Worst hitch | 100 ms | 100 ms |
| Video memory | 12 GiB | 12 GiB |

Measured results are in the [performance report](PERFORMANCE_REPORT.md).

## Lights

Street lamps and shopfront spill use unshadowed spot and omni lights. Only the directional key casts shadows. Add a shadowed local light only with a measured frame cost.
