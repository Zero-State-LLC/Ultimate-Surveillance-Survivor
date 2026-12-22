# Private Windows x64 Release Candidate Manifest (#34)

> **This manifest covers `0bc60ed` and earlier. It does not cover the current source.** `main` now carries Civic Seam R6, which has no release candidate. R6 misses the 1080p Performance target (A15), and its release-channel package and commercial clearance have not been built or tested. See the [R6 handoff](agents/civic-r6-handoff.md) and [native performance](native-performance.md).

**Candidate status:** **Commercial-Cleared Private Windows x64 RC (Unsigned)** — Root `/LICENSE` (`LicenseRef-ZeroState-Commercial`) is committed, `scripts/audit_package.py --require-commercial-clearance` passes on `0bc60ed` (`f362c96f…`, pack `5ff7d473…`) with `commercial_release_cleared: true` (0 `NOASSERTION` blockers), all autonomous engineering, determinism, persistence, baseline A15 (`a6e2cfd1` focused 30-min soak), density A15 (3× focused 1440p High + 3× focused 1080p Performance + 30-min density soak passing aggregate `p95=14.84 / p99=17.56 ms` with mid-soak focus loss caveat recorded in [`docs/density-qualification.md`](density-qualification.md)), Civic Seam art polish (PR `#51`), and rollback gates are **PASS**, and PR `#50` synced `6c29c92` / `5403d95` into `main` (`75e3738`, push CI `50190567201` PASS). External release promotion remains **PENDING** genuine independent human qualification (`#24` Gate 1, `#33` A14/A20, `#30` unaided pacing — single-build `0bc60ed` blinded packets ready), physical gamepad hardware verification (`#28` A02), and optional Windows Authenticode signing (`#31` A17).

Evidence claims below are labeled **OBSERVED**, **INFERRED**, **PROPOSED**, or **NOT_COMPUTABLE**.

---

## 1. Single-Build Artifact Identity (OBSERVED)

