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

## uss-ref-benchmarks-001 (quarantined)

| Field | Value |
| --- | --- |
| Kind | Visual benchmark reference plates (non-runtime) and text Art Bible |
| Files in this repository | Text only: [`manifest.json`](../../art/references/benchmarks/manifest.json) (SHA-256 per plate), [`README.md`](../../art/references/benchmarks/README.md), [`BENCHMARK_ART_BIBLE.md`](BENCHMARK_ART_BIBLE.md) |
| Image files | **Not in this repository.** Removed from the tree by the quarantine change after `efd9267`; workstation-only copies under `$USS_REFERENCE_PLATES` |
| Creator | Zero State, generated 2026-12-18 at explicit owner request for visual direction handoff |
| Generator | Recorded only as "Nano Banana". **NOT_COMPUTABLE:** exact model or service version, account terms and output licence. No record found in the repository, the Codex session records (2026-12-12 to 2026-12-18) or the Meshy image-task history |
| Licence | Unknown |
| Redistribution | Not established. Asset policy: unknown terms mean quarantine |
| Scope | Private art-direction and visual-QA reference. Never shipped in `game/`, `lab/` or any exported `.pck` |
| Approval | Owner requested the handoff. No rights decision is recorded |
| Enforcement | [`art/media-register.json`](../../art/media-register.json) lists the 12 digests as quarantined; `scripts/audit_package.py --repo` fails if any of them reappears under any path |

History: PR `#53` (`efd9267`) published the plates to public `main`; Codex review on `bfd9c1d` raised this as P1 before merge and the finding was not resolved. The binaries remain in public Git history. Removing them from history requires rewriting `main` and a force push, which is an owner decision.

To release the plates, the owner records the generator version, the applicable terms URL and a redistribution approval, then a reviewed change moves the digests from `quarantined` to `entries` in the media register.
