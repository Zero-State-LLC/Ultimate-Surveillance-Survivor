# Blackout route comparison · U-21

**Observed** on Standard Normal seed `20261212`, Godot 4.7.2 Linux headless. Compared all 24 blackout cases in grid IDs 0–71 with the same 24 builds on a single alternate route. Both runs used the same staged gameplay, public commands and Phoenix Steps exit. Success requires extraction alive with 14 destroyed Cameras and Blackout. The alternate has no effect on the 7,200-attempt grid.

**Extractions rose from 13/24 to 20/24.** Nine builds recovered from baseline deaths, two regressed, eleven won both runs and two lost both. The alternate completed all three jobs and destroyed all 14 Cameras in every run. Four builds died at Phoenix Steps. Long Wire lost to the Vendor with Chorus, the Warden with Afterimage and the Witch with Arc Loom. The Witch also stopped Arc Loom / Slipstream.

Median winning time rose from 19,195 to 21,855 ticks (5:20 to 6:04 at 60 Hz), still below the Standard target of 12–18 minutes. Across all attempts, median damage taken rose from 119 to 136.5 HP. Median health gained including Vitality rose from 20 to 53 HP, calculated as final HP plus damage taken minus 100 starting HP.

## Final HP by matched build

Baseline → alternate. Zero means death. Each specialization belongs to one branch.

| Specialization | Civic Pulse | Chorus | Afterimage | Arc Loom |
|---|---:|---:|---:|---:|
| deadAir | 10 → 14 | 1 → 30 | 0 → 10 | 0 → 29 |
| shortMemory | 10 → 14 | 1 → 30 | 0 → 10 | 0 → 29 |
| longWire | 10 → 46 | 19 → 0 | 13 → 0 | 0 → 0 |
| closedCircuit | 15 → 33 | 33 → 13 | 6 → 1 | 0 → 34 |
| longFade | 9 → 37 | 0 → 11 | 0 → 19 | 0 → 40 |
| slipstream | 9 → 13 | 5 → 11 | 0 → 19 | 0 → 0 |

## What to try in play

* Take Token as you leave Residential. Start Rescue in Civic Plaza and finish Restore on the same trip to Service Seam. Use the three optional rewards for recovery before entering Grid Junction.
* Keep bridge crossings straight. Dodge incoming warnings while working at Cameras and the marked relay. Suppress the relay, interact during the Daemon opening and clear the Daemon before sweeping the two Grid Cameras.
* Finish Moderate before the Court sweep. Approach the Phoenix Cameras from the north and start the extraction hold last.

We tested these changes together on one seed. The comparison cannot isolate their individual effects or establish player success rates. Two exploratory runs using frequent travel dodges both died. Arc Loom / Dead Air reached eight Cameras and Afterimage / Long Fade reached four after snagging a curb. The revised route cleared both probes before we ran all 24 builds. The probes are excluded from the matched counts.

## Reproduce

For each `blackout` tuple in the first 72 entries of `scripts.balance.GRID`, pass the five fields to both scripts, replacing `DRIVER` with `attempt` and then `alternate`. Use a staged encounter project and a private home directory.

```sh
godot --headless --path "$GAME" --script "$PWD/tests/balance/DRIVER.gd" -- 20261212 chorus signalJammer deadAir blackout
```

SHA-256 over the concatenated ASCII `eventDigest` then `stateDigest` for each attempt in ascending case order, without separators.

* Baseline `870ae83f9fba5de8409a45166d9bd4e93c4c2f2aa71c5173a593ca002c5bba69`
* Alternate `224fb9bf631ef01d2bca67c2193b5e6796c326585977ee72b8dd749639438a03`