| Field | Value |
|---|---|
| Repository | `Zero-State-LLC/Ultimate-Surveillance-Survivor` |
| Integration Branch / Latest PR | `integration/ultimate` / [PR #51](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/51) (push CI [`50206107183`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/50206107183) **PASS**) |
| Runtime & Packaging Source SHA | `0bc60ed2faec83ad5bb331a8466b4db5567fd812` (docs/screenshot alignment commits follow with zero staged source or pack change; prior commercial RC `6c29c92` / `a93e857c…` and baseline RC `baf5303` / `a6e2cfd1…` retained for lineage) |
| Latest `main` Merge Ancestor | `75e3738` ([PR #50](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/50), push CI [`50190567201`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/50190567201) **PASS**) |
| Build Lock | [`contracts/build-lock.json`](../contracts/build-lock.json) — Godot `4.7.2.stable.official.ed1daf0bf` |
| World Recipe Digest | `9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` |
| Ruleset / Content / Save / Replay | `uss-rules-001` (default) + opt-in `uss-rules-002` (`--density`) / `uss-content-001` / `uss-save-001` / `uss-replay-001` |
| License / Clearance | Root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`), `commercial_release_cleared: true` (`0` failures, `0` release blockers) |
| `Windows/CivicPulse.pck` == `Linux/CivicPulse.pck` SHA-256 | `5ff7d473fd68772184bcee25efe073e17917514999674a92dfd3cb3d7f6b89de` (`501,484` bytes, `152` entries, bit-identical) |
| `CivicPulse.exe` (`windows_release_x86_64.exe`) SHA-256 | `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` (unsigned release template) |
| Reproducible `CivicPulse-Windows-x64.zip` SHA-256 (`zip1 == zip2`) | `f362c96ffcd857f64d3a8dba24c310c9ae3b62e469199b524d303a0a2f2cddec` (`109,915,290` bytes, 55.0% of 200 MB budget, 7 entries, 0 CRC errors) |
| Verified Encounter Report SHA-256 (`417/417` checks) | `e7558124c440f9d46cad7511d1c62a092a916c9ff08ad8604e31ed8730423ac0` |
| Private Local Workspace Location (outside Git) | Sibling directory `uss-builds/civic-seam-rc-0bc60ed/` (`zip1/`, `zip2/`, `pkg-record/`, `record/`, `cards-1080p/`, `bench-1080p/`, `review-packet/{gate1-corridor,ten-card-kit}/`, `audit-commercial.json`) + `uss-builds/civic-seam-a15/summary.json` + baseline `uss-builds/neon-rc-final/` |
| Retained Rollback Target (outside Git) | Sibling directory `uss-builds/return-focus/` (`750c2c8`, pack `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080`) |

---

## 2. Platform Claims & Reference Hardware Used (OBSERVED)

- **Claimed Primary Target:** Windows 11 x64 desktop (offline, unsigned commercial-cleared RC under `LicenseRef-ZeroState-Commercial`; keyboard + mouse verified natively; gamepad verified synthetically; physical gamepad hardware pass pending).
- **Development / Automated CI Host:** Linux x86_64 (WSL2 + GitHub Actions `ubuntu-24.04`).
- **Unsupported / Unclaimed Platforms (A19):** macOS, iOS / iPhone, Android, and Linux end-user distribution are **not claimed supported** for this Windows x64 candidate (see [`docs/u23-platforms.md`](u23-platforms.md)).
- **Reference Native Windows Hardware Verified Directly:**
  - OS: Microsoft Windows 11 Pro (`10.0.26300`, Build 26300, x64)
  - CPU / RAM: AMD Ryzen AI Max+ 395 (16C/32T, 3.0 GHz base), 63.65 GiB RAM
  - Discrete GPU (Device #0): **NVIDIA GeForce RTX 5060 Ti 16 GB**, Driver `32.0.16.2124` (KMD `621.24`), **Vulkan `1.4.357` Forward+**
  - Display: `3440x1440 @ 164 Hz`
  - Physical Gamepad: **None attached** (`Input.get_connected_joypads() == []` -> physical controller gate remains `PENDING`)

---

## 3. Acceptance Gate Matrix (A01–A20 & Gates 1–3)

| ID | Gate | Status | Evidence & Remaining Blocker (if any) |
|---|---|---|---|
| **A01** | Complete shell & modes | **PASS** | [`docs/journey-accessibility-audit.md`](journey-accessibility-audit.md); `verify_encounter.py` **417/417** (`source`, `Windows.pck`, `Linux.pck`, including `mode-journey`, `finish-{quick,standard,daily}`, `home`, `tutorial`, `quit-guard`, `title-audio`, `focus-modals`, `lesson-comprehension`, plus density/VAT/projection checks); standalone `--quit-after 25` exit 0 with **0 ObjectDB leaks**; native Windows offline launch from space+Unicode path. |
| **A02** | Controls & accessibility | **PENDING** (Hardware) | Automated keyboard, mouse, synthetic gamepad, remap collision/persistence, `FOCUS_OUT` modal preservation, gamepad disconnect pause/fallback, 200% text, high contrast, reduced motion, mute, captions, and Windows UIA/AccessKit audit (screen-reader navigation explicitly documented unsupported) all **PASS** ([`docs/journey-accessibility-audit.md`](journey-accessibility-audit.md)). **Blocker:** 0 physical gamepads connected on host (`NOT_COMPUTABLE` hardware reconnect/feel). |
| **A03** | Surveillance truth | **PASS** | `verify_encounter.py` (`contact`, `alerts`, `nodes`, `network`, `blackout`, `intent`, `signals`, `clash`, `tags`, `labels`, `leaders`); 4 occlusion/leader defects fixed in `lab/encounter/overlay.gd` and directly visually verified on RTX 5060 Ti native renders (`stop-7740`, `stop-17740`, `stop-1732`, `stop-3600`, `stop-5400`). |
| **A04** | World validity | **PASS** | `verify_encounter.py` (`registration` 100 seeds, `street`, `plaza`, `transit`, `quay`, `rain`, `evening`, `crossings`, `detour`, `eviction`, `journey`, `benchmark-cards`); `tests/movement/verify.py` (306 runs/target, 1,783,572 ticks); `docs/research/wf04/check.py` (972 rows). |
| **A05** | Combat causality | **PASS** | `verify_encounter.py` (`arsenal`, `roles`, `pulse`, `impact`, `settlement`, `daemon-ties`, `moderate-ties`, `exit-ties`); zero hidden lethal hits, deterministic dodge, death-before-victory precedence. |
| **A06** | Builds & rewards | **PASS** | `verify_encounter.py` (`choices`, `sensing`, `ricochet`, `workshop*`, `six`, `combo`, `archive-awards`); `tests/balance/routes.py` **144/144** (all 24 builds × 0 & 14 Cameras across source + Windows/Linux PCKs) + native Windows 48/48 parity ([`docs/balance-analysis.md`](balance-analysis.md)). |
| **A07** | Network disruption | **PASS** | `verify_encounter.py` (`alerts`, `nodes`, `network`, `blackout`, `intent`, `network-controls`, `exit-blackout`); zero-Camera & all-14-Camera extraction parity across Linux & native Windows. |
| **A08** | Director & fairness | **PASS** | `verify_encounter.py` (`director` 100 seeds / 54,000 ticks, `roles`, `patrol`, `patrol-controls`, `pacing`, `pressure`); 48/48 Daemon relay deadline probes ([`docs/balance-analysis.md`](balance-analysis.md)). |
| **A09** | Objectives & bosses | **PASS** | `verify_encounter.py` (`contract-*`, `daemon-*`, `court*`, `moderate-ties`); all 4 kits defeat Moderate; optional failures never lock required path; death-before-victory verified. |
| **A10** | Extraction | **PASS** | `verify_encounter.py` (`exit-{phoenixSteps,serviceGate,transitExit,blackout,model,view,ties}`, `jobs`, `sidestep`, `return`); `routes.py` 144/144. *(Note: #30 unaided human pacing remains OPEN — bots do not close human pacing.)* |
| **A11** | Archive & privacy | **PASS** | [`docs/profile-integrity-audit.md`](profile-integrity-audit.md); `verify_encounter.py` (`storage`, `storage-edges`, `archive-*`, `journal-edges`); `tests/archive/profile_path.py`; **`tests/archive/windows_crash_recovery.py`** on baseline RC `baf5303` (**all 6 native Windows NTFS `TerminateProcess` boundaries** + 2× restarts + Windows/Linux OS matrices + exact-PID `46460` `CivicPulse.exe` kill, report SHA-256 `3febe454...`). |
| **A12** | Determinism | **PASS** | Bit-identical `Windows.pck == Linux.pck` (`5ff7d473…`), 417/417 source/Windows/Linux parity, 144/144 route parity, deterministic VAT digest (`f7b42544…`), frozen `CivicRelay` receipt bit-identical, native Windows vs Linux `contact` (`fb75b16e…`) & `Playback.verify` (`4653bc29…`, 12,165 positions) exact match; zero `uss-rules-001` kernel/oracle changes. |
| **A13** | Daily & replayability | **PASS** | `verify_encounter.py` (`calendar`, `mode-kernel`, `selection`, `mode-journey`, `finish-daily`, `archive-awards`, `archive-ghost`, `archive-playback`, `journal-edges`); UTC rollover, locked Daily difficulty, rehearsal isolation, and per-loadout best tapes verified. |
| **A14** | Visual & audio qualification | **PENDING** (Human) | Native RTX 5060 Ti `--cards` (`279` files) and 10-card `benchmark_cards.gd` (`161` media files) captured and visually verified directly on final `0bc60ed` pack `5ff7d473…`; blinded Gate 1 (`gate1-corridor`) & 10-card (`ten-card-kit`) packets assembled in `uss-builds/civic-seam-rc-0bc60ed/review-packet/` with **0 leaks** ([`docs/visual-qualification.md`](visual-qualification.md)). **Blocker:** Requires `>= 5` genuine independent human reviewers (`>= 85/100`, critical `>= 4.0/5.0`, `0` critical blockers). |
| **A15** | Performance & stability | **PASS** | [`docs/native-performance.md`](native-performance.md) & [`docs/density-qualification.md`](density-qualification.md); exclusive native Windows RTX 5060 Ti Vulkan `1.4.357` Forward+: **Baseline RC (`a6e2cfd1`)** 1440p High `p95=7.230 / p99=8.875 / max=17.860 ms`, 1080p Perf `p95=6.854 / p99=9.841 / max=16.949 ms`, focused 30-min soak (491,460 frames) `p95=7.831 / p99=10.300 / max=30.259 ms` (0 hitches `>50 ms`, all 6 memory checks PASS), 100k static `2.580 ms`, `CivicPulse.exe` median startup `2,572.93 ms`; **Density VAT 1,000 + 250 Darts (`6c29c92`)** 3× focused 1440p High `p95=8.73–15.16 / p99=9.72–16.17 ms` (+ post-opt `11.33 / 12.87 ms`), 3× focused post-opt 1080p Perf `p95=5.15–8.11 / p99=5.84–9.36 ms`, 30-min density soak aggregate `p95=14.84 / p99=17.56 ms` (0 hitches `>100 ms`, `+0.00 MiB` VRAM, 0 orphans; mid-soak focus loss documented). |
| **A16** | Asset provenance & rights | **PASS** | [`docs/provenance-audit.md`](provenance-audit.md); root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`) committed; `scripts/audit_package.py --require-commercial-clearance` exits `0` on `f362c96f…` (`commercial_release_cleared: true`, `0` project `NOASSERTION` records, `102` `Godot-notices.json` third-party components cleared, `0` contamination/secrets). |
| **A17** | Packaging, install & rollback | **PASS (Technical) / PENDING (Optional Signing)** | Dual bit-identical commercial Windows x64 ZIPs (`zip1 == zip2 == f362c96f…` under `--channel release --license-id LicenseRef-ZeroState-Commercial`), clean CRC/budget (`109,915,290` B), native Windows space+Unicode offline launch (`RC_0BC60ED_COMMERCIAL_EXE_EXIT=0`), and 3-step downgrade/return rollback rehearsal against `uss-builds/return-focus/` (`sha256 = 97b36fe1…` bit-identical across `0bc60ed` -> `return-focus` -> `0bc60ed`) all **PASS**. **Remaining:** Optional Authenticode code signing via `scripts/sign_windows.py` when owner supplies local cert thumbprint before external publishing. |
| **A18** | Architecture & agent readiness | **PASS** | `validate_plan.py` PASS, `check_candidate_001.py` PASS, `scripts/resume.py --check-only` PASS (live GitHub graph verified on `0bc60ed`), `tests/` 68/68 OK (1 Win skip), `tests/load/` 28/28 OK, `tests/balance/` 8/8 OK, `wf05` 6/6 OK, `test_capture` 2/2 OK; all 6 lanes plus PRs `#45`–`#51` passed fresh independent code/security/determinism reviews with **0 hard blockers**. |
| **A19** | Mobile / extra platform feasibility | **NOT APPLICABLE** | Not claimed for this Windows x64 desktop candidate (unsupported until native device build/test). |
| **A20** | Real human comprehension | **PENDING** (Human) | Blinded live-play comprehension kit & consent/rubric forms bound directly to `0bc60ed` (`5ff7d473…` / `f362c96f…`) in `uss-builds/civic-seam-rc-0bc60ed/review-packet/ten-card-kit/`. **Blocker:** Requires `>= 5` genuine independent human players (`>= 4/5` explaining detection, loss, extraction, completing training, and starting a run unaided). |

### Expansion & Release Gates

| Gate | Status | Basis |
|---|---|---|
| **Gate 0** (Provenance & oracle) | **PASS** | Wayfinder WF-01–WF-07 closed; pinned engine, templates, oracle, and 102 Godot third-party notices verified. |
| **Gate 1** (Corridor visual/playtest) | **PENDING** (`#24`) | Engineering subset (A03, A04, A12, A15) **PASS**; district promotion stays isolated pending genuine independent human review (`gate1-corridor` packet bound to `0bc60ed` / `5ff7d473…`). |
| **Gate 2** (Integrated desktop mechanics) | **PENDING** (`#28`) | A01, A03–A13, A16, A18 **PASS**; A02 physical controller hardware pass pending. |
| **Gate 3** (Windows x64 desktop release) | **PENDING** (`#24`, `#28`, `#30`, `#31`, `#33`, `#34`) | A15 **PASS**, A16 **PASS**, A17 technical/rollback **PASS**; A02 physical gamepad, A14/A20 independent human review, `#30` human pacing, optional A17 Authenticode signing (`#31`), and separate external release publication authorization pending. |

---

## 4. Rollback Procedure & Tested Result (OBSERVED)

1. Retain the prior verified build intact in its separate directory (`uss-builds/return-focus/`, `750c2c8`, pack `a97f81f8…`).
2. Close `CivicPulse.exe`, back up `%APPDATA%\Godot\app_userdata\Civic Pulse\ultimate-v3`, and test launch against a disposable copy before switching live profiles.
3. **Tested Native Windows Results:**
   - **Latest Commercial RC (`0bc60ed`, pack `5ff7d473…`, ZIP `f362c96f…`):** 3-step downgrade/return rehearsal (`0bc60ed` -> `750c2c8/return-focus` -> `0bc60ed`) preserved exact canonical profile SHA-256 `97b36fe1ddf87062ba65810d8de7aebbcbbe0da0fe44c4691c3b52fda0dd60ab` across all three steps with 0 errors.
   - **Prior Commercial RC (`6c29c92`, pack `a93e857c…`, ZIP `87b8666b…`):** 3-step downgrade/return rehearsal (`6c29c92` -> `750c2c8/return-focus` -> `6c29c92`) preserved exact canonical profile SHA-256 `15e27946e359bb57c78990da8dc97aa1f53c5d45ab12690a2da0cf2f398e383d`.
   - **Prior Baseline RC (`baf5303`, pack `a6e2cfd1…`):** Full unlocked Standard receipt (`4653bc29…`), Arc Loom + City Key + Full Service unlocks, and 12,165-position verified best tape preserved identical canonical profile SHA-256 `5be2a17c35db01c6238eae95838892af6c231df1348f91d7ac2a34593a60e209` across `baf5303` -> `750c2c8` -> `baf5303`.

---

## 5. Smallest Batched Owner Actions Required to Promote Beyond Private Engineering RC

1. **Physical Gamepad Pass (`#28`, A02):** Connect one physical XInput/SDL controller on Windows x64 and run Title -> Field training -> Quick -> Remap -> Physical unplug/reconnect -> Exit using `CivicPulse.exe` from the final commercial-cleared ZIP (`uss-builds/civic-seam-rc-0bc60ed/zip1/CivicPulse-Windows-x64.zip`, SHA-256 `f362c96f…`).
2. **Independent Human Qualification (`#24`, `#30`, `#33`, Gate 1 / A14 / A20):** Run `>= 5` genuine independent human participants with the single-build `0bc60ed` blinded packets in `uss-builds/civic-seam-rc-0bc60ed/review-packet/{gate1-corridor,ten-card-kit}/review/` + live offline `CivicPulse.exe` (`f362c96f…`) (measuring unaided training comprehension, Quick/Standard pacing, and 7-dimension benchmark scores) and record anonymized consent & observations.
3. **Optional Authenticode Signing & External Release Publication (`#31` A17, `#34`):** Root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`) and `audit_package.py --require-commercial-clearance` are already **PASS** (`A16`). After Actions 1–2 pass, supply a local Windows signing cert thumbprint to `scripts/sign_windows.py` (optional) and authorize external release publication / `v1.0.0` tag. *(Development PR `#50` merged into `main` at `75e3738` with owner authorization while keeping `integration/ultimate` active and preserving all external release gates above.)*
