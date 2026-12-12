# Architecture and implementation plan

## Baseline and migration

Primary reference: SS-godot Signal & Noise 2.0 pinned in docs/source-audit.md. Establish a minimal local copy/oracle with license and access respected, build it in an isolated checkout and run source/export fixtures. Freeze comparison tapes and trace semantic changes. Preserve public seam `reset/step/snapshot/digest` and the existing shell/archive behavior. The new repository owns Ultimate runtime, specs, fixtures and tools together. No dependency on private neighboring checkout at shipped runtime. New 3D presentation first consumes legacy snapshots through an adapter; the new ruleset is versioned separately. Once new authority passes tests, retire transitional presentation adapter from shipping build; keep the oracle as a test-only external reference/fixture.

## Modules (one composition root)

| Module | Deep responsibility | Public seam |
|---|---|---|
| Domain kernel | All authoritative gameplay, state, ordering, RNG, outcomes | reset, step, snapshot, digest, forecast, receipt |
| World compiler | Authored/seeded recipe validation, mesh and collision manifests | compile, validate, recipe digest |
| Content registry | Versioned typed weapons, statuses, encounters, objectives, tuning | load validated profile |
| Application shell | Input mapping, mode transitions, fixed tick orchestration | start, pause, resume, choose, retry, abandon |
| Archive/replay | Atomic saves, receipts, deterministic verification, ghosts | load, commit, verify, playback |
| Presentation 3D | World chunks, actors, animation, UI, VFX, spatial audio from facts | present, reset, quality |
| Platform/build | Toolchain, native adapter, package, device feature gates | export, verify, manifest |
| Evidence harness | Golden replays, performance captures, art manifests and audits | run named scenario, emit raw evidence |

Do not implement speculative ECS or service registry. Use stable data-oriented arrays where profiling warrants, spatial partitioning and fixed-tick batches. Use parallel computation only when output order deterministic. Avoid global mutable state and per-node gameplay updates for mass populations. Authoritative collision and route queries use shared geometry and integer/fixed-point semantics, not Godot physics callbacks. Cosmetic rigidbodies allowed outside authority.

## 3D presentation and performance

Desktop Forward+ is the preferred candidate; pin actual engine version/toolchain after local verification against SS-godot's recorded 4.7.2. Evaluate Mobile renderer and Compatibility separately; shader features differ. No renderer switch without a captured comparison and fallback. Use Godot MeshInstance3D, MultiMesh for repeated opaque props per chunk/material, baked occluders for static geometry, visibility ranges/HLOD, imported mesh LOD, impostors, shadow/light budgets, GPU particles and restrained transparency. Use baked/static GI or SDFGI only if profiling supports it; choose scalable dynamic lighting, not one feature checklist. Godot docs describe MultiMesh all-or-nothing culling per batch; partition by chunk. Maintain actor skeleton/LOD and animation update budgets. Keep tactile static cue fallback for low quality. No second live wgpu render pipeline. Compute shader experiments through RenderingDevice on supported backends; no assumed Mobile/Compatibility compute support. Never use asynchronous GPU state as authoritative input.

## Earth Online transfer

Investigate `eo-kit`, `eo-street`, `eo-streetscape`, `eo-data`, `eo-props` as offline generation or asset cooker candidates; `eo-look`, `eo-sky`, `eo-water` as algorithms/reference where relevant; `eo-sim` and `eo-agents` as possible ideas for bounded crowds and asset processing, not replace our combat kernel. `eo-render` research only for culling/LOD, material batching and streaming; do not embed it. Prefer importable GLB meshes, compact recipe metadata, versioned collision and source manifests. A native dependency must have pinned source/license and measurable advantage over a simpler local implementation. Inspect actual crate dependency graph, public APIs, platform features and vendored patches before admission. Keep Earth Online source and SS-godot source read-only in separate checkouts.

## World production

Author the seven-region topology and hero corridor before widening. Use a fictionalized city inspired by SF urban morphology; actual geographic data optional, separately licensed. Street widths, corners, curbs, building footprints and facades are generated from validated recipes plus hand-authored landmark kit; deterministic generation uses separate RNG stream from combat. Offline cook geometry, textures and LODs; use reusable materials and mesh budgets. Chunk streaming has bounded prefetch/unload radii, main-thread installation, no authority unload for live entities. Freeze geometry affecting a run in WorldRecipe; runtime procedural cosmetics cannot change sightlines. Test chunk-edge seams, memory growth, streaming hitches and view-specific occlusion. Prefer modest playable size with visual depth rather than full-city map replication.

## Engineering sequence

1. Verify baseline/build, source and toolchain pins; investigate Earth Online reuse and license; measure reference.
2. Establish repository build/test seams and legacy oracle; one playable hero corridor adapter with truthful camera/cover/projectile cues; compare renderer and profile before choosing native architecture.
3. Introduce new versioned world recipe and all gameplay upgrades in small vertical slices, with headless and exported tests; maintain integrated playable builds.
4. Expand to seven districts only after corridor gates; complete modes, art, sound, progression, shell, archives and replay.
5. Stress and optimize representative peak scenes; independent review, device/control and playtest evidence; package privately, verify clean install/rollback. Mobile feasibility may proceed in parallel but never block qualified desktop candidate.

## Sources

See docs/source-audit.md, [Godot optimization](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html), [MultiMesh](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html), [HLOD](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html), [Godot Rust](https://github.com/godot-rust/gdext). These are references, not local benchmark results.
