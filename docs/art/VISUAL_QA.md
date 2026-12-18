# Visual QA

State of the corridor lab after the art direction pass. Everything here was checked in the running game, not in isolated renders.

## Evidence

| What | File |
| --- | --- |
| Before and after, gameplay camera | [approach](evidence/before-after-approach.jpg), [pre-hit](evidence/before-after-pre-hit.jpg), [frame](evidence/before-after-frame.jpg), [clear](evidence/before-after-clear.jpg) |
| High preset frame | [high-pre-hit.jpg](evidence/high-pre-hit.jpg) |
| Courier, close camera, every second tick | [sheet](evidence/courier-run-closeup.jpg), [video at 60 fps](evidence/courier-closeup.mp4) |
| Opponents, close camera | [cloud, correlator, witch](evidence/enemies-a.jpg), [vendor, daemon, moderate](evidence/enemies-b.jpg) |
| Eight seconds of play, gameplay camera | [motion-follow.mp4](evidence/motion-follow.mp4) |
| Exposure metrics | [baseline](evidence/metrics-baseline.json), [high](evidence/metrics-high.json), [performance](evidence/metrics-performance.json) |

## Checks run

| Check | Result |
| --- | --- |
| `scripts/verify_corridor.py --capture`: presenters, controls, warnings and three replays on source and packaged build, both capture presets | Pass |
| `tests/corridor/assets.gd`: budgets, part names, clips, planted-foot slip | Pass |
| `tools/visual-regression/check_bands.py` on High and Performance captures | Pass. The pre-change capture fails it, as intended |
| `python -m unittest discover -s tests`, `scripts/validate_plan.py` | Pass |
| Replay digest, events and outcome unchanged | Pass. Presentation does not touch the kernel |

## Independent review

A separate reviewer compared the first rebuild with the original game's screenshots. Findings and what was done:

| Finding | Action |
| --- | --- |
| Too dark and too blue, a night scene. The original is overcast mid-grey | Re-graded. Mean luma 0.20 to 0.25 became 0.33 to 0.37 |
| Lamp pools and lit windows dominate | Lamp energy cut by two thirds, window emission halved |
| Player and dark opponents sink into the ground | Lighter coat, lighter ground, rim light kept |
| Magenta daemon and cyan boss orb are off-palette | Changed to red |
| Full white hit flash erases the silhouette | Now a warm rim flash with a light tint |
| Right arm locks straight | The firing flick was the cause. It now keeps the elbow bent |
| Opponents still blocky next to the concepts | Open. See below |
| Stop has no settle | Open. See below |

The second grade was not sent back to the reviewer.

## Known limitations

- **Small on screen.** At the gameplay camera a figure is about 70 pixels tall at 1080p. Fine detail on opponents does not survive, and the fog cloud and daemon rely on their rings and health bars to be found quickly.
- **Opponent detail.** Corridor lab retains one level of form; `CivicPulse` (`lab/encounter/`) now adds framed individual tram windows + cow-catcher ram on `cableCarCorrelator` and secondary VAT surface detail (vendor counter goods, hanging awning valance & shutters, cloud ventral vapour nozzles, warden framed shield viewports & capacitor ribs, drone fins, informant snout).
- **Courier.** Corridor lab uses rigid skinning with 0.12 s stop blend and no turn-in-place steps; `CivicPulse` (`lab/encounter/runner.gd`) now adds hinged lower coat-tail panels and a deterministic 12-tick damped stop-settle (zero foot slip, suppressed in reduced motion).
- **Hit reaction.** The upper-body flinch plays, but was not isolated in a close-up capture.
- **Other scenes.** `lab/encounter/atmosphere.gd` now ships Civic Seam calibrated district moods for `CivicPulse` (zero hot-pink neon lamps, restrained exposure/glow) while keeping frozen `lab/districts/atmosphere.gd` and `lab/relay` bit-identical to the historical `CivicRelay` receipt; the standalone title shell keeps its earlier lighting.
- **No human playtest.** All judgement so far is from captures. Feel at the controls has not been reviewed by a person.
- **No weather.** Rain and wind-driven motion are not implemented.
