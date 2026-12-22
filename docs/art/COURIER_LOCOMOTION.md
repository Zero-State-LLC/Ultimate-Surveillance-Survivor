# Courier locomotion v2 (Civic Pulse encounter)

Scope: the encounter Courier in [runner.gd](../../lab/encounter/runner.gd), staged as `courier.gd`. The corridor lab clips in the [animation standard](ANIMATION_STANDARD.md) are separate and unchanged. Presentation only. The figure reads the accepted snapshot, the accepted event journal and its own position each tick. It never writes to the kernel state or the journal, and it keeps no wall-clock or frame-rate timing.

## Inputs

| Input | Source | Used for |
| --- | --- | --- |
| Position per tick | `pose(at, normal, tick)` | Travel, speed, stride, lean, stop-settle |
| `player.facingX/Z` | snapshot | Facing while standing or dodging |
| `player.dodgeTicks` | snapshot | Dodge brace: 18 ticks, deepest at ticks 4 to 12 |
| `launch` events with `primaryId` 124, payload `vx`/`vz` | `consume(events)` | Cast pose on the launch tick, aim, emitter flash |
| `damage` events with `secondaryId` 124, payload `amount` | `consume(events)` | One flinch per hit, away from the source enemy |
| `pulse.lastDamage` and the source enemy position | snapshot | The same flinch when the journal is not fed, and the push direction |
| `extraction.active`, `hold` and `routes[].required` | snapshot | Uplink arm raised while holding an exit |
| `terminal` | snapshot | `death` slump, `extracted` arm overhead |
| Reduced motion | `presentation(state, reduced)` | The reduced variant below |

`next_running` and `moved = distance` keep their meaning. The stop-settle runs for 12 ticks after the last accepted move.

`consume` keeps the six most recent launches and hits, one per accepted tick. Other actors' launches and hits are ignored. Any journal event earlier than the last one heard means the journal started again on this Courier (a replay seek re-simulates from the start, or a retry reuses the node), so later records are dropped. A pose for an earlier tick than the last one shown drops records after that tick in the same way. Every combat layer is a function of the accepted tick, those records and the snapshot. A pose is therefore the same whatever frames were shown before it, so Studio previews and replays can seek.

## Feet and legs

- **Planted feet.** Each sole has a world contact point. A planted sole stays fixed while the body passes over it. The swinging sole travels from its lift point to a target a quarter stride ahead of the hip. Stride length scales with speed, from 1.12 m up to 1.72 m at the kernel's 0.075 m per tick.
- **Starts.** The sole further behind the travel direction steps first, with a half-length swing. The other sole holds support.
- **Turns and pivots.** On any change of travel direction sharper than 30°, the gait re-times around the planted sole. A sole left behind steps next. The swinging sole continues from where it is toward its new target, and lands where it is if it cannot reach the stance spot. A reversal of more than 2.2 rad starts a pivot. The body then turns at 0.62 rad per tick for 10 ticks instead of 0.3.
- **Stops.** A swing in flight finishes to stance over 5 ticks. Then each foot squares up to neutral over 7 ticks, worst first.
- **Leg solver.** This is an exact two-bone solve with a 0.445 m thigh and shin. The thigh leans from the hip-ankle line toward the sole's toe direction by half the knee angle, so the knee always points where the foot points. The solve closes on any reachable ankle.

## Body

- **Spine.** A chest joint 0.2 m above the pelvis carries the torso, shoulders, hood, arms, satchel and straps. The belt, skirt and coat tails stay with the pelvis, so the upper body can turn over planted legs.
- **Lean.** A follower lags the accepted velocity at 0.35 per tick. The lean is the difference, so the body pitches forward on a start, back on a stop, and into the turn while cornering. Reduced motion, the dodge and teleports clear it.
- **Dodge.** The body sinks into the slide and rises over the last six accepted ticks. Both soles ride with the body.
- **Extraction.** The uplink arm rises with the hold (smoothstep over 8 ticks, scaled by progress). `extracted` lifts it overhead. `death` slumps the figure.

## Combat

All combat layers sit on top of locomotion. The legs, planted soles, lean and pivot run unchanged underneath them.

- **Wrist emitter.** A hand socket sits 0.4 m down the right forearm, at the front of the glove. It carries an ochre collar and a cyan lens, both hexagonal prisms of 24 triangles. The socket is a child of the forearm, so the emitter follows the hand through every motion with no catch-up.
- **Cast.** Each launch of the Courier's own shot starts a cast on its exact accepted tick. The cast envelope is three-quarters up on the launch tick and full two ticks later. It holds for 8 ticks and is released by tick 22. Overlapping casts combine, so the arm stays up through rapid fire. The right arm swings up along the newest launch's aim and punches nearly straight. A rotation blend from the locomotion arm keeps it continuous. The off hand comes up into a half guard. The lens flashes on the launch tick, keeping 60 % of the flash each tick after (a factor of 0.6 per tick). It glows through the hold, and the chest recoils slightly with the flash.
- **Aim and twist.** The aim is the shot's velocity, relative to the legs' heading. The torso turns up to 0.9 rad toward it, and the casting arm takes the rest within its reach: 2.4 rad back along the right side and 1.0 rad across the chest. The hood looks up to 0.5 rad further. Aims resolve toward the emitter (right) side all the way round to a seam 2.4 rad to the left rear. So a shot straight back while running away is taken over the right shoulder. Within 0.7 rad of the seam, twist, look and arm fade out, so nothing flips across the back. During a pivot the torso holds the aim while the legs turn underneath it.
- **Hit flinch.** Every hit younger than 18 ticks adds its own envelope along its own push. The envelope reaches full strength within 2 ticks and recovers from tick 3 to tick 18. The push points away from the source enemy, or straight back if that enemy is no longer in the snapshot. A single hit gives exactly the earlier flinch. A second hit adds to the first instead of restarting it, and stacked hits saturate softly above one, so the hood never snaps. A hit lowers the casting arm by up to 60 %.
- **Idle.** A standing Courier breathes every 150 ticks and shifts weight every 450, phased from the accepted tick alone. The hood travels about 9 mm, and both soles stay planted. Idle fades in as the Courier stops. It fades out as the dodge brace builds and is off at the brace's deepest. It is also off in terminal poses and in reduced motion.
- **Reduced motion.** This uses the existing `reduced` accessibility setting. The arm keeps a quarter of the cast raise, and the lens keeps its steady glow without the flash. There is no twist, look, recoil, guard, flinch or idle cycle. Switching back to full motion restores the same cast pose.

