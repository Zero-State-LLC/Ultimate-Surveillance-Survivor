# Visual & Human Qualification Audit · #24 · #33 · A03 · A04 · A14 · A20

**Status:** Engineering visual audit, occlusion/cue-conflict fixes, native Windows RTX 5060 Ti ten-scene-card captures, and anonymized human-review materials are **COMPLETE**.  
**Human Gates (Gate 1 / A14 / A20):** **OPEN — PENDING genuine independent human participants.** Automated tests and engineering inspection never satisfy human visual qualification or unaided comprehension gates.

## Build, Hardware, and Rendering Disclosure

| Field | Value |
|---|---|
| Baseline inspected | Hosted CI run `49152136649` (Linux software Vulkan `forward_plus`, 1920×1080, 282 capture files) |
| Engine | Godot `4.7.2.stable.official.ed1daf0bf` |
| Renderer & API | Forward+ / Vulkan `1.4.357` |
| Reference desktop | Windows x64, AMD Ryzen AI MAX+ 395 (32 logical threads), NVIDIA GeForce RTX 5060 Ti (`32.0.16.2124`) |
| Export parity (final RC `baf5303`) | `Windows.pck` == `Linux.pck` SHA-256 `a6e2cfd11461020e7cb643994f88bb2569c62d41be0709af26e9a51b8f4eca60` (re-captured after A15 mesh caching; matches earlier Lane E capture pack `e5dcd1e86caedbd376afa5daf2f5b4014cb28d2493b28ee68aa069cbe55cf569` across all deterministic digests) |
| Release binary | `CivicPulse.exe` (`windows_release_x86_64.exe`) SHA-256 `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` |
| Deterministic recipe | Seed `20261212`, recipe digest `9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` |
| Display / VSync disclosure | `lab/encounter/project.godot` ships `window/stretch/mode="viewport"` (`1920x1080` internal canvas, `vsync_mode=1`). Captures launched with `--resolution 2560x1440` ran at `2560x1421` windowed client area scaling the `1920x1080` Forward+ viewport; native `2560x1440` internal 3D shading is NOT yet enabled in `project.godot` and is reported separately rather than conflated. |

## Defects Observed in Baseline Captures & Verified Fixes

All defects below were **OBSERVED** directly in hosted run `49152136649` PNG frames, locked down test-first in [`tests/art/leaders.gd`](../tests/art/leaders.gd) (red before fix), fixed strictly inside the read-only presentation layer [`lab/encounter/overlay.gd`](../lab/encounter/overlay.gd) without altering deterministic simulation digests, and re-verified on fresh native Windows RTX 5060 Ti Vulkan Forward+ captures.

### 1. Vertical leader lines slicing through Daemon pulse ring, cyan dashed safe center, courier, and boss arenas (100% text)
- **Observed (Before):**
  - `stop-7720.png`, `stop-7740.png`, `stop-1604.png`, `stop-8180.png`, `stop-8460.png`, `stop-7330.png`, `stop-7640.png`: `Fog` (`191`) near the top-center HUD (`y ≈ 208–249`) was displaced 446–486 px straight down to `y = 673` by column-major `_clear_plate` search (`col = 0`, `row = +4`), sending a vertical red leader line directly through the red Daemon ring and across the cyan dashed safe center.
  - `stop-1603.png` (Civic Plaza Card 3): `Informant` (`136`) at `y = 51` was displaced 644 px straight down to `y = 673`, slicing a vertical red leader line through `WAVE 17 m` and the courier's body.
  - `stop-1504.png` (Authority Court Phase 3): `Informant` (`328`) at `y = 87` was displaced 607 px straight down to `y = 673`, slicing a vertical red leader line across Authority Court.
- **Root Cause (Observed):** `_clear_plate` looped columns outer / rows inner, did not evaluate leader-line intersections against safe openings, courier silhouette, or prior plates/leaders, and skipped the clear band directly below the top caption strip (`y = 276 + headroom`).
- **Fix:** Exposed read-only public seam `Overlay.tag_leader(foot, plate, enlarged_mode)` shared by `_combat` and regression tests (rejecting non-finite inputs, zero-area/negative rects, and zero-length segments within actor base clearance); updated `_clear_plate` to rank candidates by `(overlap_area, leader_crossings, distance)` with top-strip recovery rows and symmetric checking against both prior plates and prior leader segments.
- **Observed (After, Native RTX 5060 Ti):** In `stop-7720`, `stop-7740`, `stop-1604`, `stop-8180`, `stop-8460`, `stop-7330`, `stop-1603`, `stop-3600`, and `stop-1504`, enemy plates stay adjacent to the top entry edge with **0** leader lines crossing any Daemon ring safe opening, courier silhouette, or other plate, and **0** zero-length segments across the full extraction route.

