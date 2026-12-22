# Art direction pass: state and handoff

> This page records the state on 2026-12-17. Civic Seam R3 to R6 have since changed the city, cast, bosses and HUD on `main`. See the [R6 handoff](../agents/civic-r6-handoff.md), [R3 cast](R3_CAST.md) and [boss tells](BOSS_PROJECTION.md).

Branch `integration/ultimate` (`6c29c92`: corridor pass merged via PR `#46`, `lab/encounter` Civic Seam cast & signal-spectacle port merged via PR `#47`, synced to `main` via PR `#37` at `563d554`, and A15/commercial-license update merged via PR `#48`). Last updated 2026-12-17.

## Done and verified in the game

- Corridor lab re-lit and re-graded to overcast. [Lighting bible](LIGHTING_BIBLE.md).
- Courier rebuilt with a skeleton and seven clips, driven by simulation ticks. [Animation standard](ANIMATION_STANDARD.md).
- Seven opponents and two props rebuilt, each with its own procedural motion. [Character bible](CHARACTER_DESIGN_BIBLE.md).
- Cast ported from Blender exports to runtime GDScript, so the repository holds no model files. Asset test in the corridor verifier, exposure band check, close-up review recorder.
- Full corridor verification passes on source and packaged build. [Visual QA](VISUAL_QA.md), [performance](PERFORMANCE_REPORT.md).
- `lab/encounter` (`CivicPulse`) cast, matte/cool-rim VAT shader, courier palette + hinged coat tails + tick-driven stop-settle, Correlator framed tram windows & ram, VAT secondary surface detail (vendor counter goods/valance/shutters, cloud nozzles, warden shield viewports, drone fins, informant snout), `lab/encounter/atmosphere.gd` Civic Seam calibrated district moods (preserving frozen `lab/districts/atmosphere.gd` for `CivicRelay`), evening practical lamps, and `spectacle.gd` aligned with the Civic Seam palette and signal hierarchy (preserving dusk-to-night continuity, `ENEMY_PIXEL` stencil mask, and 1,000-unit VAT throughput).

## Not done

Listed under "Known limitations" in [visual QA](VISUAL_QA.md). The largest remaining items are: title shell standalone lighting, corridor skeleton coat cloth simulation & turn-in-place steps, and genuine independent human playtests.

## Owner decisions recorded (2026-12-17)

1. **Quarantined concept sheet ([Provenance](ASSET_PROVENANCE.md)):** Keep quarantined outside the public repository (text manifest & SHA-256 only; zero upstream model-license risk).
2. **Historical `docs/evidence/u02`:** Keep untouched as the historical U-02 receipt.
3. **Controls & mood at the controls:** Pending hands-on owner feel check and independent Gate 1 / Gate 2 human playtests on the Civic Seam build.

## How to reproduce

Paths are placeholders. The oracle PCK, tape and engine cache are the private pinned inputs described in [the corridor guide](../u02-run.md).

```
godot --headless --path lab/corridor --script <abs>/tests/corridor/assets.gd
python -B -X utf8 scripts/verify_corridor.py --engine <cache> --oracle <oracle.pck> --tape <tape.json> --out <fresh dir> --capture
godot --headless --script <abs>/tools/visual-regression/measure.gd -- <fresh dir>/high
python -B tools/visual-regression/check_bands.py <fresh dir>/high
godot --path lab/corridor --audio-driver Dummy --script <abs>/tools/visual-regression/closeup.gd -- <oracle.pck> <tape.json> <fresh dir> 96 60 courier 0.28
```

To change a character, edit its builder in `lab/corridor`, run the asset test, then review it in the game with the close-up recorder.

## Working notes

- The Blender recipes were retired after the port to avoid two sources of truth. They are in history at `1bec6a8`.
- ComfyUI was used for reference images only. Meshy was not used.
- GDScript: values read from untyped dictionaries need explicit types in `motion.gd`.
