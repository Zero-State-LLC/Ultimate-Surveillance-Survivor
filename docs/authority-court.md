# Authority Court · U-13

Start [District Contracts](district-contracts.md), defeat the [Daemon](grid-daemon.md), take your second milestone and follow the east ramp. Move within 5 m of the scales to face the Algorithmic Moderate. Watch the lines and disks for the next attack.

1. Sidestep the marked charge and the two line volleys. During a charge warning the Moderate stops moving. Walls restrict line attacks.
2. Public Safety projects three-metre zones. Civil Liberties halves Exposure from Camera contact and speeds up pursuit. Each policy lasts six seconds while this phase continues. The next policy appears one second early.
3. Watch for offset disks and incoming reinforcements. After each attack the scales are vulnerable for 2.5 seconds. Hits in this window deal 50% more damage, rounded up.

At 70% and 35% HP, damage stops for 1.5 seconds while the next phase is announced. Survive the final hit to open [Extraction](extraction.md). Phoenix Steps is always available. If Lockdown is active in the Court, it stays active.

## Reproduction

The [review tape](../tests/moderate/run.gd) takes all three jobs and reaches the Court through actual accepted commands. The movement policy reacts to a warning five ticks before impact when a dodge is available. The [four loadout routes](../tests/moderate/kits.gd) instead let the token expire, finish the three core objectives and fight both bosses. They use Assist on one seed. They do not establish balance across difficulties, input latency or player comprehension.

The [timing tests](../tests/moderate/ties.gd) seed rare end states. Independent review located an alias to mutable display geometry and a discrepancy between pursuit and sensing when a policy change and phase break coincided. Authority now copies its solids and samples the policy before impacts. The [pressure fixture](../tests/moderate/pressure.gd) also checks four simultaneous warnings at double text size, the bearing of an offset disk and the phase caption.

## Presentation study

The scales, their animated parts, Court brass and stone inlays, Grid service markings and articulated courier are original procedural meshes. No external models or textures are included. The staged encounter uses the new runner in place of the historical courier. The Relay build and title remain independent. A slope probe recorded 35 planted intervals out of 39. Reduced motion uses a shallow brace on dodge.

Native review requests 30 frames at three-tick intervals across the opening charge and five 1080p stills across phases, policy warning, active pursuit and victory. The hosted renderer uses software Vulkan. Human Gate 1, listening, physical devices and sustained performance remain open.

[189 local checks](../tests/moderate/editor-packs.json) at ad67ae7 matched source and both editor packs. Each data pack had SHA-256 07cd03fd0e7080c5b3795e719f681135f3ad658e903816fd762c55caed3722ba. Local import and export reported blocked editor TCP listeners. The four Assist routes finished at ticks 8694, 9006, 11017 and 11031. The all-jobs route ended the fight on tick 11037 with 54 HP.