### 2. Phantom off-screen enemy plates & leader lines bleeding past screen edges (200% & 100% text)
- **Observed (Before):**
  - `stop-17740.png` (200% text, Grid Junction): Three off-screen enemies from earlier districts (`Fog 135` at `(-1371,-539)`, `Vendor 160` at `(-721,-437)`, `Warden 190` at `(-996,-146)`) were clamped into `LARGE_FIELD` on the top-left with 1258–1802 px red leader lines slicing across each other and off-screen.
  - `stop-5400.png` (100% text, Service Seam): Off-screen `Vendor 160` at `(1852,-249)` was clamped down to `y = 453`, sending a 725 px vertical red leader line straight up through the top-right `HIDDEN / EXPOSURE` HUD panel.
- **Root Cause (Observed):** `large_tags` never filtered enemies with projected `foot` outside `SCREEN` (`1920x1080`), and `standard_tags` clamped `victorianVendor` / `interceptorDrone` Y-coordinates into `STANDARD_FIELD` before checking visibility.
- **Fix:** Both `standard_tags` and `large_tags` skip enemies whose projected `foot` lies outside `SCREEN`; `_protected` and `_combat` guard `tags.has(enemy.id)` so off-screen actors neither render phantom plates nor reserve phantom space.
- **Observed (After, Native RTX 5060 Ti):** `stop-17740.png` shows only on-screen `Fog` and `Daemon` with zero off-screen leader lines; `stop-5400.png` shows clean twilight wet street with zero phantom `Vendor` plate or HUD-piercing line.

### 3. Enlarged (200% text) leader lines painting across other enemy nameplates
- **Observed (Before):** `stop-1208.png`, `stop-1220.png`, and `stop-1732.png` showed `Vendor`'s leader line slicing directly across `Drone`'s nameplate text and health meter because `_combat` drew enlarged leaders to plate centers (`anchor`) inside the same loop as panels, painting over earlier panels.
- **Fix:** `tag_leader` clamps enlarged leaders to the nearest plate edge (`foot.clamp(plate.position, plate.end)`) with a 32 px actor base clearance; `_combat` draws all leader lines (with dark ink backing) in a first pass before drawing all panels, and `large_tags` avoids crossing prior plates and leader segments.
- **Observed (After, Native RTX 5060 Ti):** `stop-1208.png`, `stop-1220.png`, and `stop-1732.png` display cleanly separated `Vendor` and `Drone` plates, crisp outlined short leaders, and unstacked `-8` / `-4` impact numerals.

### 4. Standard enemy plates overlapping visible `RELAY` / `CAM` node plates
- **Observed (Before):** `stop-3600.png` (`♦ Cable Car 142` overlapped by `RELAY 79`, clipping the `♦` target marker), `stop-1603.png` (`Informant 136` overlapped by `RELAY 79`), and `stop-1504.png` (`Informant 328` overlapped by `RELAY 88`).
- **Root Cause (Observed):** `standard_tags` did not reserve visible `signals.gd` node plates in `occupied`.
- **Fix:** `standard_tags` reserves visible node plates (preserving smooth fixed-lane tracking for `victorianVendor`/`interceptorDrone` on lock transitions so [`tests/art/tags.gd`](../tests/art/tags.gd) single-tick motion bounds stay green) plus top-left and top-right HUD panels (`Rect2(36,32,450,147)`, `Rect2(1434,32,450,147)`).
- **Observed (After, Native RTX 5060 Ti):** `stop-3600.png`, `stop-1603.png`, and `stop-1504.png` all show crisp separation between enemy plates and `RELAY 79` / `RELAY 88`.

## Ten-Scene-Card Engineering Visual Audit (Native Windows RTX 5060 Ti)

Captured with [`tests/art/benchmark_cards.gd`](../tests/art/benchmark_cards.gd) against exported `CivicPulse.pck` in two matched native passes: `--resolution 2560x1440` High (`2560x1421` windowed client scaling `1920x1080` viewport; `161` media files, `163` total files on disk including `manifest.json` and `card08-timing/crossings.json`) and `--resolution 1920x1080` Performance (`1920x1080` window & viewport; `161` media files, `163` total files on disk), plus native `CivicPulse.exe -- --cards` (`279` files at `1920x1080`). All gameplay cards keep the HUD intact.

