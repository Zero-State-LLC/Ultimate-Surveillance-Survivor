# Civic Seam Blackout routes

C3 / U-21 · A06, A08, A09, A10, A12 · Standard Normal · `uss-rules-003`

The [fixed-driver grid](balance-analysis.md#85-fixed-bot-grid) recorded 55 Blackout wins in 2,400 attempts across 19 of 24 builds. The first five cases below supply the missing five builds. Case 3323 shows another way out with all 14 Cameras down. These selected runs stay outside the 7,200-attempt grid. Four finish with just 2 HP. They establish feasibility but leave player difficulty and pacing open.

| Grid case | Seed | Build | Archived result | Supplemental exit | Ticks | HP |
|---|---|---|---|---|---:|---:|
| 2432 | 20261245 | Arc Loom × Dead Air | Correlator at Phoenix | Phoenix Steps | 20,438 | 2 |
| 2435 | 20261245 | Arc Loom × Short Memory | Correlator at Phoenix | Phoenix Steps | 20,438 | 2 |
| 5294 | 20261285 | Afterimage × Dead Air | Warden after Camera 13 | Phoenix Steps | 19,171 | 2 |
| 5297 | 20261285 | Afterimage × Short Memory | Warden after Camera 13 | Phoenix Steps | 19,171 | 2 |
| 4439 | 20261273 | Afterimage × Closed Circuit | Witch at Phoenix | Phoenix Steps | 18,969 | 10 |
| 3323 | 20261258 | Civic Pulse × Closed Circuit | Extracted at Phoenix, 52 HP | Transit Exit | 22,627 | 34 |

## What changed on the street

The [driver](../tests/balance/civic_blackout.gd) follows the archived route up to Phoenix. On the north lane, dodge along the path five ticks before a disk lands if there is room to finish the dodge. At Phoenix Steps, walk across the pad and reverse before reaching the rim. Arc Loom travels 23 walking ticks from centre to each side, Afterimage 25. The distinction matters. On case 2432, the wider strafe took a Correlator hit followed by a fatal Warden hit. On 4439, the shorter strafe took a second Vendor hit that proved fatal.

For Transit, turn west after the last Camera and pass around Phoenix Steps. Return through Plaza and Service. Accept Token when leaving Service, collect it north of the Transit crossing, then hold Transit Exit. Two other probes died during the hold, cases 2738 and 4997.

## Replay one case at a time

Use Godot 4.7.2 and a fresh isolated profile for each launch. From the repository root, set `GODOT` to the console binary and `PCK` to the absolute path of the staged encounter pack. For source, replace `--main-pack "$PCK"` with `--path "$GAME"` pointing at the staged game. Repeat for each case above.

```sh
profile=$(mktemp -d)
HOME="$profile" USERPROFILE="$profile" APPDATA="$profile" LOCALAPPDATA="$profile" \
XDG_DATA_HOME="$profile" XDG_CONFIG_HOME="$profile" XDG_CACHE_HOME="$profile" \
"$GODOT" --headless --audio-driver Dummy --main-pack "$PCK" \
  --script "$PWD/tests/balance/civic_blackout.gd" -- --civic-seam 2432
```

Each pass checks the requested build, both boss gates, 14 distinct Camera destructions, one Network Blackout, one live extraction, the full uninterrupted 300- or 420-tick hold and the [recorded event and state digests](../tests/balance/civic_blackout.json). The Transit case also requires the completed Token contract. Event hashing follows `attempt.gd` and includes each nonempty ordered event batch.
