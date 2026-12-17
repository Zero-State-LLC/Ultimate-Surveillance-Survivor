# Animation standard

The simulation runs at 60 ticks per second and alone decides position, facing and state. Animation reads snapshots and never writes to them. All timing derives from the tick count, so a replay animates identically at any frame rate.

## Courier

Clips are keyed at 60 frames per second when the lab loads, by the pose functions in [courier.gd](../../lab/corridor/courier.gd), and blended by an `AnimationTree` in [cast.gd](../../lab/corridor/cast.gd) that is advanced manually by elapsed ticks.

| Clip | Length | Loop | Trigger |
| --- | --- | --- | --- |
| idle | 3.0 s | yes | not moving |
| run | 0.5 s | yes | moving. Playback rate is measured speed divided by 4.5 m/s, clamped to 0.5 to 1.5 |
| dodge | 0.2 s | no | scrubbed by the kernel's dodge counter, 12 ticks |
| hurt | 0.3 s | no | health dropped. Upper body only |
| fire | 0.25 s | no | a shot left. Arms only |
| defeat | 1.1 s | no | run failed |
| complete | 1.0 s | no | run succeeded |

Requirements, each checked on the baked clip or in the close-up capture:

- **No foot slide.** The run covers 2.25 m per cycle at 4.5 m/s. While a foot is planted its ball moves backwards at ground speed. The build checks planted-foot slip against the 2 cm budget in [asset budgets](ASSET_BUDGETS.md); the current measured worst slip is 1.1 cm.
- **Contact, down, push-off, flight.** Stance is 36 percent of the cycle, so the run has a flight phase.
- **Opposition.** Arms swing against the legs. The chest counter-rotates against the hips.
- **Narrow stance, one knee pad, sturdy legs**, as the owner asked of the original.
- **Turning.** The kernel can reverse facing in one tick. The figure turns at a rate of 18 per second and leans into the turn.
- **Blends.** Idle to run and back over about 0.12 s. No pose pops.

## Opponents

Opponents are rigid part hierarchies animated procedurally in [motion.gd](../../lab/corridor/motion.gd) from kernel state. Every one has a spawn grow-in, a hit flash and a 0.34 s power-down.

| Kind | Movement signature | Telegraph | Attack and recovery |
| --- | --- | --- | --- |
| Informant | Quick scuttle, legs stride on distance, antenna whips behind | Head scans while idle | n/a, contact damage |
| Fog cloud | Hover and slow ring spin | Pods draw in | Pods burst outwards with the pulse |
| Correlator | Heavy walk | Rears back, bell swings | Rams nose-down, sags on recovery |
| Signal witch | Glide, no steps | Mast leans to the target, dish turns | Mast snaps upright |
| Vendor | Waddle | Drawer slides out | Awning flaps as the mine drops |
| Search daemon | Tread rumble, ring orbit | Ring extends and speeds up | Crown stamps on the dash, ring retracts |
| Moderate | Slow advance, pylons orbit | Scales tip by policy phase | Pylons widen on phase change |

## Review procedure

[closeup.gd](../../tools/visual-regression/closeup.gd) replays the pinned tape through the real presenters with a near camera and writes one image per tick. Use it on the courier and on each opponent kind after any change to clips, rig or motion code. Results from this pass are in [visual QA](VISUAL_QA.md).
