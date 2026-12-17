# Art direction pass: state and handoff

Branch `integration/ultimate` (corridor pass merged via PR #46; `lab/encounter` cast & signal-spectacle port on `feat/encounter-civic-seam-cast`). Last updated 2026-12-17.

## Done and verified in the game

- Corridor lab re-lit and re-graded to overcast. [Lighting bible](LIGHTING_BIBLE.md).
- Courier rebuilt with a skeleton and seven clips, driven by simulation ticks. [Animation standard](ANIMATION_STANDARD.md).
- Seven opponents and two props rebuilt, each with its own procedural motion. [Character bible](CHARACTER_DESIGN_BIBLE.md).
- Cast ported from Blender exports to runtime GDScript, so the repository holds no model files. Asset test in the corridor verifier, exposure band check, close-up review recorder.
- Full corridor verification passes on source and packaged build. [Visual QA](VISUAL_QA.md), [performance](PERFORMANCE_REPORT.md).
- `lab/encounter` (`CivicPulse`) cast, matte/cool-rim VAT shader, courier palette, boss/correlator finishes, directional dart projectiles, evening practical lamps, and `spectacle.gd` aligned with the Civic Seam palette and signal hierarchy (preserving dusk-to-night continuity, `ENEMY_PIXEL` stencil mask, and 1,000-unit VAT throughput).

## Not done

Listed under "Known limitations" in [visual QA](VISUAL_QA.md). The largest are: `lab/districts` standalone moods, frozen `lab/relay`, and title shell lighting remain unchanged; opponent secondary surface detail; courier stop settle and cloth; and no human playtest.

## Decisions waiting for the owner

1. Whether the corrected overcast grade is the intended mood, judged at the controls.
2. Whether to review the generating models' terms so the quarantined concept images can be admitted. [Provenance](ASSET_PROVENANCE.md).
3. Whether to refresh the committed U-02 evidence in `docs/evidence/u02`, which still shows the earlier look and a 15-file manifest. It was left untouched as a historical receipt.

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
