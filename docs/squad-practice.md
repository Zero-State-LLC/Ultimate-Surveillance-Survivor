# Squad practice

From the title, choose Quick to open setup. Use Tab or X until Patrol appears. Select a kit with Left and Right and difficulty with Up and Down. Use the D-pad on a controller. Enter or A starts a new practice session. Esc or B backs out. Opening setup mid-fight with P or R3 pauses the current run. Retry keeps the kit. [Launch the encounter](residential-trace.md#run-from-the-repository-root) with `-- --patrol` to start directly with Civic Pulse on Normal.

Move or cycle targets to begin. Sidestep the Drone’s line. Leave the Vendor’s circle before impact or dodge as the countdown ends. The center of a hollow ring avoids that pulse only. Watch for the inbound marker. [Network practice](residential-trace.md#network-practice) explains how to suppress nodes and what destroying a Camera costs.

| Kit | Range | Play pattern |
|---|---:|---|
| Civic Pulse | 12 m | Keep hitting one target. The third hit adds 5 damage and can earn Sync. |
| Chorus | 11 m | Hit an enemy within 4 m of another alerted enemy for an echo. Unused echoes add damage to the first hit. |
| Afterimage | 12 m | Leave all live fields after 0.2 s of contact, or dodge at least 3 m. Watch for Primed before the next shot. |
| Arc Loom | 8 m | Disrupt up to two more alerted enemies within 3 m of the first. Sync marks surviving secondary targets. |

Patrol is unranked. It has no contracts, bosses, checkpoint choices or timed victory. Try Arc Loom here before unlocking it with a verified Standard win. To earn Sync with Chorus through a three-target hit, try [Ricochet Pulse in Workshop](workshop.md).

## Authority and review

The [composition root](../game/encounter.gd) retains both earlier routes. Patrol shares one allocator, one attack deadline and one roster. Enemy bodies intercept in segment-entry order with numeric ID ties. A wall wins a tie. Arc and Chorus use a single radial search from the actual impact, with no duplicate secondary or recursion. A × indicates disruption, + indicates Marked and ◇ indicates Guarded.

The director accrues tokens for the current district every second. Scout range alternates between 12 and 16 metres each second. The squad investigates after 300 ticks without a newer report, returning to patrol 180 ticks later. Members remain on their own pad. Core and boss scripts will need to invoke the 120-tick respite. The provisional Fog pulse adds 20 Exposure on a damaging hit. No enemy here applies Slow.

Independent review found four defects. A selected back target ignored an earlier collision, caller edits could move an arrival, open gates remained in combat queries and premature settlement permitted lethal-tick arrivals. A second independent review verified the fixes. Gate handling received code inspection only. The [vectors](../tests/arsenal/vectors.gd) and [director probes](../tests/director/check_director.gd) cover interception, ties, slot ownership, timing, budget, routing and loss of contact. With seed 1, editing the public spawn coordinate after admission now leaves both runs at Q8 x = −18432 for the tick 360 announcement. [Role cases](../tests/roles/check_roles.gd) cover all seven types. [Integration](../tests/patrol/check.gd) checks damage and telegraphs for all 12 kit and difficulty combinations. The [menu test](../tests/patrol/controls.gd) enters Hard Arc Loom via queued keyboard input, cancels, retries and exits.

[Initial 63 results](../tests/patrol/initial-packs.json) cover source and both Godot 4.7.2 editor packs. SHA-256 was `4ae0ccd348a9587008f6b438f56afeff6bf00ba41d3900a04424c3faf9aebbb1` for both. Local editor imports and exports reported blocked TCP listeners. The three runtime suites completed cleanly. A longer pacing probe on seed 20261212 then found a route with over 80 seconds of inactivity and another with stacked arrivals. These results alone do not qualify the encounter.

Models, warning polygons, menu and procedural cues are original project work. The proxy meshes and synthetic cues remain engineering art. Hardware controller, visual, balance and performance acceptance remain open.

## Patrol 002

The longer study exposed two related problems. In the first build a player parked on the only arrival slot could suppress every new squad. Players reaching the far edge also left a crowd stacked at the middle of the pad. On return, seven hits landed in one second. A scripted benchmark exposed this even though all unit and parity checks passed.

The new study validates alternate arrival positions against the world compiler. The 8 m veto still applies when the 60-tick warning starts and when it ends. Guards follow inner and outer circuits independent of unseen player movement. Ordinary navigation maintains separation. A delayed attack waits its turn before telegraphing. Up to three hostile forecasts can run at once, with at least 20 ticks between starts of one archetype. An announced action keeps its original timing. New traces connect confirmed secondary hits on screen for 12 ticks and play a distinct synthesized cue.

### Measured pressure

[Five command routes](../tests/patrol/pacing.gd) run Normal Civic Pulse on seed 20261212, for up to 90 seconds. Gap measures time without a player launch or hostile warning, including the final interval until death or timeout. The unit is ticks at 60 Hz.

| Route | Initial longest gap | Revised longest gap | Revised result |
|---|---:|---:|---|
| Right 220 ticks then up | 5255 | 292 | 10 arrivals, death at tick 2072 |
| Up | 4587 | 42 | 8 arrivals, death at tick 1579 |
| Alternate horizontal direction every 200 ticks | 375 | 814 | 14 arrivals, 91 HP at tick 5400 |
| Stand still | 681 | 603 | 8 arrivals, death at tick 2975 |

The old return script turned at tick 4501. Revised enemies defeated the player before that turn. The new test turns at tick 901, runs south for 300 ticks, requires survival through the turn and measures the largest damage sum in a rolling second. It recorded 28 damage and death at tick 1462. This test has a different route from the original 63-damage observation. The repeated horizontal route remains easy and the gap grew. Crowded corners can stall. These measurements do not establish human difficulty or control quality.

An independent reviewer reproduced a patrol deadlock after loss of contact. Seven of nine mobile actors stayed still throughout ticks 5000–7000. Guards now attempt a right-hand pass for 1.25 m, try the opposite side when blocked and select another waypoint if neither side works. A new circulation regression requires every non-Warden in this scenario to travel at least 4 m from its tick 5000 position. All nine did. This covers one dense encounter.

[Hosted Patrol 001](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49034427255) produced the same pack hashes as local verification. Software Vulkan frames showed the two forecast shapes, then the 7 and 3 damage labels and both Disrupted markers. The old caption still prompted evasion after interruption. Patrol 002 updates that instruction and names the current target.

[Revised 66 checks](../tests/patrol/revised-packs.json) cover source, Linux and Windows data packs. Both were SHA-256 `d1d5f5c36ede2e7727ae95fcd87a763cba0cb475be5f4f2a9e9d1eb20c5782d2`. [Raw pressure rows](../tests/patrol/pressure.txt) include tick counts, gaps, burst damage and arrival counts. Local editor socket restrictions persist. Native startup and software Vulkan review run separately in hosted CI.