Death and extraction release the cast and its flash. The death slump applies on the terminal tick.

## Silhouette and budget

The close camera added a hood peak, a chest strap, a parcel chevron and booted soles. The wrist emitter adds 48 triangles. Fewer segments per primitive bring the figure to 2,440 triangles over 61 parts, inside the 2,500 Courier budget. The 272-triangle ground ring and tabs are not counted, because they are UI. The previous Lane B draft measured 5,880 triangles and the baseline measured 4,920.

## Checks

[tests/art/runner.gd](../../tests/art/runner.gd) runs in the encounter verifier on source and on both exported packs.

| Check | Limit | Measured |
| --- | --- | --- |
| Inclined straight run: planted intervals | at least 32 of 39 | 39 of 39 |
| Start, reversal, right turn, diagonal, stop: a sole supports every tick | 0 unsupported | 0 |
| Planted sole slip through turns and the pivot | 2 cm | 0.0 cm |
| Lowest sole corner below the street | 6 mm | 0.0 mm |
| Leg closure on the ankle | 1 cm | 0.0 cm |
| Run broken by a dodge (ticks 24 to 42) and a death at tick 64: slip, sink and closure | 2 cm, 6 mm, 1 cm | 0.0 cm, 0.0 mm, 0.0 cm |
| After the death the pose holds still | under 1 mm per tick | under 1 mm |
| Cue and combat poses mutate the snapshot or the journal | never | never |
| Courier triangles, ground ring excluded | 2,500 | 2,440 |
| Cast raise on each launch tick, and the lens flash | over 25 cm, over 0.8 | 30 cm, flash on every launch tick |
| No cast before the first launch, for another actor's launch, or after release | none | none |
| Twist toward an aim 40° right, and the emitter's pointing error | 0.3 to 0.9 rad, 0.26 rad | 0.70 rad, 0.004 rad |
| Aims round the full circle: twist limit, largest change per 10°, hand clearance | 0.9 rad, 0.35 rad, over 30 cm | 0.9 rad, 0.32 rad, 31 cm |
| Rear aims (120° right to straight back): twist toward the emitter, emitter pointing | below -0.5 rad, 0.26 rad | passes at every 10° |
| Two hits 8 ticks apart: hood keeps moving into the second hit, largest step versus one hit | no reversal, at most one hit's step | 15.3 then 21.2 cm, 9.3 cm (one hit 9.3 cm) |
| Two hits: settled 18 ticks after the last, reduced motion | settled, under 2 mm | settled, under 2 mm |
| Idle hood travel, idle sole slip | 4 mm to 3 cm, 0.5 mm | 9.1 mm, 0.0 mm |
| Skipped frames, and seeking back and forth, against frame-by-frame poses | 0.01 mm | 0.0 mm |
| The same Courier rewound before its first launch or hit, or retried with a different launch on the same tick, against a fresh Courier | 0.01 mm | 0.0 mm |
| Extraction one tick after a launch: lens glow and size | steady | steady |
| Casts every 20 ticks through a run, pivot, dodge and death: socket error, slip, sink, closure | 1 mm, 2 cm, 6 mm, 1 cm | 0.0 mm, 0.0 cm, 0.0 mm, 0.0 cm |

The SDK player test (`tests/sdk/actor_player.gd`) still measures 0.22 cm slip and 0.40 cm sink on the creator skin. Creator skins receive the journal through their own `consume`. The combat layers above belong to the stock Courier.

## Live review

OBSERVED on 2026-12-19 in real Civic Seam play (uss-rules-003, standard, seed 20261212), at the game's own 45° camera, windowed at 1920x1080 from an isolated profile. Every accepted tick was presented, as in `_physics_process`. Frames cover idle, casting while running (rear shots over the right shoulder), reversals right after a launch (pivot while aiming), a double hit at ticks 46 and 49, and the death at tick 4423. The contact sheets are kept outside the repository.

## Open

- At 1080p the Courier is about 70 px tall at the game camera. In stills, the cast reads through the arm silhouette and the lens flash more than through the twist.
- The death slump applies in one step on the terminal tick. The operation clock stops there, so a fall would need frame time, and that would break tick-only, seekable poses.
- A new launch re-aims on its own tick. Casts with different aims within 22 ticks switch without a blend. In the live run, launches came at least 24 ticks apart.
- Left-rear aims from about 100° to the seam at 137° fade the twist and arm out, because the emitter is on the right hand.
- When a Cable Car is in contact, its model overlaps the Courier and hides it at 45°. This is enemy presentation, outside this lane.
