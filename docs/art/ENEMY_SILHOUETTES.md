# Enemy silhouettes, telegraphs and detail levels (Civic Pulse encounter)

The [R3 cast addendum](R3_CAST.md) supersedes these historical shape descriptions, visual texture pin and tier counts for the private R3 encounter. Retain the R2 numbers for reproducible comparisons.

Scope: the six horde roles baked by [vat.gd](../../lab/encounter/vat.gd) and drawn by [horde_mesh.gd](../../lab/encounter/horde_mesh.gd), plus the Daemon and Moderate bosses ([daemon_view.gd](../../lab/encounter/daemon_view.gd), [moderate_view.gd](../../lab/encounter/moderate_view.gd)). This is presentation only. Timing comes from the kernel forecast and resolution events, and nothing is written back. The Correlator is built inline in `main.gd`, which Lane A owns, so it is not covered here.

## Animation encoding

Each instance carries `INSTANCE_CUSTOM = (code, track, blend, hit)`. Every role has 16 frames on each of three tracks.

| `code` | Meaning | Clock |
| --- | --- | --- |
| [0, 1) | Looping idle or hover, phase offset | `vat_time` (tick × 0.025) |
| [1, 2) | Walk cycle: 1 + gait phase | distance travelled ÷ stride, not time |
| [2, 3] | One-shot attack clip: 2 + progress | the kernel forecast |

The attack clip anticipates over frames 0 to 11, ending in an ease-out hold. The strike lands on frame 12 (progress 0.8) and recovers by frame 15. A cast runs from `hitTick − windup` to `hitTick`, so its progress depends only on the tick: a seeked timeline (Creator Studio) shows the same frame whatever it showed before, and a cast first seen late starts at its true phase. The windup is the kernel profile for the forecast's `kind` from `game/roles.gd` (informant 24, drone 30, witch 36, vendor, warden and cloud 48). Pattern volleys take theirs from the kernel warning event. Studio stages no kernel, so it falls back to 48 ticks, which matches its 48-tick warning timeline.

- **Strike.** It plays from `hitTick` when a resolution event names the source (damage, guarded, miss or evaded), or while a launched projectile is still in flight. A projectile's later resolution keeps its launch as the strike.
- **Recovery.** Frames 12 to 15 play over 10 ticks, and the clip then blends back to the role's state over ticks 6 to 18.
- **Interrupted.** A kernel `interrupted` event holds the pose reached at that tick, at most frame 11, and fades it out over 8 ticks. This includes an interruption on `hitTick` itself, which `roles.gd` checks before the hit. A forecast that disappears with no event poses nothing.
- **Reduced motion.** A single static anticipation pose (frame 8) is held while winding. Otherwise the figure stays at rest.

The walk cycle applies to the vendor, warden and informant. Their legs shear about the hip with a planted stance phase, and each faces its travel direction, turning at 0.3 rad per tick. If a walker has not moved for 8 ticks, the cycle fades back to stance. The density test measures planted sole slip at 2 cm or less, with lift above 5 cm in swing. Presents may be sparse (fast-forward, scripted captures). The gait still advances by distance, and restarts only after a 60-tick gap or a step longer than the walker could cover. Loop and gait phases are capped at 0.998, below the shader's track thresholds, so no idle offset reads as a walk.

## Per role

Rows are in grayscale silhouette order: what tells the roles apart without color at play distance.

| Role | Silhouette at play distance | Telegraph (anticipation, then strike) | Change in this lane |
| --- | --- | --- | --- |
| Vendor | Squat box, striped awning, chimney | Rears back and rises, awning lifts, then lunges with the drawer out | Planted waddle; drawer strike clip; chimney and roof cap kept at far detail |
| Interceptor drone | Wide flat cowl between two X-marked nacelles | Nose tilts up, nacelles fold into a V, rotors spin up; then nose-down recoil and the nacelles snap flat past level | Nacelles from ±0.70 to ±0.60 m; V-fold telegraph; tail pack kept at far detail |
| Fog cloud | Ring of pale pods around a dark mast | Pods draw in and rise; then burst out to 1.5× and the ring expands | Mast tip and vapour nozzles kept at far detail |
| Relay warden | Tall slab shields either side of a narrow body | Body pitches back, shields swing open; then the shields slam forward | Shields from ±0.54 to ±0.48 m; planted stride with lean; carapace kept at far detail |
| Informant | Thin biped with a whip antenna and a pale panel | Coils down and back; then a long lunge with the hips and feet following | Planted long stride; coil and lunge clip |
| Signal witch | Tallest: dark cone with a striped mast | Mast leans back with the dish tilted; then it whips forward flat | Clip retimed to the forecast |

Bosses telegraph from their forecast `dueTick`, which is 60 ticks after the warning. Anticipation depends only on the ticks left before `dueTick`. The strike plays only for a confirmed resolution, and a forecast that ends any other way relaxes from the pose it reached:

- **Moderate.** It is never interrupted. Its snapshot dates every verdict: `ready` is set to the verdict tick + 105, and in phase three `vulnerableFrom` to the verdict tick + 1 (`game/moderate.gd`).
- **Daemon.** Both of its outcomes set `ready` to the recovery tick + 120 (`game/daemon.gd`). When the presenter receives kernel events (`consume`), a `daemonResolved` event confirms the slam. Without events:
  - phase one cannot be interrupted;
  - in phase two only an interruption opens the vulnerable window;
  - phase three opens that window for both outcomes, so the view infers an interruption (INFERRED) from the relay channel, from a hold that reaches `DISRUPT_TICKS` on that tick.

