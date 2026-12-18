# Asset provenance

Records for assets added in the art direction pass, in the form required by the [asset policy](../asset-policy.md). No third-party asset, texture, model or paid service was used. No private SS-godot file is in this repository.

## uss-cast-courier-001 and uss-cast-hostiles-001

| Field | Value |
| --- | --- |
| Kind | Source code. Meshes, skeleton and clips are generated when the lab loads |
| Files | `lab/corridor/parts.gd`, `lab/corridor/hostiles.gd`, `lab/corridor/courier.gd` |
| SHA-256 | Stamped per run in the corridor receipt, with every other project file |
| Creator | Zero State, authored as code in this repository with Claude |
| Upstream | None. Original work |
| Licence | Same terms as this repository |
| Recipe | None beyond the engine. No model, texture or media file exists for the cast |
| Derived outputs | None stored |
| Scope | Corridor lab |

The cast was first authored as Blender Python and exported to two glTF binaries. The repository audit forbids model files under `lab/`, so the recipes were ported line for line to GDScript and the binaries and Blender scripts were removed. They remain in history at commit `1bec6a8`. Triangle counts are identical before and after the port.

## uss-ref-concepts-001 (quarantined)

Reference images generated locally with ComfyUI 0.47.4 from text prompts, used to guide proportion and motif. They are **not in this repository**. The licence terms of the generating models (`z_image_turbo_bf16.safetensors`, `qwen_3_4b.safetensors`, `ae.safetensors`) have not been reviewed, so under the [asset policy](../asset-policy.md) the images stay quarantined on the workstation until the terms, permitted distribution and an approval are recorded.

What is kept here is text only: the [generation script](../../tools/asset-production/comfy_generate.py), the [prompt batch](../../art/comfy-workflows/cast-concepts.json) and the [manifest](../../art/references/concepts/manifest.json) of prompts, seeds, sampler settings and a SHA-256 per image. No image input and no paid service was used. No generated pixel or geometry is in the game.

## uss-ref-benchmarks-001 (visual benchmark handoff)

| Field | Value |
| --- | --- |
| Kind | Visual benchmark reference plates & Art Bible (non-runtime) |
| Files | `art/references/benchmarks/*.jpg` (11 plates), `art/references/benchmarks/manifest.json`, `art/references/benchmarks/README.md`, `docs/art/BENCHMARK_ART_BIBLE.md` |
| SHA-256 | Recorded per plate in [`art/references/benchmarks/manifest.json`](../../art/references/benchmarks/manifest.json) |
| Creator | Zero State, generated on 2026-12-18 with Nano Banana at explicit owner request for visual direction handoff |
| Upstream | Original visual benchmark synthesis for Ultimate Surveillance Survivor; no private SS source files or third-party assets are included in this repository |
| Scope | Art direction, look-dev, and visual QA reference targets only. No generated pixel, texture, or mesh from this pack is shipped in `game/` or any exported `.pck` |
| Approval | Owner-requested handoff upload (`uss-civic-seam-3d-benchmark-001`) |
