# Standard route evidence

## Build coverage

Every one of the four loadouts and six specialization paths has a recorded
Normal extraction at Phoenix Steps with zero destroyed Cameras and a second
one with all 14 destroyed. In each of the [48 examples](routes.json) the
loadout, requested branch, specialization, Camera count, HP, elapsed ticks,
ordered event digest and state digest matched in source, Windows game data
and Linux game data at d0bbc1a. All 144 executions used Godot 4.7.2 on Linux
x86_64 with a fresh profile. Pack SHA-256 was
`794d4b9ff1f303bb6dca97864534db5a0cc7b0af21201f11dbbd079c11676499`.

These examples deliberately select successful paths to demonstrate what is
possible. For each pairing, take the earliest matching extraction from the
first 50 seeds of the baseline grid. Afterimage with Dead Air, Short Memory
and Slipstream had no successful baseline Blackout attempt in that set.
Those three examples use the [alternate route](alternate.md) on seed
20261212. The examples do not enter the baseline statistics.

Run against a staged directory containing `game/`, `Windows.pck` and
`Linux.pck` from the encounter build.

```sh
python3 -B tests/balance/test_routes.py
python3 -B tests/balance/routes.py "$RECORD" --workers 5
```

The steering driver uses public inputs. These examples do not cover all
seeds, exits or native Windows execution. A12 still requires golden tape
repetition and cross-architecture checks for each claimed target.

## Complete baseline grid

[Report by build and policy](grid.json) for 100 seeds from 20261212 through
20261311 inclusive. Each seed ran all 24 builds once per policy. Godot 4.7.2
executed 7,200 separate Standard Normal headless attempts on Linux x86_64.
The grid used the earlier staged source for pack
`bd22c8a91fb84e480bc7544fe79367a0c25dd475fb2db7760c1144c5ce422d96`.
Its manifest covers presentation scripts as well as game logic. The 48
selected examples above separately check the later playtest pack.

| Policy | Extracted | Deaths | Winning median | Winning p90 |
|---|---:|---:|---:|---:|
| Quiet, zero destroyed | 2,395 | 5 | 171.1 s | 203.2 s |
| All three jobs, zero destroyed | 2,385 | 15 | 239.2 s | 268.5 s |
| Blackout, all 14 destroyed | 273 | 2,127 | 316.4 s | 328.3 s |

Times use simulation ticks at 60 Hz. No attempt timed out or selected an
incorrect build. Four Blackout attempts ended before specialization.
The median seed had two Blackout wins out of 24, ranging from zero to 14.
Of 600 Blackout attempts per kit, Chorus won 139, Civic Pulse 100, Arc Loom
20 and Afterimage 14. The three missing baseline paths identified at the
halfway point also had zero wins in the second half.

The baseline lost 1,159 Blackout attempts while pursuing the Daemon
objective. Across all stages the two largest sources of fatal damage
were the Warden (742) and the Daemon (621). The current objective and the
actor dealing final damage are separate measurements. Next, test how
players approach Grid Junction, whether they understand the Exposure
floor, and whether the recovery route is discoverable without coaching.
Record deaths, route choices and time spent deciding before changing
encounter budgets. Median scripted wins remain below the 12–18 minute
Standard player target. These bots cannot establish player pacing.

### Reproduction

Use a new output file for each staged revision. Repeating a command with
the same inputs validates saved rows and resumes that grid. The historical
source is retained locally at b9244c9. A fresh checkout of d0bbc1a will
have a different source manifest. Compare behavior separately.

```sh
python3 -B scripts/balance.py --game "$RECORD/game" --out grid.jsonl --shard 0/1 --workers 8
python3 -B scripts/balance_report.py grid.jsonl > report.json
```

The private original JSONL has SHA-256
`c20469092cf2e38871ad5b90a1e59a8bc1d631c154acb163bfab0dc15a864bd9`.
The report digest excludes per-attempt wall time. It matched the runner's
own digest after rechecking every row, the complete case set and manifest.

## Civic Seam steering test

[`test_civic_policy.py`](test_civic_policy.py) guards the two steering fixes
in [balance analysis §8.4](../../docs/balance-analysis.md#84-bot-changes).
It replays grid cases 1818 (Quiet) and 25 (Jobs) under `--civic-seam`. It
requires no dodge into a live Camera field in case 1818 and no stall of 60
ticks or more in either case. It also replays the stock 001 route witness
and requires identical events, state, ticks and HP. It needs a Godot 4.7.2
console binary in `USS_GODOT` or on `PATH`, and skips otherwise. It stages
the encounter game unless `USS_CIVIC_GAME` names a staged game directory.

```sh
USS_GODOT=/path/to/godot python3 -B tests/balance/test_civic_policy.py
```
