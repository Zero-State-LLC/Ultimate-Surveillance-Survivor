# Daemon relay deadlines · #30 A08 and A09

**Observed** in Standard Normal Blackout on the first three seeds of the
[grid](README.md) with Signal Jammer and Dead Air, once per loadout.
The probe observes the unmodified steering from [attempt.gd](attempt.gd).
Each row matched the original grid's event and state digests and all other
attempt fields. The added measurements matched across staged source and
both exported data packs under Linux x86_64 Godot 4.7.2. The packs at
d0bbc1a share SHA-256
`794d4b9ff1f303bb6dca97864534db5a0cc7b0af21201f11dbbd079c11676499`.

The driver saw 4,626 active Daemon warning ticks. Across 34 relay openings,
1,454 ticks offered the interaction. It was too late to **start** a new hold
for 427 ticks. Existing progress left a timely finish possible on 137 of
those ticks. **290 ticks (19.9% of open ticks) were too late to finish even
with accrued progress.** The player was within two metres on 91 of them,
inside the forecast ring on 276, and facing another unspent warning on
the same surface on 209. These categories overlap. The driver completed
23 interrupts.

A tick counts once from the snapshot before an accepted clock advance.
Frozen choices contribute no ticks. The [relay](../../docs/grid-daemon.md)
takes 30 uninterrupted ticks. The last hold tick may coincide with impact.
Thirty ticks left permits a fresh attempt. One tick left with 29 ticks held
also permits completion. An opening can end earlier on a phase change or
death. The timing test assumes immediate input and does not promise that a
player can travel to the relay in time.

| Case | Kit | Warning ticks | Open ticks | Late start | Late finish | Late within 2 m | Late in ring | Late with another warning | Interrupts |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 2 | civicPulse | 397 | 147 | 54 | 0 | 0 | 0 | 0 | 3 |
| 20 | chorus | 434 | 270 | 116 | 116 | 45 | 108 | 94 | 1 |
| 38 | afterimage | 554 | 194 | 70 | 58 | 11 | 58 | 46 | 2 |
| 56 | arcLoom | 240 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 74 | civicPulse | 363 | 142 | 50 | 29 | 17 | 29 | 21 | 2 |
| 92 | chorus | 403 | 115 | 24 | 0 | 0 | 0 | 0 | 3 |
| 110 | afterimage | 180 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 128 | arcLoom | 180 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 146 | civicPulse | 390 | 150 | 58 | 58 | 11 | 58 | 48 | 1 |
| 164 | chorus | 408 | 108 | 0 | 0 | 0 | 0 | 0 | 3 |
| 182 | afterimage | 477 | 160 | 38 | 29 | 7 | 23 | 0 | 3 |
| 200 | arcLoom | 600 | 168 | 17 | 0 | 0 | 0 | 0 | 5 |

Seeds 20261212, 20261213 and 20261214 begin at cases 2, 74 and 146 respectively.
Three runs had no relay opening. Zero observed damage resets met the narrow
definition of a positive hold becoming zero on the damage tick while the relay
remained open and the player stayed in range. A simultaneous closure, death
or departure cannot be attributed to damage by this measure. Ring membership
tests the player's position against the inclusive annulus before movement.
It does not predict a hit. Overlap counts another forecast regardless of aim.

For a separate source-only check, take the longest interval from core disruption
to Court unlock per kit among all baseline Blackout Dead Air cases that unlocked
Court, breaking ties by lowest case ID. Cases 4466, 5564, 5942 and 6608 had
469 open ticks, zero late finishes and zero confirmed damage resets. This
selection excludes earlier deaths and does not enter the table above.

These scripted attempts cannot establish human reaction time or a causal
effect on deaths. In particular, the driver holds interact immediately at
the Daemon waypoint whenever the relay opens. Test whether players can
distinguish a viable partial hold from an expired opportunity under pressure.

## Reproduce

Set `RECORD` to a staged encounter build. Run from the repository root.
Replace `--path "$RECORD/game"` with `--main-pack "$RECORD/Linux.pck"` or
`--main-pack "$RECORD/Windows.pck"` to repeat with exported data.
Read the `relay` object in each `ATTEMPT` line. Interpret numeric seeds as
game inputs, independent of calendar dates.

```sh
for seed in 20261212 20261213 20261214; do
  for kit in civicPulse chorus afterimage arcLoom; do
    profile=$(mktemp -d)
    HOME="$profile" XDG_DATA_HOME="$profile" XDG_CACHE_HOME="$profile" XDG_CONFIG_HOME="$profile" \
      godot --headless --path "$RECORD/game" --script "$PWD/tests/balance/relay_probe.gd" \
        -- "$seed" "$kit" signalJammer deadAir blackout || exit 1
  done
done
```
