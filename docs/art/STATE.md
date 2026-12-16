# Art direction pass: state and handoff

Branch `feature/art-direction-restoration`, cut from `integration/ultimate`. Last updated 2026-12-16.

## Done and verified in the game

- Corridor lab re-lit and re-graded to overcast. [Lighting bible](LIGHTING_BIBLE.md).
- Courier rebuilt with a skeleton and seven clips, driven by simulation ticks. [Animation standard](ANIMATION_STANDARD.md).
- Seven opponents and two props rebuilt, each with its own procedural motion. [Character bible](CHARACTER_DESIGN_BIBLE.md).
- Asset validation in CI, exposure band check, close-up review recorder.
- Full corridor verification passes on source and packaged build. [Visual QA](VISUAL_QA.md), [performance](PERFORMANCE_REPORT.md).

## Not done

Listed under "Known limitations" in [visual QA](VISUAL_QA.md). The largest are: other scenes untouched, opponent surface detail, courier stop settle and cloth, and no human playtest.

## Decisions waiting for the owner

1. Whether the corrected overcast grade is the intended mood, judged at the controls.
2. Whether to review the generating models' terms so the quarantined concept images can be admitted. [Provenance](ASSET_PROVENANCE.md).
3. Whether to refresh the committed U-02 evidence in `docs/evidence/u02`, which still shows the earlier look and a 15-file manifest. It was left untouched as a historical receipt.

## How to reproduce

Paths are placeholders. The oracle PCK, tape and engine cache are the private pinned inputs described in [the corridor guide](../u02-run.md).

```
blender --background --factory-startup --python art/blender/build_cast.py -- --out <dir>
python -B tools/asset-validation/validate_cast.py
python -B -X utf8 scripts/verify_corridor.py --engine <cache> --oracle <oracle.pck> --tape <tape.json> --out <fresh dir> --capture
godot --headless --script <abs>/tools/visual-regression/measure.gd -- <fresh dir>/high
python -B tools/visual-regression/check_bands.py <fresh dir>/high
godot --path lab/corridor --audio-driver Dummy --script <abs>/tools/visual-regression/closeup.gd -- <oracle.pck> <tape.json> <fresh dir> 96 60 courier 0.28
```

After rebuilding the cast, copy the two GLBs into `lab/corridor`, review them in the game, then run `validate_cast.py --stamp`.

## Working notes

- Blender builds are headless and deterministic from the four recipe files. No `.blend` file is kept.
- ComfyUI was used for reference images only. Meshy was not used.
- GDScript: values read from untyped dictionaries need explicit types in `motion.gd`.
