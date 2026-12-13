# Quick, Standard and Daily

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
Daily through setup samples the date again. These isolated runs award no medals.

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
