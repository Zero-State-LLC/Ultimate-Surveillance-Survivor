# Quick, Standard and Daily

Open the packaged executable for the title screen, or use `-- --home` with
the editor. Choose Field training, Quick, Standard, Daily or Run history.
Arrow keys, a D-pad or the mouse select a title entry. Use Enter or A to
confirm. From setup, Home or LB returns to the title. Leaving a run this
way after movement saves an abandonment receipt.

Start the isolated encounter executable with `-- --operations`. The picker opens
on Quick. Enter or A begins the selected run. P or R3 reopens setup. Tab or X
cycles through the three runs and the three practice presets. Left and right
change kit. Up and down change difficulty outside Daily. Escape or B cancels.
R or Y during play or after the outcome retries the same run.

Quick opens the shortcut from Residential Wedge to Civic Plaza. Complete the
three core objectives, fight both bosses and reach Phoenix Steps. Quick has one
milestone perk. Standard and Daily traverse the seven districts, add three side
jobs, a second milestone and alternate exits. Both use the same encounter rules.
The sky moves from dusk into night as simulation ticks advance.

G or Y in Quick or Standard draws a new seed. To replay a particular city,
append `--seed 20261212` after `--operations`. Use canonical unsigned 64-bit
decimal. Daily ignores the local selection, locks Normal and uses the UTC date
at launch. Retry keeps the captured day even after midnight. Starting another
Daily through setup samples the date again. An explicit seed keeps Quick and Standard unranked.
A verified Standard win unlocks Arc Loom. It remains available in practice
from the start. Verified local wins can earn cosmetic awards. No stat
advantages carry over. History stores private records newest first on
screen. Up and down browse them. C or X copies only the share summary.

## Reproduction

Run `scripts/verify_encounter.py` with the locked engine and templates.
The mode tests cover invalid dates, full graph admission, keyboard and gamepad
events, midnight retry, and two scripted extractions per mode in source and each
pack. Frames 1720 through 1722 show setup at both sizes and the Daily opening.

| Chorus route | Seed | Ticks per win at 60 Hz | HP left |
| --- | --- | ---: | ---: |
| Quick Assist | 20261212 | 9339 | 42 |
| Standard Assist | 20261212 | 11993 | 46 |
| Daily Normal, 2026-12-13 UTC | 2921657041927289805 | 13164 | 42 |

These repeated inputs check determinism. They finish faster than the target
competent-player medians. Measure human pacing, comprehension and route
diversity before tuning against these automated routes. Gate 1 remains open.

## Guided start and controls

Use `-- --tutorial` for a guided Quick run on Assist with Chorus. The first
Camera is north of the start. Step into its field and dodge south to see
Exposure rise and contact break. Follow the Cache marker, hold its ring,
then choose a branch. Guidance follows the accepted state and never blocks
a player who already knows the route. Loss, retry and Court rehearsal remain
available without promoting tutorial or rehearsal results.

Open setup with P or R3. K or the controller Back button opens gameplay
controls. Select a row, press Enter or A, then press the replacement key
or button. An occupied input swaps the two actions. Escape or Start cancels
capture. Delete or Y restores defaults. Escape or B saves and closes the
panel. Menu recovery keys stay fixed.

## Private history and replays

Quick, Standard and Daily record up to 50 local receipts in
`user://ultimate-v3`. Leaving after movement records abandonment separately
from death. The newest two verified generations are kept for recovery.
Sessions beyond 216,000 ticks stay in memory. F6 on the result screen copies
an allowlisted summary to the clipboard. Nothing is transmitted.

A background replay reconstructs the identity, every input, choices, ordered
events and final state before storing a local best. Wait for the verification
message to finish. Changing runs during verification cancels the pending job.
When the same route, difficulty and loadout are played again, a verified violet
courier follows the prior path. It fades near the player and has no collision.
On pause or at the result, J or L3 opens Court rehearsal after the saved prefix
passes verification again. The rehearsal opens paused and awards no progress.

Run the tests in `tests/archive`, `tests/bindings` and
`tests/lessons` through the staged encounter verifier with isolated profiles.
The Linux pack and Windows pack execute under Linux Godot. Physical controls,
Windows graphics, independent player comprehension, performance qualification
and release rights remain outstanding.
