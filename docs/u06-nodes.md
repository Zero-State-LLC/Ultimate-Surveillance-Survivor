# U-06 · Contextual disruption

For #15, the delegated engineering seam is [Nodes](../game/nodes.gd) reset,
step and snapshot. The timing probes explicitly exercise Signal Jammer. Network practice uses the unbranched 120-tick duration and Civic Pulse cadence in [tuning](../specs/tuning-and-encounters.md).
It does not select a branch, grant upgrades or alter historical fixtures.
The source, events and test poses are original. No live interview took place.

## Accepted ticks

Reset with an admitted recipe. Each accepted tick supplies the settled player,
normalized command, an unprotected damage flag and the shared launch deadline from Pulse. Return detached snapshot,
local phase 5 events and a disabled map for Contact and alert delivery. The
map repeats every suppressed and destroyed socket by decimal ID each tick.
Contact owns Tamper Spike. Nodes owns integrity.

- The nearest surviving socket on the player's surface within 512 Q8 units
  wins. Earlier numeric ID wins ties in admitted order. Use the registered
  interaction point, 2 m inward from the solid mount face for Cameras.
  WorldRecipe checks clear paths to these points. The 001 circles have no
  intervening walls accessible to a legal player pose.
- Hold interact for 60 consecutive ticks. Release, damage, exit or changing
  target clears progress. A suppression committed at T lasts through T+119, or T+179 with Jammer.
  `until` is the first restored tick. Holding during suppression cannot
  prolong it. `nodeSuppressed` and `nodeRestored` announce the edges.
- A targetCycle edge while interacting interrupts the hold and requests one
  immediate contextual hit, including on a suppressed node. The 24-tick
  cooldown uses absolute `ready`. `nodeHit` takes one integrity, with three
  for Cameras and four for Relays. At zero, `nodeDestroyed` permanently
  cancels any restoration. Each event identifies the node then the player
  and includes kind, remaining integrity and restoration tick.
- All 001 Camera sockets are designated. `activeCameras` excludes temporary
  and permanent losses. `networkBlackout` occurs on destruction of the last
  designated Camera. An empty set never grants an award. Blackout changes no
  objective or terminal condition.

## Verification

Run [the test](../tests/nodes/check.gd) from the repository root with an
isolated HOME and absolute output directory OUT.

~~~bash
godot --headless --path game --import
godot --headless --path game --export-pack Windows "$OUT/nodes.pck"
godot --headless --path game --script "$PWD/tests/nodes/check.gd" > "$OUT/source.txt"
godot --headless --main-pack "$OUT/nodes.pck" --script "$PWD/tests/nodes/check.gd" > "$OUT/pack.txt"
cmp "$OUT/source.txt" "$OUT/pack.txt"
~~~

OBSERVED on Linux Godot 4.7.2, isolated module above 16d9620. Tests first
failed on missing Nodes, then missing hit and Blackout behavior. Three runs
per target hashed all 2,016 ordered Nodes results for Standard seed 0 using
synthetic socket poses. Both outputs matched, including digest
`a90b53843bbb18c0e79230423a86f311df46f055364f4947d0ffa37a096c2a8a`.
The Linux editor loaded the Windows preset pack. Sandbox TCP listener errors
appeared during import and packaging. A03, A07 and A12 have partial evidence.
Integrated input, combat timing, native cues, A08 pressure and full campaign
completion require separate verification.

## Integrated network practice

[Controls and decisions](residential-trace.md#network-practice) supersede the isolated node input assumptions above. At the public Course seam the first attempt rejected the network option. [The full tape](../tests/network/blackout.gd) now finishes 14,674 accepted ticks across seven lab pads. It awards Blackout on tick 14,274 and still accepts the 400-tick return. Removing the award failed the independent regression probe. A separate shell check suppresses a Camera, restores it at T+120, destroys it, then changes exercises. The Jammer probe still checks T+180. A missed cycle at spawn and a falsely ready cooldown at Relay 73 both reproduced before the input corrections.

[All 48 results](../tests/network/evidence/editor-packs.json) matched under the Linux Godot 4.7.2 editor across staged source and two data packs. Both local packs hashed to `17e3e42920b46a4e67ca5e9fa3280a8479a6387094adbf12480a2031a74bd705`. Import and pack generation logged blocked editor TCP listeners. Runtime probes exited zero with clean engine logs. No device qualification follows. This exercise changes Exposure pressure. Actual squad escalation belongs to U-11.
