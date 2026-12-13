# Grid Junction · Improper Search Daemon

Start [District Contracts](district-contracts.md) with `-- --contracts`. Clear the cache, defeat three waves and disrupt the Grid Relay. Approach within five metres of the new bell marker. The bell and its phase bands use original Godot geometry, materials and animation. Reduced motion fixes the pose and keeps the phase silhouette.

## Reading the fight

- The first phase pursues and projects a ring on the ground. Cross the outline before impact or dodge through the pulse. Both inner and outer edges count as hits. Cover does not block the floor hazard.
- At 70% and 35% HP the bell closes for 90 ticks. A hit stops at the current boundary. The HUD announces the next phase and blocked damage.
- The second phase alternates offset rings. During a relay opening, stand within two metres of the bell's original pad and hold E or RB for 30 uninterrupted ticks. This relay is a boss interaction at slot 115, separate from the network Relay you may already have destroyed. Disrupt once in phase two, or during each phase-three warning. This cancels the pulse and gives the next 120 ticks a 50% damage bonus rounded up.
- The last phase interleaves the rings and calls for up to two reinforcements per wide pulse. The director warns before arrival and caps summoned actors at six. Recovery also exposes the bell. Direct damage remains viable.

Surviving the final hit clears summoned hazards, opens Authority Court, sets Exposure to 700 and grants 120 protected ticks. Choose a second milestone perk. Death on the same tick ends the run before the unlock. Court's Moderate and extraction are separate tickets.

## Interrupt timing and escape

Watch for the relay marker and the time left to start a hold. The HUD
uses the current Interact binding. Once you start, a mint arc fills around
the courier. The countdown switches to time left to complete the hold.
Damage resets progress. An interrupt that completes on the impact tick
still cancels that pulse.

If there are too few ticks left to finish, the relay marker disappears.
The prompt then points toward the nearer clear edge of the ring. The
dashed mint circle sits inside the red inner boundary. Moving inside
avoids this pulse only. Other warnings can still hit you.

## Evidence and scope

[Two end-to-end tapes](../tests/daemon/run.gd) start at Residential Wedge and take all three jobs. Chorus Assist opened Court at 8,452 ticks with direct damage and 8,380 with three interruptions. [Four more routes](../tests/daemon/optional.gd) let the token expire. A fixed departure from Civic Plaza left Arc Loom behind before its last guard fell. Waiting for actual clearance worked, but the first Arc Loom build died with 60 boss HP remaining. Picking Vitality enabled that route. This is a regression fixture on one seed, not balance evidence.

Independent review found an uncredited vulnerability bounce, a late node hit delaying defeat, a duplicate detection change and inconsistent Camera integrity. [Ricochet](../tests/daemon/late.gd) and [simultaneous death](../tests/daemon/ties.gd) fixtures exercise those boundaries. Tests include controlled setup in addition to the unmodified player command runs. The presentation test checks phase silhouettes, pose and guidance. Device performance, physical controls, visual benchmark, listening and human gates remain open.

[153 local checks](../tests/daemon/editor-packs.json) cover 49 probes on source and both packs plus the late-hit and four-kit probes run separately on the same three targets. Both data packs have SHA-256 `28fc88f55bb93a26589d43e214bb367a8b6c7b7c5ece675d081d8f162f06726b`. Godot 4.7.2 ran on Linux and reported the blocked local editor listener during export. Native verification runs separately.
