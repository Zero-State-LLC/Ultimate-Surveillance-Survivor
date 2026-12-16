# Asset inventory

Presentation assets used by the corridor lab after this pass.

| Asset | Kind | Source | Runtime file | Status |
| --- | --- | --- | --- | --- |
| Courier | Skinned mesh, 17 bones, 7 clips | [courier.py](../../art/blender/courier.py) | `lab/corridor/courier.glb` | Rebuilt |
| Seven opponents | Rigid part hierarchies | [hostiles.py](../../art/blender/hostiles.py) | `lab/corridor/hostiles.glb` | Rebuilt |
| Camera head, signal mast | Props | [hostiles.py](../../art/blender/hostiles.py) | `lab/corridor/hostiles.glb` | Rebuilt |
| Opponent motion | Procedural animation | n/a | [motion.gd](../../lab/corridor/motion.gd) | New |
| Cast shader and loader | Shader, loader | n/a | [models.gd](../../lab/corridor/models.gd) | Rewritten |
| Street, buildings, lamps, water | Procedural geometry and shaders | n/a | [street.gd](../../lab/corridor/street.gd) | Re-lit and re-graded. Geometry unchanged |
| Cues, rings, vision fields | Procedural decals | n/a | [cast.gd](../../lab/corridor/cast.gd) | Vision field fill made fainter |
| HUD | Procedural UI | n/a | `lab/corridor/overlay.gd` | Unchanged |
| Concept images | Reference only, quarantined outside the repository | ComfyUI | none | See [provenance](ASSET_PROVENANCE.md) |

Not touched: `lab/districts`, `lab/relay`, `game` (title shell), audio.
