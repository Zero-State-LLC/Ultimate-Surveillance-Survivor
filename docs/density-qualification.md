# Density Combat Upgrade — Qualification Evidence

**Specification:** [specs/density-combat-upgrade.md](../specs/density-combat-upgrade.md)  
**Contract (v2 density ruleset):** [contracts/gameplay-v4-density.json](../contracts/gameplay-v4-density.json)  
**Baseline Contract (preserved unchanged):** [contracts/gameplay-v3.json](../contracts/gameplay-v3.json)  
**Issues:** `#39` (`[USS-DENSITY]`), `#40` (`DENSITY-1`), `#41` (`DENSITY-2`), `#42` (`DENSITY-3`), `#43` (`DENSITY-4`), `#44` (`DENSITY-5`)

---

## 1. Architecture & Ruleset Boundary

| Vertical Slice | Implementation | Authority Impact | Determinism / Replay |
|---|---|---|---|
| **DENSITY-1** (`#40`) | [horde_mesh.gd](../lab/encounter/horde_mesh.gd) — Single-pass spatial-chunked `MultiMeshInstance3D` batches (`MAX_PER_CHUNK=2048`, reusable `40,960`-float bulk buffer, zero-alloc float dirty detection, chunk locality caching, merged multi-elevation `custom_aabb`, viewport-proximity shadow culling, zero physics) | Pure read-only presentation | Stubbing presentation produces bit-identical kernel digests (`tests/density/infra.gd`) |
| **DENSITY-2** (`#41`) | [vat.gd](../lab/encounter/vat.gd) + [vat.gdshader](../lab/encounter/vat.gdshader) — Deterministic offline procedural VAT baker for all **6 distinct Civic Seam silhouettes** aligned with [CHARACTER_DESIGN_BIBLE.md](art/CHARACTER_DESIGN_BIBLE.md) (`victorianVendor` walking kiosk with striped awning & mine drawer, `interceptorDrone` municipal twin-rotor drone with sunshield, `fogAnalyticsCloud` overcast 6-pod vapour cluster with brass gimbal ring, `relayWarden` heavy civic barricade enforcer, `autonomousInformant` screen-headed pursuer with whip antenna, `sutroSignalWitch` cloaked caster with red-and-white Sutro lattice spire; 16 frames × 3 tracks, verified CW outward winding on all triangles, zero off-palette violet/magenta hulls, matte + cool-rim + warm-flash shader preserving `ENEMY_PIXEL` stencil mask, GPU `vat_time` uniform for zero-upload stationary playback) | Pure read-only presentation | Deterministic `vat_digest` (`2ca329544095a5a183fd7067842f2301428015241d30a9c72c8b0d3a5bad89c0`) |
| **DENSITY-3** (`#42`) | [projectile_mesh.gd](../lab/encounter/projectile_mesh.gd) (inlined zero-alloc MultiMesh 8-tri directional dart bolts in Surveillance Cyan / Gold / Detection Red) + [density.gd](../game/density.gd) / [director.gd](../game/director.gd) (`uss-rules-002`: single-owner Director caps/income ramp + `ring`/`spiral`/`wall` telegraphed volleys) + [spatial.gd](../lab/encounter/spatial.gd) / [overlay.gd](../lab/encounter/overlay.gd) / [large.gd](../lab/encounter/large.gd) audio, captions, ground lanes & 200% HUD warnings | Strictly gated on `rulesetVersion == "uss-rules-002"` (`uss-rules-001` & frozen `movement.gd` / `CivicRelay` untouched) | Integer LUT & segment sweep, zero new RNG, zero silent damage (`tests/density/patterns.gd`) |
| **DENSITY-4** (`#43`) | [density.gd](../game/density.gd) + [encounter.gd](../game/encounter.gd) + [receipt.gd](../lab/encounter/receipt.gd) + [playback.gd](../lab/encounter/playback.gd) — Phase-5 causal Exposure-tied evolutions (`evolutionBeam` collinear corridor, `evolutionEcho`, `decoyField`, `subgraphDisable` 1024-Q8 chain) + countermeasure synergies | Strictly gated on `rulesetVersion == "uss-rules-002"` (`uss-rules-001` receipts, Run History & Awards remain strictly isolated) | Receipt-recorded + cross-version replay isolation (`tests/density/evolutions.gd`) |
| **DENSITY-5** (`#44`) | [spectacle.gd](../lab/encounter/spectacle.gd) (Civic Seam rationed Cyan/Amber/Red signal sparks + subtle wet-asphalt lamp reflections, disabled under `reduced`/`high_contrast`) + native RTX 5060 Ti benchmarks + full preset matrix (`tests/density/qualification.gd`, `tests/density/native_density_bench.gd`) | Pure read-only presentation; disabled under `reduced` / `high_contrast` | Zero authority mutation across all quality & accessibility toggles |

