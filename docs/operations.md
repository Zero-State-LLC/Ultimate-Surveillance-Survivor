# Quick, Standard and Daily

Open the packaged executable for the title screen, or use `-- --home` with
the editor. Choose Field training, Quick, Standard, Daily, Run history or Settings.
Arrow keys, a D-pad or the mouse select a title entry. Use Enter or A to
confirm. From setup, Home or LB returns to the title. Leaving an unfinished
operation this way after movement records it as abandoned if saving succeeds.

`-- --operations` opens Quick setup. Enter or A starts the selected run.
P or R3 reopens setup. Tab or X cycles through Patrol, Workshop, Contracts,
Quick, Standard, Daily and Field training. Left and Right change your kit.
Up and Down change difficulty. Daily fixes the difficulty at Normal.
Field training fixes both the kit and difficulty at Chorus and Assist.
Esc or B cancels setup. You can also click a kit or setup control.

At an upgrade, release the controls before you click a card or select it
with Up or Down and confirm with Enter or A. R or Y retries the same run
during play or after the result.

Quick opens the shortcut from Residential Wedge to Civic Plaza and offers
one milestone perk. Standard and Daily take the longer route through Transit Cut
and Service Seam and offer two milestones. In all three modes, complete the
Cache, Pulse and Relay contracts, then defeat both bosses. The sky darkens
from dusk to night as you play.

Take or skip the three timed [side jobs](district-contracts.md#side-jobs).
The token opens **Transit Exit** and restoring the link opens **Service Gate**
after the Moderate falls. **Phoenix Steps** always opens then. Use V or LB to
preview another exit when no job or hold is active. Entering a ring starts
[Extraction](extraction.md). Leaving resets the hold.

In Quick or Standard setup, G or Y draws a new seed. To replay a particular city,
append `--seed 20261212` after `--operations`. Use canonical unsigned 64-bit
decimal. Daily ignores the local selection, locks Normal and uses the UTC date
at launch. Retry keeps the captured day even after midnight. Starting another
Daily through setup samples the date again. An explicit seed keeps Quick and Standard unranked.
To unlock Arc Loom, win a Standard run without an explicit seed and wait
for replay verification. Try it immediately in Patrol, Workshop or Contracts.
Eligible verified wins can earn cosmetic awards. No stat
advantages carry over. History stores private records newest first on
screen. Browse with Up and Down, the wheel or by clicking a row. C, X or
clicking Copy summary copies only the share summary.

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

Use `-- --tutorial` to open Field training setup. Press Enter or A for a
guided Quick run on Assist with Chorus. The first Camera is north of the
start. Step into its field and dodge south to see Exposure rise and contact
break. Follow the Cache marker, stay in its ring for 4 seconds and pick a
countermeasure. You can retry training, but it saves no run and awards no
progress. Court rehearsal is available separately with a matching verified best.

Open setup with P or R3. K or the controller Back button opens gameplay
controls. Select a row, press Enter or A, then press the replacement key
or button. An occupied input swaps the two actions. Escape or Start cancels
capture. Delete or Y restores defaults. Esc or gamepad B saves and closes the
panel. Menu recovery keys stay fixed.

## Settings and Exposure

Adjust text size, motion, captions, contrast, ghost visibility, gamepad
rumble, graphics quality and three volume levels before entering a run.
Use arrows or D-pad and Enter or A. Clicking a row cycles the value.
Scroll over a volume row for 25-point changes. To save, press Esc or the
gamepad B button, or click **Save and back**. If the save fails, press
Esc or the gamepad B button again to leave. To copy the saved profile,
choose **Back up profile** with the B key or the gamepad X button.
Pause shortcuts change settings for the session. Rumble defaults off.
On an active gamepad, a damage pulse takes priority over a dodge pulse.

Each Camera builds Confidence while it sees you. Exposure tracks the
whole network and caps at 1,000. Destroying a Camera adds a 150-point
Tamper Spike once and raises the recovery floor by 50, up to 500. Suppress
it instead to avoid that cost. Destroying a Relay does not incur this cost.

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

These record and unlock instructions apply to ordinary runs. The optional
`--density` test rules use a different identity. Run history and awards
currently accept the standard rules only.

Run the tests in `tests/archive`, `tests/bindings` and
`tests/lessons` through the staged encounter verifier with isolated profiles.
The Linux verifier runs both packs under Linux Godot. See the [private candidate
record](release-candidate.md) for prior Windows results and outstanding checks.
Physical gamepad use and independent player comprehension still need review.