| Boss | Anticipation | Strike and recovery |
| --- | --- | --- |
| Daemon | Bell rises 0.32 m, rings flatten and wind ±1.6 rad, band shrinks 20% | Bell drops and squashes, band expands 50%, recovers over 14 ticks |
| Moderate | Court rises 0.28 m and pulls back 0.4 m on a charge; rays fan out 45% | Court snaps 0.55 m forward on a charge and drops; pans swing; recovers over 14 ticks |

## Detail levels

Each role emits its geometry far, then mid, then near. The levels are vertex prefixes of one mesh, so all three share one vertex-animation texture and one material. The parts that make the silhouette are in the far level.

| Role | Near | Mid | Far | Extents w × h × d (m) |
| --- | ---: | ---: | ---: | --- |
| Vendor | 512 | 452 | 248 | 0.84 × 1.54 × 0.94 |
| Drone | 288 | 264 | 168 | 1.54 × 0.46 × 0.85 |
| Cloud | 616 | 580 | 292 | 0.93 × 0.89 × 0.94 |
| Warden | 396 | 324 | 216 | 1.31 × 1.79 × 0.87 |
| Informant | 296 | 256 | 164 | 0.43 × 1.88 × 0.93 |
| Witch | 440 | 320 | 216 | 0.82 × 2.48 × 0.64 |
| Daemon (boss) | 1,380 | n/a | n/a | was 2,628 |
| Moderate (boss) | 1,000 | n/a | n/a | unchanged |

All levels are under the 1,800 opponent and 2,500 boss budgets. The density VAT test asserts the 1,800 limit for every level, and the Daemon test asserts its 1,380.

**Level choice.** Each horde chunk takes a level from its nearest point to the camera focus. Chunks within 42 m use near detail (26 m in performance mode), within 1.6 times that use mid, and beyond that use far. A mass-horde floor drops every chunk to at most mid detail once 400 enemies are visible, and releases at 320.

**Counted in the density VAT test**, which asserts these figures, with 1,000 visible instances:
- **Triangles: 366,156 against 424,780.** Each instance's count is multiplied by the triangles of its selected level and summed; 424,780 is the total if every instance used near detail. This is arithmetic, not a GPU capture.
- **24 batches.** This counts the non-empty chunk-by-role MultiMeshes. It is not a draw-call count: shadow passes add draws for the chunks within shadow range.

Because levels are chosen per 64 m chunk, most of the on-screen saving comes from the mass-horde floor. Per-instance level batches would save more, and are a follow-up.

## Collision radii: PROPOSED kernel change

OBSERVED: the kernel keeps enemies at least 1 m apart, centre to centre (`game/director.gd`). That is an effective body radius of 0.5 m for every role. It has no separate hurt radius per role.

OBSERVED: the visuals now sit within that radius for the vendor, cloud, informant and witch. The drone's half-width is 0.77 m, down from 0.88 m. The warden's is 0.65 m, down from 0.72 m. Bringing the drone and warden further in would lose their read: they are told apart by width.

PROPOSED, for a new rules version, not applied here: give each role a body radius (separation) and a hurt radius (weapon hits):

| Role | Body | Hurt |
| --- | ---: | ---: |
| Drone | 0.75 m | 0.6 m |
| Warden | 0.65 m | 0.55 m |
| Others | 0.5 m | 0.45 m |

This changes separation, crowd packing and weapon outcomes. It needs a new rules identifier, new tapes and a balance pass. It must not edit existing digests.

## Checks

- [tests/density/vat.gd](../../tests/density/vat.gd) covers:
  - frames 0 and 15 of the clip at rest;
  - the strike snap at frame 12;
  - walk-cycle slip and lift;
  - level prefixes;
  - strike timing against `hitTick`: confirmed, interrupted (including on `hitTick`), vanished without an event, and a drone projectile in flight;
  - walking at every tick and at sparse presents, and idle phases below the walk threshold;
  - the 1,800-triangle level budget and the 1,000-instance triangle and batch counts;
  - the mass-horde floor.
- [tests/sdk/actor_preview.gd](../../tests/sdk/actor_preview.gd) checks that Studio's enemy and Moderate attack and warning poses are seekable: each matches a fresh preview after any earlier view.
- [tests/density/present_bench.gd](../../tests/density/present_bench.gd) times `present()` on 1,000 enemies. It prints indicative timings only.
- [tests/art/tatami_vat.gd](../../tests/art/tatami_vat.gd) covers the private study's coated faces. Valance panels and the informant snout opt out of coating.
- [tests/daemon/view.gd](../../tests/daemon/view.gd) and [tests/moderate/view.gd](../../tests/moderate/view.gd) cover the boss presenters. They check that anticipation depends only on the forecast, that the slam or verdict plays on a confirmed resolution, and that it does not play on a Daemon interruption on the due tick or on a Moderate phase change.
- The SDK horde test pins the stock VAT digest `fd6188ef…afb3`.

## Open

- The drone's static windup is the weakest grayscale read from above. It relies on the V-fold in motion and the forecast lane decal.

Closed after Lane B merge:
- Real-game 1080p Civic Seam frames at Lane A's 45° camera angle were captured and visually inspected on `d81e68f` and `f95e9d6`.
- `lab/encounter/main.gd` now forwards `course.events` via `model.consume(course.events)` (landed in `d81e68f`), so the encounter supplies `daemonResolved` directly to `daemon_view.gd`; the phase-three snapshot fallback remains only for eventless callers.