---

## 2. Native Hardware Measurements (OBSERVED)

- **Device:** Windows 11 Pro (build 26300), `AMD RYZEN AI MAX+ 395`, `63.6 GB` RAM, `NVIDIA GeForce RTX 5060 Ti` (16 GB, driver `621.24`), Godot `4.7.2.stable.official.ed1daf0bf` Forward+ Vulkan (`VSYNC_DISABLED`).
- **Benchmark Harness:** [tests/density/native_density_bench.gd](../tests/density/native_density_bench.gd) via locked Windows console engine and exported `CivicPulse.pck`, with all 1,000 horde units grounded strictly on walkable `recipe.surfaces` outside `recipe.solids` (`>= 2.19 m` spacing, `4.5 m` courier clearance).
- **Packaged Executable Launch Check:** Native Windows 11 `CivicPulse.exe --operations --density --high --quit-after 90` exited `0` with `0` errors and `0` ObjectDB leaks.

| Target & Preset | Workload (6 Faithful VAT Silhouettes, Street-Grounded) | Instances / Projectiles | Draw Calls | Primitives | CPU Horde (ms) | p50 (ms) | p95 (ms) | p99 (ms) | max (ms) | A15 Budget (p95 / p99) | Windows RSS Start -> End | VRAM |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|---|
| **1440p High** (prior 6-model baseline, `2560×1421` viewport, focused, 4s warmup + 120f) | `static_1000` | 1,000 / 0 | 298 | 359,101 | 1.733 | 3.591 | **5.532** | **7.958** | 8.010 | <= 16.67 / <= 22.22 (**PASS**) | 813.51 MB -> 813.92 MB | 276.3 MB |
| **1440p High** (prior 6-model baseline, `2560×1421` viewport, focused, 4s warmup + 120f) | `vat_1000_proj_250` | 1,000 / 250 | 298 | 362,485 | 2.729 | 5.651 | **7.693** | **8.604** | 8.945 | <= 16.67 / <= 22.22 (**PASS**) | 813.92 MB -> 813.93 MB | 276.3 MB |
| **High Corner QA** (Civic Seam cast + dart bolts, `960×540` window, focused, 45f warmup + 180f) | `vat_1000_proj_250` | 1,000 / 250 | 298 | 1,494,569 | 1.663 | 3.549 | **5.002** | **6.342** | 7.616 | Engineering check (full 1440p 3× + 30-min soak pending exclusive window) | 814.17 MB -> 814.19 MB | 129.5 MB |

- **Visual QA (Direct Inspection):** Inspected the 6-model Civic Seam lineup (`showcase-civic-seam-v2.png`), 1,000-unit street-grounded horde (`horde-1000-civic-seam-v2.png`), and live `uss-rules-002` combat captures (`live_01..04`) on RTX 5060 Ti:
  - All 6 VAT archetypes match the Civic Seam art bible (`CHARACTER_DESIGN_BIBLE.md`) — striped-awning Victorian Vendor, twin-rotor brass/navy Interceptor Drone, overcast pale-grey 6-pod Fog Cloud (zero off-palette purple), twin-shield Relay Warden, clipboard-visor Autonomous Informant with whip antenna, and charcoal-cloaked Sutro Signal Witch with red-and-white Sutro Tower spire — paired with the charcoal-olive/ochre Courier, Surveillance Cyan ground ring, sleek Detection Red directional dart projectiles, and rationed Cyan/Amber/Red signal sparks.
- **Zero Leaks & Flat Memory:** Native Windows runs exited cleanly (`rc=0`, `0` ObjectDB leaks) with flat RSS (`+0.029 MB` across 180f `vat_1000_proj_250`) and `0` per-frame MultiMesh re-uploads for stationary animated VAT hordes.

---

## 3. Remaining Open Gates (Explicit)

- **Exclusive 3× Matched Runs (1440p High & 1080p Performance) + 30-Minute Native Density Soak (`DENSITY-5` / A15):** Harness supports `--warmup-seconds 60 --soak-seconds 1800` with zero-allocation histogram percentiles, 60s bucket logs, and focus tracking (`focused`); requires an undisturbed foreground Windows session (unfocused Windows EcoQoS throttles background windows ~2×). Keep `uss-rules-002` opt-in (`--density`) until the exclusive 3× + 30-min soak completes.
- **Run History / Awards Scope:** `uss-rules-002` (`--density`) is an explicit opt-in versioned ruleset; ranked `history.gd` and `awards.gd` intentionally enforce strict `uss-rules-001` validation until `uss-rules-002` is promoted.
- **Human & Release Gates:** Gate 1 visual approval, Gate 2 independent human comprehension/playtest study (`#33`), physical gamepad pass (`#28`), root `LICENSE` selection (`#31`), and `main` merge authorization remain owner-gated.