| Card | Benchmark Protocol Scenario | Engineering Inspection Verdict & Exact Capture Scope (OBSERVED) | Deterministic Kernel Digest (1440p High == 1080p Perf) |
|---|---|---|---|
| **1** | Residential hero street, dusk/daylight, movement & cover occlusion | Clear street grammar (BUS lane, crosswalks, tactile paving, facades), crisp cover cutaway behind east mount (`cutaways 0->1->0`), Camera field dashed cyan vs solid gold contact truth matches Q8 geometry. | `ad6daece450cc0f4ddf80fe8893beccb601f5f95af6445230160c6a8ff59bca2` |
| **2** | Transit Cut crossing, foreground buildings, tram/arms & traversal | Elevated platform, crossing arms, moving shuttle pass (`card02-transit-crossing-arm`, `card02-transit-tram-pass`), legible `CAM 74` and `RAMP 48 m` guides, no z-fighting or legal-path ambiguity. | `b8e66eed1ffbe467cdfa38e7797dbd346e257dc70c45b8b9debabef9fc902488` |
| **3** | Civic Plaza surveillance contact & field recovery; HUD/threat/damage | `benchmark_cards.gd` captures Civic Plaza Wave 1 arrival (`tick 3015`) and Wave 3 Cable Car combat/occlusion/damage (`tick 3600` + motion): post-fix `Informant` and `Cable Car` plates are clear of `RELAY 79`, courier, and `WAVE`, and amber stencil silhouette reveals the courier behind Cable Car. Full Camera-field surveillance contact & Exposure recovery to `Hidden` is captured in matched `--cards` (`stop-0082`, `stop-0150`, `stop-0205`, `stop-0289`, `stop-0291`). | `d142979c7a34416d1c091c7890f8bb943e5cf35b4e1688b88906bb9768447fb0` |
| **4** | Service Seam wet surfaces, shadows, rain/fog & bounded hazards | Twilight puddle specular reflections, rain streaks, directional shadows on High, yellow-black hazard strips, bounded Camera fields; phantom off-screen `Vendor` plate eliminated (`stop-5400`). | `446d7500b1d4dc59c2dad1ed6a8aca2b2d43737a208edc42c67c516080cbec57` |
| **5** | Grid Junction at night, alerts, relay disruption, Daemon & dense foes | Night palette, cyan circuit paint clearly distinct from dashed dark-backed Camera rims; post-fix `Fog` and `Daemon` plates leave the red pulse ring and cyan dashed safe center 100% unobstructed at both 100% and 200% text. | `2c6e7040c5ddf4713ef408b156f07824a1bfffa7a4b0f43eb6a581febd14dd7b` |
| **6** | Authority Court boss phases in motion, warning, impact & policy switch | All 5 phases (`Charge`, `Safety -> Liberties` policy lead-in, `Liberties` volley, Phase 3 `Vulnerable +50%` + disk, `Defeated`) clear; post-fix `Informant 328` no longer slices through court or collides with `RELAY 88`. | `353b4af1eab569a768ff243585245739cba2433280ec72d02448e18ca6f84ee4` |
| **7** | Phoenix Steps waterfront, extraction hold/reset & terminal card | `benchmark_cards.gd` captures waterfront approach (`11850`), countdown hold under Witch telegraph (`12031` + motion), and `Extracted` terminal card (`12164`). Explicit extraction hold reset (`HOLD RESET` on leaving the ring + pier departure) is captured in matched `--cards` (`stop-11928`, `stop-12356`). | `ef91c5f6e5c449526141d847e73efa389ed6a5c7f4aadafd0f2ec97270552e0c` |
| **8** | 30s traversal across two chunk boundaries (`(-1,0)->(0,0)` @ 2053, `(0,0)->(0,-1)` @ 2919) | Zero visible seam, pop, or missing cue across both chunk crossings. Timed 1800-frame native RTX 5060 Ti `wall_us` from raw `manifest.json`: 1440p-window (`2560x1421` client) High `p50=6.06 ms / p95=6.42 ms / p99=6.54 ms / p99.9=6.83 ms / max=8.24 ms`; 1080p Perf `p50=6.07 ms / p95=7.85 ms / p99=8.78 ms / p99.9=9.40 ms / max=9.66 ms` (no >100 ms hitch). | `c597555c42cb14dc46290bdd5dbfbf56861ffb76e44b8835e2fd2b2cefe98233` |
| **9** | Accessibility comparison (Low, High, High Contrast, Reduced Motion, 200% Text) | Exact kernel digest parity across all 5 variants on both Workshop tick 20 and Grid Junction Daemon tick 7740. High Contrast adds solid black panels + thick outlines; 200% text has zero off-screen ghost plates and zero crossed leaders. | Workshop `1fd03a8316bea8ed59521a96156880a22c2665f221d5d24b1195d57d86070639`; Daemon `2c6e7040c5ddf4713ef408b156f07824a1bfffa7a4b0f43eb6a581febd14dd7b` |
| **10** | Quick & Standard runs including both choice screens and retry | Representative checkpoints for both Quick and Standard: Residential setup pickers, live early combat + motion, Checkpoint 01 frozen-time `Pick a countermeasure` branch choice screens, and deterministic Retry verified back to tick `0` with identical initial digest. (Full end-to-end Quick/Standard run completion is verified separately in automated finish checks, and full Standard district/boss progression spans Cards 1–7.) | Quick init `37cf1aaab5ec7047b64c85bb1ef39890de27cbdecbce1afcd2331083afa92f62`; Standard init `65ac54b2515793f3d0ce2ae80250af7b057f3d2529ae31f91a54d6e868fd1089` |

