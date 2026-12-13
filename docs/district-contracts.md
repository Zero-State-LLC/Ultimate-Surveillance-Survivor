# District Contracts · U-10

Start the isolated encounter with `-- --contracts` or press P, Tab twice and Enter from the default study. On a controller press R3, X twice and A. Change kit with left and right, difficulty with up and down. For a first run, try Chorus on Assist.

1. Walk east into the signal cache and stay inside its two-metre ring for four seconds. Leaving resets progress. Pick a countermeasure.
2. Follow the open ramps through Transit and Service to Civic Plaza. Step into the pulse zone and defeat the three announced guards. Ordinary patrols can still arrive. Choose a specialization.
3. Follow the east ramp to Grid Junction. Hold E or RB beside the marked Relay to suppress it and keep it offline for two seconds. Alternatively, hold the interaction and fire at the node with Tab or X. Destroying it also counts. Take the first milestone perk.

The original contract tape stays open for side jobs after the last core. The current playable route continues to the [Grid Daemon](grid-daemon.md) and its second milestone. Defeat the [Moderate](authority-court.md) to open [Extraction](extraction.md). This is an unranked exercise without permanent upgrades or Gate 1 approval.

## Side jobs

Accept with Y or L3. Decline with J or B. Wait to accept until the approach looks feasible. The distance hint measures straight-line distance. The arrow follows open ramps and leaves navigation around street obstacles to the player.

Each job gets 20 seconds of active time. Collect the Transit token, escort the Civic group to the refuge in Service, or restore the link that opens the direct Residential to Civic ramp. Jobs appear in that order. An active job takes over the navigation marker. The core objective stays visible. Declining or running out of time advances the list and leaves the main route intact.

A successful job offers up to 20 HP or a seeded perk. Two perk slots are reserved for required milestones. If both optional perk slots are full, recovery is the only offer. Pause and choices stop the clock. Release movement and confirm on a fresh press.

## Verification

[Command tapes](../tests/contracts/complete.gd) exercise the gated route on seed 20261212. One takes all three jobs, completes the three core objectives and commits six selections over 7,179 active ticks. The other lets the token expire and still clears all three cores over 5,219 ticks. Tests compare event and state digests across source and both editor packs. [Input tests](../tests/contracts/menu.gd) cover setup, pause, controller decisions and retry.

Independent review caught a D-pad movement conflict, late offers of perks that require another core, insufficient spacing after a blocked arrival and an ambient reinforcement too close to a wave. The revised tests enforce eligibility and actual arrival intervals. The director reserves one slot and uses a fresh warning after a veto. A guard already present can become the marked target when both lanes are blocked.

These are scripted checks. Human route comprehension, balance, physical controller behavior and device performance remain open.

[129 local results](../tests/contracts/editor-packs.json) cover 43 probes in each of source, Windows data pack and Linux data pack. Both SHA-256 values were `9f8e51fd7b59f3dd8a1c676335be2da3eb9bbe644a28bd502ef2f1d919f2f001`. All three used Linux Godot 4.7.2. Sandbox restrictions blocked the editor TCP listener during import and export. Hosted verification is separate.
