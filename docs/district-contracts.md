# District Contracts · U-10

Launch with `-- --contracts` for unranked practice. From the title, choose Quick to open setup, then use Tab or X until you see Contracts. Change kit with Left and Right, difficulty with Up and Down. Press Enter or A to start. For a first run, try Chorus on Assist.

1. Walk east to the Cache and stay inside its ring for 4 seconds. Leaving resets progress. Pick a countermeasure.
2. Follow the open ramps through Transit Cut and Service Seam to Civic Plaza. Step into the Pulse zone and defeat the three announced guards. Ordinary patrols can still arrive. Choose a specialization.
3. Follow the east ramp to Grid Junction. Stand within 2 m of the marked Relay. Hold E or RB for 1 second to suppress it. It must stay offline for 2 seconds. You can also destroy it by holding E and tapping Tab, or holding RB and tapping X, once per shot when ready. Take the first milestone perk.

The original contract tape stays open for side jobs after the last core. In Contracts practice, defeat the [Improper Search Daemon](grid-daemon.md) for the second milestone, then the [Algorithmic Moderate](authority-court.md) to open [Extraction](extraction.md). Practice grants no permanent upgrades. Gate 1 remains open.

## Side jobs

Accept with Y or L3. Decline with J or B. Wait to accept until the approach looks feasible. The distance hint measures straight-line distance. The arrow follows open ramps and leaves navigation around street obstacles to the player.

Each job gets 20 seconds of active time. Collect the token in Transit Cut, escort the group from Civic Plaza to the refuge in Service Seam, then restore the link in Service Seam. In Contracts, Standard and Daily, Restore opens the ramp from Residential Wedge to Civic Plaza. Quick and Field training already have that shortcut. Restore opens the Transit Cut–Service Seam ramp there.

An active job takes over the navigation marker. Declining or running out of time advances the list and leaves the main route intact.

A successful job offers up to 20 HP of healing or a perk. Once you have two optional perks, only healing is offered. Pausing or choosing a reward stops the clock. Release movement and action controls before confirming.

## Verification

[Command tapes](../tests/contracts/complete.gd) exercise the gated route on seed 20261212. One takes all three jobs, completes the three core objectives and commits six selections over 7,179 active ticks. The other lets the token expire and still clears all three cores over 5,219 ticks. Tests compare event and state digests across source and both editor packs. [Input tests](../tests/contracts/menu.gd) cover setup, pause, controller decisions and retry.

Independent review caught a D-pad movement conflict, late offers of perks that require another core, insufficient spacing after a blocked arrival and an ambient reinforcement too close to a wave. The revised tests enforce eligibility and actual arrival intervals. The director reserves one slot and uses a fresh warning after a veto. A guard already present can become the marked target when both lanes are blocked.

These are scripted checks. Human route comprehension, balance, physical controller behavior and device performance remain open.

[129 local results](../tests/contracts/editor-packs.json) cover 43 probes in each of source, Windows data pack and Linux data pack. Both SHA-256 values were `9f8e51fd7b59f3dd8a1c676335be2da3eb9bbe644a28bd502ef2f1d919f2f001`. All three used Linux Godot 4.7.2. Sandbox restrictions blocked the editor TCP listener during import and export. Hosted verification is separate.