## Automated Verification Coverage

- **Linux (`--headless --verbose`, staged source & `Linux.pck`):** `tests/art/leaders.gd`, `clash.gd`, `tags.gd`, `labels.gd`, and `benchmark_cards.gd` all passed with **0 errors, 0 warnings, and 0 leaked/orphan instances**; full `25/25` `tests/art/*.gd`, `9/9` overlay/signals/access/extraction regression checks, and `5/5` `tests/test_review_packet.py` passed.
- **Native Windows (`CivicPulse.pck` & staged source):** All `25/25` `tests/art/*.gd` scripts (including verbose checks on `leaders`, `clash`, `tags`, `labels`, `benchmark_cards`) and `5/5` `tests/test_review_packet.py` (Windows Python 3.14) passed.
- **Determinism:** All `PRESET`, `COVER`, `DAEMON`, `COURT`, `EXIT`, `CARD`, and Card 8–10 digests match bit-for-bit across presets, accessibility toggles, and Linux vs. native Windows.

## Anonymized Human Review & A20 Comprehension Materials (Private Artifact Dir)

Two strictly separated offline review packets were built against the exact verified native RTX 5060 Ti final RC build (`baf5303`, pack `a6e2cfd11461020e7cb643994f88bb2569c62d41be0709af26e9a51b8f4eca60`) and stored outside Git in the private artifact directory (`uss-builds/neon-rc-final/review-packet/`). Seven unedited, resized (`1600×900`) procedural captures from the same native RTX 5060 Ti pass are committed in [`docs/screenshots/`](screenshots/) for repository documentation in [`README.md`](../README.md):

1. **Gate 1 Corridor Packet (`scripts/review_packet.py`):** 98 blind-named 1080p native RTX 5060 Ti files (`A01–A24`, `B01–B40`, `C01–C08`, `D01–D12`, `E01–E12`, `index.html`, blank `rubric.md`), with `operator.json` stored separately outside `review/`.
2. **Ten-Scene-Card & A20 Comprehension Kit:** 165 blind-named files (`S01`–`S10` stills `A*` and motion `M*`, offline `index.html`, blank `consent.md`, blank 7-dimension `rubric.md`, blank unaided comprehension sheet `comprehension.md`), verified zero leak of internal filenames, hashes, paths, URLs, or operator acceptance thresholds into `review/`; operator thresholds (`>= 5` reviewers, `>= 85/100`, critical `>= 4.0/5.0`, `0` blockers, `>= 4/5` unaided comprehension) and build hashes live strictly inside `operator.json`.

## Open Risks, Limitations, and Human Gates (Honest Disclosure)

- **NOT_COMPUTABLE — Human Gate 1 (#24), A14 (#33), and A20 (#33):** Require `>= 5` genuine independent human participants completing unaided live play (tutorial + run start + detection/loss/extraction explanations, `>= 4/5` pass), speakers/headphones listening & mute checks, and anonymized rubric scoring (`>= 85/100` overall weighted mean, every critical dimension `>= 4.0/5.0`, `0` critical blockers). No automated tool or agent can close these gates.
- **OBSERVED — `1440p` internal viewport scaling:** Shipped `project.godot` uses `window/stretch/mode="viewport"` (`1920x1080`). Native `2560x1440` internal 3D shading (while keeping `Camera3D.unproject_position()` aligned with 2D design-space overlays) would require an explicit viewport/3D-scale change outside this lane's file ownership.
- **OBSERVED — Windows `rss_bytes` telemetry:** `review_metrics.gd` reads `/proc/self/statm`, which yields `rss_bytes: null` on Windows native captures (non-blocking for visual inspection; tracked separately for A15 performance profiling).
- **OBSERVED — Minor transient defeated-actor numeral:** In `stop-0702.png` (Workshop post-choice), the 18-tick (0.3 s) defeated-actor `-9` floating damage numeral briefly touches the right edge of `RELAY 73 13 m` (`signals.gd` draws `nearest_guide` after `overlay.gd` draws `hit_labels`). Non-blocking and transient; live enemy damage numerals remain fully reserved and separated.
