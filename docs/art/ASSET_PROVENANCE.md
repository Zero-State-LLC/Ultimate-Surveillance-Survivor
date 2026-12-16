# Asset provenance

Records for assets added in the art direction pass, in the form required by the [asset policy](../asset-policy.md). No third-party asset, texture, model or paid service was used. No private SS-godot file is in this repository.

## uss-cast-courier-001 and uss-cast-hostiles-001

| Field | Value |
| --- | --- |
| Kind | glTF 2.0 binary models |
| Files | `lab/corridor/courier.glb`, `lab/corridor/hostiles.glb` |
| SHA-256 | In [cast-manifest.json](../../art/exports/cast-manifest.json), checked by CI |
| Creator | Zero State, authored as code in this repository with Claude |
| Upstream | None. Original work |
| Licence | Same terms as this repository |
| Recipe | `blender --background --factory-startup --python art/blender/build_cast.py -- --out <dir>` with Blender 5.3.0 |
| Source digests | The four recipe files, in the manifest under `recipes` |
| Derived outputs | Godot import cache, built from the committed `.import` settings |
| Modifications | None after export |
| Scope | Corridor lab |

Build facts, including clip lengths and the measured foot slip, are in [cast-report.json](../../art/exports/cast-report.json).

## uss-ref-concepts-001

| Field | Value |
| --- | --- |
| Kind | Reference images. Not shipped, not traced, not used as textures |
| Files | [sheet.jpg](../../art/references/concepts/sheet.jpg), a contact sheet of 24 images. The full-size images are not committed |
| Creator | Generated locally with ComfyUI 0.47.4 |
| Models | `z_image_turbo_bf16.safetensors`, `qwen_3_4b.safetensors`, `ae.safetensors`, as already installed on the workstation. Their licence terms were not reviewed in this pass |
| Recipe | [comfy_generate.py](../../tools/asset-production/comfy_generate.py) with [cast-concepts.json](../../art/comfy-workflows/cast-concepts.json) |
| Record | [manifest.json](../../art/references/concepts/manifest.json): prompts, seeds, sampler settings and a SHA-256 per image |
| Inputs | Text prompts written for this project. No image input |
| Paid services | None |

Decision needed from the owner: whether the concept sheet may stay in a public repository given the unreviewed model terms. It can be removed without affecting the game.
