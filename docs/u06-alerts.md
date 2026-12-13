# U-06 • Directed Relay alerts

Under owner delegation the public test seam is Contact.reset(recipe, true),
step(tick, player, disabled) and snapshot(). These exercise packet timing,
suppression and Exposure with committed node changes and integer poses.
They exclude interaction admission, visual cues and AI decisions.

## Candidate 001 binding

This opts into the first M03 network rules from [gameplay-v3](../contracts/gameplay-v3.json).
Ordinary reset retains the standalone [U-05](u05.md) projection. Only an
admitted recipe may enter play. The same disabled map now accepts Relay IDs.
The caller supplies suppression on every affected tick. Destruction persists.

- Phase 6 processes prior packets in enqueue order, then new crossings in
  numeric Camera order. Confidence crosses 400, 700 and 900 upwards. Each
  crossing freezes the observed player's Q8 position, source sector, current
  Confidence and next source sequence. A new crossing after decay can emit again.
- Follow directed edges to the first four distinct live destinations in numeric
  ID order. A hop takes 12 ticks, with at most four hops including the first
  Camera-to-Relay edge. Only the first arrival per source, sequence and
  recipient delivers. A packet born at T expires before delivery at T+180.
  Deduplication keys expire then too. The hop limit normally ends propagation
  sooner. No re-reading the player's position on receipt.
- An interrupted edge loses the packet immediately on commit, even for one
  tick of suppression. Reporting the drop then ensures it cannot deliver on
  a restored edge. Disabling the original source after forwarding leaves
  subsequent edges unaffected.
- The detached alerts snapshot contains pending hops, delivered hops for this
  tick, seen expiry ticks, source sequences, destroyed and currently blocked
  ID maps. Phase 6 events use alertEmitted, alertDelivered and alertDropped.
  Their IDs are the edge endpoints, both the source on emission. Payloads
  carry source, sequence, sector, x, y, z, confidence, threshold, emittedTick,
  expiresTick, from, to, hop and dueTick.
- Each first delivery adds 12 to the direct contact gain before the joint
  cap of 24. Phase 8 then settles Tamper Spike, recovery and Detection State
  once. A delivery restarts the 60 clear ticks. Relay destruction carries
  no Camera penalty.

## Verification

OBSERVED on Linux x86_64, Godot 4.7.2 headless, base 16d9620, seed 0
Standard. The project and test use original game data. An additional
synthetic branching graph exercises fan-out, duplicate edges, convergent
paths and a cycle outside the admitted linear recipe. The test runs through
the TTL boundary and checks expiry of deduplication state. No admitted
four-hop path can take 180 ticks.

Reproduce with isolated HOME and an empty absolute output directory OUT.

~~~bash
godot --headless --path game --import
godot --headless --path game --export-pack Windows "$OUT/alerts.pck"
for name in alerts contact; do
  godot --headless --path game --script "$PWD/tests/$name/check.gd" > "$OUT/$name-source.txt"
  godot --headless --main-pack "$OUT/alerts.pck" --script "$PWD/tests/$name/check.gd" > "$OUT/$name-pack.txt"
  cmp "$OUT/$name-source.txt" "$OUT/$name-pack.txt"
done
~~~

Initial failure excerpts from successive public tests included “Too many
arguments for reset”, “FAIL A03 directed four-hop route”, “FAIL A07
interrupted link”, “FAIL A03 fanout, diamond, cycle and dedup” and
“FAIL A12 committed Relay outage”. Final source and pack stdout matched
for both suites. Each of three 300-tick trials hashes all compact JSON
step results with ordered events while varying detached snapshot reads.

~~~text
Alerts 0 14b786cce7ed50a272a9f3ba88e5db250291ccbe1d31a0477959ceea9db39793
Alerts 1 14b786cce7ed50a272a9f3ba88e5db250291ccbe1d31a0477959ceea9db39793
Alerts 2 14b786cce7ed50a272a9f3ba88e5db250291ccbe1d31a0477959ceea9db39793
PASS alerts
~~~

All U-05 hashes matched its archived source evidence. The current U-05
test additionally prints PASS A07 retire Confidence on destruction.
Isolated pack SHA-256 was
`90ba7eda5effba34f0bf9a67638fa12c8af70fd1f38aa92e7a1285994e2703d5`.
The sandbox reported editor listener creation errors on import and export.
The Linux editor ran the pack. Native Windows behavior and independent
player review remain open. This supplies partial evidence for A03, A07,
A08 and A12.
