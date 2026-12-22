# Civic Seam fixed fields

CS-1B · #2 · A03–05, A07–09, A12 · engineering candidate

## Recipe and registration

`World.compile(World.civic_request(seed, mode))` selects `uss-worldgen-002` and `uss-civic-seam-002`. The seed is a canonical unsigned decimal string. Quick, Standard and Daily share the registered stations. The city keeps the original seven seeded column placements, spawn draws, ramp geometry, gate tokens, slot IDs and directed Relay graph. The authored fields stay in the same place from run to run so the learned openings work on a return trip. Grid's wheeled mast is parked. The Captain's policy hardware remains outside the 14 designated Cameras.

Existing rules 001 and 002 continue to use worldgen 001. Admission requires all six matching request fields and a valid regenerated recipe. [Source](../game/world_source.gd) pins two compact sorted JSON records. The new source pin hashes `{"base":SOURCE,"plan":CIVIC_PLAN}`. The new content pin hashes `{"base":CONTENT,"tuning":CIVIC_TUNING}`. These bind the inherited plan and gameplay table by digest. Unknown pairs, mixed pins and substituted geometry fail before tick 1.

All coordinates below are metres in X,Z order. The mount is a 2 × 2 m solid 3 m high. Its center is distinct from the legal interaction socket 2 m beyond its face. The field bounds below are the maximum illuminated areas in local metres before clipping.

| Surface and sensor | Camera / mount | Local mount → socket | World mount → socket | Local X | Local Z |
|---|---|---|---|---|---|
| 21 Dome | 71 / 42 | −2,−14 → −2,−11 | −66,−14 → −66,−11 | −9…−1 | −13…1 |
| 21 Storefront | 72 / 43 | 19,−14 → 16,−14 | −45,−14 → −48,−14 | 11…18 | −17…−11 |
| 22 Traffic Reader | 74 / 45 | −13,−12 → −10,−12 | −77,52 → −74,52 | −12…2 | −15…−9 |
| 22 Traffic Reader | 75 / 46 | 13,−3 → 10,−3 | −51,61 → −54,61 | −2…12 | −5…−1 |
| 23 Ornamental Civic | 77 / 48 | −12,5 → −9,5 | −12,5 → −9,5 | −11…3 | 2…7 |
| 23 Ornamental Civic | 78 / 49 | 12,5 → 9,5 | 12,5 → 9,5 | −3…11 | 2…7 |

Ground Y is 0 m on 21 and 2 m on 22 and 23. Elsewhere the original wall mounts remain at local (±19,−14) with sockets (±16,−14). For surfaces 24–27 each paired row specifies sensor skin, extent inward from the socket and half-width in metres.

## Edge and tick rules

[Contact](../game/contact.gd) clips each aperture against its pad at reset. All authoritative extents are signed Q8. Each intersecting blocker shades the full strip behind its near face, parallel to the mount-to-socket axis. For every 2 m in depth an outer edge spreads 1 m away from the lens. The union of these shadows is removed before sensing. This stepped projection makes the HVAC corner predictable without a moving scan.

The remaining ground tiles have disjoint interiors and share closed rims. A ground anchor exactly on a lit rim counts, including at a notch. Crossing a shared tile edge within one Camera adds no second gain. The visible tiles in `snapshot.contact.cameras[].field` are exactly those sampled. After accepted travel and node changes, test the settled anchor on its own surface. Movement can slide along a solid with a 1 m half-width square. Each active Camera samples once in numeric ID order. A suppression or destruction on this tick removes that field before sampling. A restored Camera resumes sampling on the first restored tick. Neither a visual lens turn nor a streamed chunk moves a field.

- The bolted HVAC at local (−5,−4), world (−69,−4), is solid 64. Its 4 × 4 m footprint blocks movement, projectile travel and Camera sight. A cosmetic wall cutaway changes none of these.
- Mist 65 by the Storefront occupies local X 13…14, Z −15…−13 and Y 0…2. Its `screens` entry masks fixed Cameras only. The Courier, shots and ordinary patrol sight pass through.
- Painted markings, rain, rails and signs have no blocking geometry.

## Playing the routes

Residential starts inside the shadow at (−8,0). Move north beside the box to make contact, then back south. A straight run east crosses the short illuminated strip. Going via Z = 3 reaches the cache quietly. In Transit enter from negative Z, take X = 4 past the first reader, cross the 4 m seam at Z = −7, then pass the other reader at X = −4. Turn east through Service. Quick can instead take Residential's east bridge straight to Plaza.

In Plaza, (0,6) is local Relay 79. Standing there gives simultaneous contact. Moving beyond X = 3 leaves 78 watching. To reach the Relay from the pulse pad without crossing a field, circle outside the negative X mount at X = −15, then approach at Z = 8 along the sheltered edge. The 2 m interaction radius includes the endpoint. Through Service the same opening is available from positive Z. Grid disruption still requires Relay 85. No Camera has to be destroyed to travel these routes.

[Baseline probe](../tests/fields/baseline.gd) reproduces the original 300 recipes and the held versus idle socket 71 reporting sequence. [Civic checks](../tests/fields/check.gd) exercise the registered replacements. Use the staged Civic Pulse project and an isolated profile for each script.

```powershell
python -B -c "from pathlib import Path; from scripts.verify_encounter import stage; stage(Path('../field-check/src').resolve())"
& $Godot --headless --path ../field-check/src --script "$PWD/tests/fields/baseline.gd"
& $Godot --headless --path ../field-check/src --script "$PWD/tests/fields/check.gd"
```

These probes use public simulation snapshots. Device timing, human recognition and renderer agreement are separate checks.
