# Density Combat Upgrade — Qualification Evidence

**Specification:** [specs/density-combat-upgrade.md](../specs/density-combat-upgrade.md)  
**Contract (v2 density ruleset):** [contracts/gameplay-v4-density.json](../contracts/gameplay-v4-density.json)  
**Baseline Contract (preserved unchanged):** [contracts/gameplay-v3.json](../contracts/gameplay-v3.json)  
**Issues:** `#39` (`[USS-DENSITY]`), `#40` (`DENSITY-1`), `#41` (`DENSITY-2`), `#42` (`DENSITY-3`), `#43` (`DENSITY-4`), `#44` (`DENSITY-5`)

---

## 1. Architecture & Ruleset Boundary

| Vertical Slice | Implementation | Authority Impact | Determinism / Replay |
|---|---|---|---|
| **DENSITY-1** (`#40`) | [horde_mesh.gd](../lab/encounter/horde_mesh.gd) — Spatial-chunked `MultiMeshInstance3D` batches (`MAX_PER_CHUNK=2048`, reusable `40,960`-float bulk buffer, zero-alloc float dirty detection, merged multi-elevation `custom_aabb`, `visible_instance_count`, zero physics) | Pure read-only presentation | Stubbing presentation produces bit-identical kernel digests (`tests/density/infra.gd`) |
| **DENSITY-2** (`#41`) | [vat.gd](../lab/encounter/vat.gd) + [vat.gdshader](../lab/encounter/vat.gdshader) — Deterministic offline procedural VAT baker (3 archetypes × 16 frames × 3 tracks, verified CW outward winding on all triangles) + bounded `texelFetch` `INSTANCE_CUSTOM` GPU playback/hit flash; zero `Skeleton3D`/`AnimationPlayer` | Pure read-only presentation | Deterministic `vat_digest` (`a346535d296f6df654549ca5cd6324f74d9e5142db544dd0011d26407fe29667`) |
| **DENSITY-3** (`#42`) | [projectile_mesh.gd](../lab/encounter/projectile_mesh.gd) (presentation) + [density.gd](../game/density.gd) / [director.gd](../game/director.gd) (`uss-rules-002`: single-owner Director caps/income ramp + `ring`/`spiral`/`wall` telegraphed volleys) + [spatial.gd](../lab/encounter/spatial.gd) / [overlay.gd](../lab/encounter/overlay.gd) / [large.gd](../lab/encounter/large.gd) audio, captions, ground lanes & 200% HUD warnings | Strictly gated on `rulesetVersion == "uss-rules-002"` (`uss-rules-001` untouched) | Integer LUT & segment sweep, zero new RNG, zero silent damage (`tests/density/patterns.gd`) |
| **DENSITY-4** (`#43`) | [density.gd](../game/density.gd) + [encounter.gd](../game/encounter.gd) + [receipt.gd](../lab/encounter/receipt.gd) + [playback.gd](../lab/encounter/playback.gd) — Phase-5 causal Exposure-tied evolutions (`evolutionBeam` collinear corridor, `evolutionEcho`, `decoyField`, `subgraphDisable` 1024-Q8 chain) + countermeasure synergies | Strictly gated on `rulesetVersion == "uss-rules-002"` (`uss-rules-001` receipts, Run History & Awards remain strictly isolated) | Receipt-recorded + cross-version replay isolation (`tests/density/evolutions.gd`) |
| **DENSITY-5** (`#44`) | [spectacle.gd](../lab/encounter/spectacle.gd) + native RTX 5060 Ti benchmarks + full preset matrix (`tests/density/qualification.gd`, `tests/density/native_density_bench.gd`) | Pure read-only presentation; disabled under `reduced` / `high_contrast` | Zero authority mutation across all quality & accessibility toggles |

---

## 2. Native Hardware Measurements (OBSERVED)

- **Device:** Windows 11 x64, `NVIDIA GeForce RTX 5060 Ti` (16 GB), Godot `4.7.2.stable.official.ed1daf0bf` Forward+ Vulkan (`VSYNC_DISABLED`, `60` warmup frames, `240` measured frames per target, exclusive measurement window).
- **Benchmark Harness:** [tests/density/native_density_bench.gd](../tests/density/native_density_bench.gd) via locked Windows console engine and exported `CivicPulse.pck`.

| Target & Preset | Workload | Instances / Projectiles | Draw Calls | Primitives | p50 (ms) | p95 (ms) | p99 (ms) | p99.9 (ms) | max (ms) | A15 Budget (p95 / p99) | Windows RSS Start -> End | VRAM |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|---|
| **1440p High** (`2560×1421` viewport, `2526×1421` capture) | `static_1000` | 1,000 / 0 | 250 | 236,757 | 4.556 | **5.774** | **6.994** | 7.367 | 7.367 | <= 16.67 / <= 22.22 (**PASS**) | 872.47 MB -> 872.62 MB | 260.7 MB |
| **1440p High** (`2560×1421` viewport, `2526×1421` capture) | `vat_1000_proj_250` | 1,000 / 250 | 250 | 240,141 | 5.451 | **7.459** | **8.343** | 9.082 | 9.082 | <= 16.67 / <= 22.22 (**PASS**) | 873.21 MB -> 873.26 MB | 260.7 MB |
| **1080p Performance** (`1920×1080`) | `static_1000` | 1,000 / 0 | 208 | 74,613 | 4.323 | **5.821** | **6.564** | 7.449 | 7.449 | <= 8.33 / <= 12.50 (**PASS**) | 734.56 MB -> 734.69 MB | 139.1 MB |
| **1080p Performance** (`1920×1080`) | `vat_1000_proj_250` | 1,000 / 250 | 208 | 77,613 | 5.496 | **7.747** | **9.205** | 13.022 | 13.022 | <= 8.33 / <= 12.50 (**PASS**) | 735.18 MB -> 735.23 MB | 139.1 MB |

- **Visual Check:** Inspected native `2526×1421` capture (`density-1440p-high-v2.png`) on RTX 5060 Ti — all 3 VAT archetypes render solid shaded 3D exterior faces, 6 enamel kind tints, GPU hit-flashes, 250 projectiles, camera perimeter, enemy plates, Cache ring, and crisp 1440p HUD with zero courier occlusion and zero shader errors.
- **Zero Leaks & Flat Memory:** Both native Windows runs exited cleanly (`rc=0`, `0` ObjectDB leaks) with Windows RSS growth `<= 0.15 MB` across 240 measured frames.

---

## 3. Remaining Open Gates (Explicit)

- **30-minute density soak (`DENSITY-5` / A15):** 240-frame native RTX 5060 Ti qualification passed with flat RSS (`+0.05–0.15 MB`) and A15 headroom across both 1440p High and 1080p Performance; a dedicated 30-minute continuous native density soak remains open before promoting `uss-rules-002` to default shipping ruleset.
- **Run History / Awards Scope:** `uss-rules-002` (`--density`) is an explicit opt-in versioned ruleset; ranked `history.gd` and `awards.gd` intentionally enforce strict `uss-rules-001` validation until `uss-rules-002` is promoted.
- **Human & Release Gates:** Gate 1 visual approval, Gate 2 independent human comprehension/playtest study (`#33`), physical gamepad pass (`#28`), root `LICENSE` selection (`#31`), and `main` merge authorization remain owner-gated.
