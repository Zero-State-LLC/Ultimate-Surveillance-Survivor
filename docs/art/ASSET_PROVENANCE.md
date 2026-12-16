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

## uss-ref-concepts-001 (quarantined)

Reference images generated locally with ComfyUI 0.47.4 from text prompts, used to guide proportion and motif. They are **not in this repository**. The licence terms of the generating models (`z_image_turbo_bf16.safetensors`, `qwen_3_4b.safetensors`, `ae.safetensors`) have not been reviewed, so under the [asset policy](../asset-policy.md) the images stay quarantined on the workstation until the terms, permitted distribution and an approval are recorded.

What is kept here is text only: the [generation script](../../tools/asset-production/comfy_generate.py), the [prompt batch](../../art/comfy-workflows/cast-concepts.json) and the [manifest](../../art/references/concepts/manifest.json) of prompts, seeds, sampler settings and a SHA-256 per image. No image input and no paid service was used. No generated pixel or geometry is in the game.
