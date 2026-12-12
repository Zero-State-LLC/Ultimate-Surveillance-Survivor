# U-03 • Compiling the Civic Seam

[Issue 12](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/12) · A04, A12, A16, A18 · [Candidate 001](../contracts/candidate-001.md) · private engineering only

The [compiler](../game/world_recipe.gd) runs in isolation. The title scene has no dependency on it. Gate 1, runtime traversal, rendering, device tests, human review and rights clearance remain open. This first binding retains the 001 identities and leaves legacy fixtures untouched. The existing spec and delegated decisions supplied the public seams for test-first work. No interview or human approval is implied.

## Record contract

Preload `res://world_recipe.gd`. Pass `compile(request)` the six materialized strings defined by candidate 001. Use the pinned [source and content digests](../game/world_source.gd). The shell supplies the resolved seed even in Daily. Only the world RNG is consumed, in district order, one bounded column and one spawn draw per district. Compilation performs one attempt. Validation returns newly compiled trusted values so further changes to caller-owned input cannot alter the admitted recipe. Keep the returned dictionary immutable. Before reset, call `validate(recipe)` and check the result against the run identity and trusted compilation. Validation bounds each input against the closed schema, checks geometry, then rejects any substitution even if physically valid. These functions receive typed values. A future archive reader must reject duplicate fields and lossy numeric tokens before materialization.

The [first case](../tests/world/evidence/world.csv) pins Quick seed 0. Each row hashes the complete canonical UTF-8 object and separately its solids array. The digest stays outside the object. All ID references use unsigned decimal strings. Numeric intervals below are inclusive.

| Collection | Registration |
|---|---|
| districts, sectors, surfaces | IDs 1–7, 11–17, 21–27. Each named district has one sector and flat 48 m square pad. XYZ is the hub at ground height. XZ bounds use signed Q8. |
| links | IDs 31–37. Bidirectional 4 m strips between facing pad edges. Linearly interpolate height from ordered XYZ endpoints a and b. Maximum slope 1 in 4. Travel requires the gate token. |
| solids | IDs 41–63. XYZ lower and upper bounds. Mask 7 blocks motion, projectiles and sight together. Empty until means permanent. Both gates initially solid, removed on their respective boss events. |
| sockets, edges | IDs 71–91. Two grounded Camera positions with mount references and one Relay per sector. Directed endpoint pairs in numeric order. |
| spawns, slots | IDs 101–107 and 111–123. Grounded points with kind and surface. Every arrival reserves advance warning. Slot requirements are conjunctive. The disrupt slot names its Relay. Exits reserve radius and holdTicks. |
| chunks | Sorted X then Z. Identity rotation and scale at Q8 origin. Half-open 128 m cells index every intersecting surface, link and solid. Deduplicate by ID across cells. |

The [geometry checks](../game/world_geometry.gd) prove a 1 m half-width square can follow hub and right-angle approach paths. Quick crosses directly to Civic Plaza. Standard and Daily pass Transit Cut and Service Seam. Cache, pulse and Relay disruption lead to Daemon, then Court and Moderate, then Phoenix Steps with optional tasks unavailable. Restore and token separately unlock Service Gate and Transit exit after Moderate. In Quick, Restore opens the direct Transit Cut–Service Seam crossing. In Standard and Daily, it opens Residential Wedge–Civic Plaza. Link rows use the third value as the default gate and an optional fourth for Quick. Rescue reserves an origin in Civic Plaza and a registered refuge in Service Seam. Each optional route must be feasible before Daemon without any other optional task. Runtime escorts, dynamic hazards and completion state machines remain outside this compiler. The director must recheck occupancy, warnings and distance from the live player.

Failures return only `ok=false` and an error code and path. Request paths use dot notation. Record paths use collection/ID/field, with zero-based indices for arrays lacking IDs. The catalog follows validation order.

- Identity and schema use `shape`, `version`, `seed`, `mode`, `digest`, `reference` and `extent`.
- Geometry uses `registration`, `landing`, `slope`, `clearance`, `extent`, `overlap` and `cover`.
- Placement uses `fanout`, `sockets`, `exit`, `placement`, `warning`, `spawn` and `access`.
- Progression and provenance use `route`, `shortcut`, `exit`, `projection` and `substitution`.

## Verification and provenance

Run once per fresh [U-01 shell build](u01-oracle-and-shell.md), Windows x64, pinned CPython and Godot, headless.

```powershell
python -B scripts/check_candidate_001.py
python -B scripts/verify_build.py shell --engine ../cache --out artifacts/local/world-01
python -B tests/world/check.py artifacts/local/world-01
```

On base `ddc1b171abac597d12041dd6cd42705d232e9546` with the eight new game inputs admitted in a private staging copy, [source](../tests/world/evidence/world-source.txt) and [Windows release PCK](../tests/world/evidence/world-pack.txt) matched for seeds 0–98 and uint64 maximum per mode. Each target compiled twice and validated each case. All 100 solid layouts per mode were distinct. Python independently checked RNG placement, canonical bytes, digest, chunk membership and tuning projection. The editor runs the external driver against the PCK. The executable received only the U-01 smoke test. Full payloads stay in each build's isolated profile under `ultimate-v3/recipes.jsonl`. [Evidence](../tests/world/evidence/) includes the initial failing probes (exit 1), corrected runs (exit 0) and [hashes](../tests/world/evidence/world.json). The original wall control also blocked a Camera approach. Moving it east isolated the Court route.

`uss.blockout.001` identifies original procedural primitives and source code created for this private Ultimate project by Codex under [ADR 0005](adr/0005-implementation.md). The source pin hashes compact sorted PLAN bytes. SHA-256 of generator files and derived records are in the receipt and matrix. No outside maps, art, code imports or additional dependencies. Internal testing only under the [asset policy](asset-policy.md). No external license grant or distribution decision.

## Review revision

The [first draft receipt](../tests/world/evidence/pre-review/world.json) and matrix are historical. No draft recipe entered gameplay. The revised authored source pin `2eb924273b0ab2a0a9cf3a3a6c5cca8d29e489d546c60559a373adbf7ca9773a` reserves both Rescue points and binds the alternate links. The draft pin is rejected. No existing tape is relabeled. The [side-contract regression](../tests/world/evidence/red_side.txt) exposed a self-dependent Restore, wrong error precedence with simultaneous chunk corruption, and shared mutable input. The [missing route regression](../tests/world/evidence/red_rescue.txt) exposed the absent Rescue and alternate links. All three modes now pass with 24 materialized rejection checks per target plus request, RNG and mutation assertions.

## Final verification

Both independent engineering reviewers verified the route and mutation fixes. For the final export the validator uses one optional-exit mapping, and the independent checker also matches the full committed CSV. This catches common drift across source and PCK. The final release pack is `aaf1e5bb81575802c5bbdac87de28e9681a25f55d8dda27aae86895a570370c6`. Both recipe payloads hash to `1d69ec4afaa6fa0616097eeb4a4606de2461e9ed181a2bd268093f898332591c`. Windows was exercised here. The Linux checker path is unverified.
