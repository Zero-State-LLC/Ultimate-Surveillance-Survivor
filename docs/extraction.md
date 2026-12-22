# Extraction · U-14

Launch [District Contracts](district-contracts.md), finish the three core jobs, defeat both bosses and head east from Authority Court. The gate opens even with every Camera still live. Blackout remains optional.

Use **V** or **LB** to preview another open route before a hold and while no side job is active. The arrow points to the next open ramp or the destination on your platform. Previewing an exit only changes the guidance. Enter any open ring to start its hold. For a pending side job, Y or L3 accepts and J or B declines. The marker follows an active job until it resolves or you enter an exit.

| Destination | Opens after the Moderate if | Continuous hold | Announced response | Maximum dispatches |
|---|---|---:|---|---:|
| Phoenix Steps | Always available | 5 s | Witch line | 3 |
| Service Gate | Service link restored | 6 s | Fog ring | 2 |
| Transit Exit | Transit token collected | 7 s | Drone line | 1 |

The progress arc follows your feet. The mint ground outline marks the fixed two-metre boundary. Stay inside it when sidestepping a line. A full dodge can take you out of the ring. Leaving resets the clock. A second attempt retains any guards already on the street. Dispatch limits apply across attempts. A routine patrol may also be nearby.

## What changed in review

A first attempt sent short-range pursuers. In the Phoenix trial, even the nearest one was still over nine metres away on the last tick. They consumed no tokens and the spacing violated the sector cooldown. The revised version debits earned balances, applies the 120-tick cooldown and warns a full second before a dispatch arrives. Only two responses fit a single uninterrupted Phoenix hold. The third can arrive after a reset. Unused, unaffordable or obstructed dispatches never teleport into the ring.

The revised [three routes](../tests/extraction/routes.gd) use accepted Chorus inputs on Assist, seed 20261212. All three clear the side jobs and both bosses. The Phoenix run holds still, takes a warned line hit and finishes at 46 HP. The [sidestep](../tests/extraction/sidestep.gd) moves left for 15 ticks after the line locks, finishes at 54 HP and extracts on the same tick. Transit patrol damage on this tape came from a Correlator. The added Drone did not land a hit.

| Trial | Completion tick |
|---|---:|
| Phoenix Steps, direct or sidestep | 12164 |
| [Leave Phoenix and return](../tests/extraction/return.gd) | 12364 |
| Service Gate | 14034 |
| Transit Exit | 14736 |

The [full Blackout detour](../tests/extraction/blackout.gd) leaves the Court, destroys all 14 designated Cameras, earns exactly one Blackout and returns to win at Phoenix on tick 22613. The direct routes leave all 14 Cameras intact.

The [settlement fixture](../tests/extraction/settle.gd) seeds the final district to isolate live Cameras, Blackout and a real warned strike on the last hold tick. The tie ends once in death at 299 ticks of credited progress. The [zone tests](../tests/extraction/model.gd) also force an immediate switch and a boundary miss by one squared fixed-point unit.

The [capture route](../lab/encounter/main.gd) follows the sidestep. Review stops 11850, 11902, 12031, 12097 and 12164 and the 24 escape frames. They cover approach, warning, aim lock, evasion and the terminal card. The brass, patina, tide and sunrise inlays are generated in [quay.gd](../lab/encounter/quay.gd).

This isolated run has no ranked result, save or medal. These scripted timings establish feasibility on one seed. Difficulty, route preference, player comprehension, sustained performance and human Gate 1 remain open.

[243 local checks](../tests/extraction/editor-packs.json) match across source and Linux and Windows data packs under Linux Godot 4.7.2. Both editor packs produced SHA-256 813e735352ffed15f71f3254002042dbc46317bf7d48f1d46971edaeef446cf6 before the additional rain and traversal study. The editor reported restricted TCP sockets on import and export. Native Windows remains untested here.
