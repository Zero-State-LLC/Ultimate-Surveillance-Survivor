# Private Windows x64 Release Candidate Manifest (#34)

**Candidate status:** **Commercial-Cleared Private Windows x64 RC (Unsigned)** — Root `/LICENSE` (`LicenseRef-ZeroState-Commercial`) is committed, `scripts/audit_package.py --require-commercial-clearance` passes with `commercial_release_cleared: true` (0 `NOASSERTION` blockers), all autonomous engineering, determinism, persistence, baseline A15 (`a6e2cfd1` focused 30-min soak), density A15 (3× focused 1440p High + 3× focused 1080p Performance + 30-min density soak passing aggregate `p95=14.84 / p99=17.56 ms` with mid-soak focus loss caveat recorded in [`docs/density-qualification.md`](density-qualification.md)), and rollback gates are **PASS**, and PR `#37` is merged into `main` (`563d554`). External release promotion remains **PENDING** genuine independent human qualification (`#24` Gate 1, `#33` A14/A20, `#30` unaided pacing — refreshed blinded Civic Seam packets ready), physical gamepad hardware verification (`#28` A02), and optional Windows Authenticode signing (`#31` A17).

Evidence claims below are labeled **OBSERVED**, **INFERRED**, **PROPOSED**, or **NOT_COMPUTABLE**.

---

## 1. Single-Build Artifact Identity (OBSERVED)

| Field | Value |
|---|---|
| Repository | `Zero-State-LLC/Ultimate-Surveillance-Survivor` |
| Integration Branch / Latest PR | `integration/ultimate` / [PR #48](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/48) (push CI [`50003963548`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/50003963548) **PASS**) |
| Runtime & Packaging Source SHA | `6c29c9294f9ef71a0b71fd509c62f541c503f4dd` (docs/screenshot alignment commits follow with zero staged source or pack change; prior baseline RC `baf5303` / pack `a6e2cfd1…` retained in git history for lineage) |
| Latest `main` Merge Ancestor | `563d554915e3118141bf503242645399ecbcad8b` ([PR #37](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/37), push CI [`49983726700`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49983726700) **PASS**) |
| Build Lock | [`contracts/build-lock.json`](../contracts/build-lock.json) — Godot `4.7.2.stable.official.ed1daf0bf` |
| World Recipe Digest | `9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` |
| Ruleset / Content / Save / Replay | `uss-rules-001` (default) + opt-in `uss-rules-002` (`--density`) / `uss-content-001` / `uss-save-001` / `uss-replay-001` |
| License / Clearance | Root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`), `commercial_release_cleared: true` (`0` failures, `0` release blockers) |
| `Windows/CivicPulse.pck` == `Linux/CivicPulse.pck` SHA-256 | `a93e857cc47a6fb55b9f73ef88eb25509dda5be41fc88aa8fde21be649c1ce68` (`497,884` bytes, bit-identical) |
| `CivicPulse.exe` (`windows_release_x86_64.exe`) SHA-256 | `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` (unsigned release template) |
| Reproducible `CivicPulse-Windows-x64.zip` SHA-256 (`zip1 == zip2`) | `87b8666b44d5ce96967a31d9a77d1fdf9c7235824c95fa1a17045d2cd666f87b` (`109,911,690` bytes, 55.0% of 200 MB budget, 7 entries, 0 CRC errors) |
| Verified Encounter Report SHA-256 (`417/417` checks) | `558f56a332fe649ef8ed76e871dcdd35596b29979e261ba94116b92cfb673009` |
| Private Local Workspace Location (outside Git) | Sibling directory `uss-builds/civic-seam-commercial-final/` (`zip1/`, `zip2/`, `pkg-record/`, `cards-1080p/`, `bench-1080p/`, `review-packet/{gate1-corridor,ten-card-kit}/`, `audit-commercial.json`) + `uss-builds/civic-seam-a15/summary.json` + baseline `uss-builds/neon-rc-final/` |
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
| **A12** | Determinism | **PASS** | Bit-identical `Windows.pck == Linux.pck` (`a93e857c…` baseline RC; updated VAT digest `f7b42544…` verified deterministic), 417/417 source/Windows/Linux parity, 144/144 route parity, native Windows vs Linux `contact` (`fb75b16e…`) & `Playback.verify` (`4653bc29…`, 12,165 positions) exact match; zero `uss-rules-001` kernel/oracle changes. |
| **A13** | Daily & replayability | **PASS** | `verify_encounter.py` (`calendar`, `mode-kernel`, `selection`, `mode-journey`, `finish-daily`, `archive-awards`, `archive-ghost`, `archive-playback`, `journal-edges`); UTC rollover, locked Daily difficulty, rehearsal isolation, and per-loadout best tapes verified. |
| **A14** | Visual & audio qualification | **PENDING** (Human) | Native RTX 5060 Ti `--cards` (`279` files) and 10-card `benchmark_cards.gd` (`161` media files) captured and visually verified directly on final `6c29c92` pack `a93e857c…`; blinded Gate 1 (`gate1-corridor`) & 10-card (`ten-card-kit`) packets assembled in `uss-builds/civic-seam-commercial-final/review-packet/` with **0 leaks** ([`docs/visual-qualification.md`](visual-qualification.md)). **Blocker:** Requires `>= 5` genuine independent human reviewers (`>= 85/100`, critical `>= 4.0/5.0`, `0` critical blockers). |
| **A15** | Performance & stability | **PASS** | [`docs/native-performance.md`](native-performance.md) & [`docs/density-qualification.md`](density-qualification.md); exclusive native Windows RTX 5060 Ti Vulkan `1.4.357` Forward+: **Baseline RC (`a6e2cfd1`)** 1440p High `p95=7.230 / p99=8.875 / max=17.860 ms`, 1080p Perf `p95=6.854 / p99=9.841 / max=16.949 ms`, focused 30-min soak (491,460 frames) `p95=7.831 / p99=10.300 / max=30.259 ms` (0 hitches `>50 ms`, all 6 memory checks PASS), 100k static `2.580 ms`, `CivicPulse.exe` median startup `2,572.93 ms`; **Density VAT 1,000 + 250 Darts (`6c29c92`)** 3× focused 1440p High `p95=8.73–15.16 / p99=9.72–16.17 ms` (+ post-opt `11.33 / 12.87 ms`), 3× focused post-opt 1080p Perf `p95=5.15–8.11 / p99=5.84–9.36 ms`, 30-min density soak aggregate `p95=14.84 / p99=17.56 ms` (0 hitches `>100 ms`, `+0.00 MiB` VRAM, 0 orphans; mid-soak focus loss documented). |
| **A16** | Asset provenance & rights | **PASS** | [`docs/provenance-audit.md`](provenance-audit.md); root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`) committed; `scripts/audit_package.py --require-commercial-clearance` exits `0` on `87b8666b…` (`commercial_release_cleared: true`, `0` project `NOASSERTION` records, `102` `Godot-notices.json` third-party components cleared, `0` contamination/secrets). |
| **A17** | Packaging, install & rollback | **PASS (Technical) / PENDING (Optional Signing)** | Dual bit-identical commercial Windows x64 ZIPs (`zip1 == zip2 == 87b8666b…` under `--channel release --license-id LicenseRef-ZeroState-Commercial`), clean CRC/budget (`109,911,690` B), native Windows space+Unicode offline launch (`FINAL_COMMERCIAL_EXE_EXIT=0`), and 3-step downgrade/return rollback rehearsal against `uss-builds/return-focus/` (`sha256 = 15e27946…` bit-identical across `6c29c92` -> `return-focus` -> `6c29c92`) all **PASS**. **Remaining:** Optional Authenticode code signing via `scripts/sign_windows.py` when owner supplies local cert thumbprint before external publishing. |
| **A18** | Architecture & agent readiness | **PASS** | `validate_plan.py` PASS, `check_candidate_001.py` PASS, `scripts/resume.py --check-only` PASS (live GitHub graph verified on `6c29c92`), `tests/` 68/68 OK (1 Win skip), `tests/load/` 28/28 OK, `tests/balance/` 8/8 OK, `wf05` 6/6 OK, `test_capture` 2/2 OK; all 6 lanes plus PRs `#45`–`#48` passed fresh independent code/security/determinism reviews with **0 hard blockers**. |
| **A19** | Mobile / extra platform feasibility | **NOT APPLICABLE** | Not claimed for this Windows x64 desktop candidate (unsupported until native device build/test). |
| **A20** | Real human comprehension | **PENDING** (Human) | Blinded live-play comprehension kit & consent/rubric forms bound directly to `6c29c92` (`a93e857c…` / `87b8666b…`) in `uss-builds/civic-seam-commercial-final/review-packet/ten-card-kit/`. **Blocker:** Requires `>= 5` genuine independent human players (`>= 4/5` explaining detection, loss, extraction, completing training, and starting a run unaided). |

### Expansion & Release Gates

| Gate | Status | Basis |
|---|---|---|
| **Gate 0** (Provenance & oracle) | **PASS** | Wayfinder WF-01–WF-07 closed; pinned engine, templates, oracle, and 102 Godot third-party notices verified. |
| **Gate 1** (Corridor visual/playtest) | **PENDING** (`#24`) | Engineering subset (A03, A04, A12, A15) **PASS**; district promotion stays isolated pending genuine independent human review (`gate1-corridor` packet bound to `6c29c92` / `a93e857c…`). |
| **Gate 2** (Integrated desktop mechanics) | **PENDING** (`#28`) | A01, A03–A13, A16, A18 **PASS**; A02 physical controller hardware pass pending. |
| **Gate 3** (Windows x64 desktop release) | **PENDING** (`#24`, `#28`, `#30`, `#31`, `#33`, `#34`) | A15 **PASS**, A16 **PASS**, A17 technical/rollback **PASS**; A02 physical gamepad, A14/A20 independent human review, `#30` human pacing, optional A17 Authenticode signing (`#31`), and separate external release publication authorization pending. |

---

## 4. Rollback Procedure & Tested Result (OBSERVED)

1. Retain the prior verified build intact in its separate directory (`uss-builds/return-focus/`, `750c2c8`, pack `a97f81f8…`).
2. Close `CivicPulse.exe`, back up `%APPDATA%\Godot\app_userdata\Civic Pulse\ultimate-v3`, and test launch against a disposable copy before switching live profiles.
3. **Tested Native Windows Results:**
   - **Commercial RC (`6c29c92`, pack `a93e857c…`, ZIP `87b8666b…`):** 3-step downgrade/return rehearsal (`6c29c92` -> `750c2c8/return-focus` -> `6c29c92`) preserved the exact canonical profile SHA-256 `15e27946e359bb57c78990da8dc97aa1f53c5d45ab12690a2da0cf2f398e383d` across all three steps with 0 errors.
   - **Prior RC (`baf5303`, pack `a6e2cfd1…`):** Full unlocked Standard receipt (`4653bc29…`), Arc Loom + City Key + Full Service unlocks, and 12,165-position verified best tape preserved identical canonical profile SHA-256 `5be2a17c35db01c6238eae95838892af6c231df1348f91d7ac2a34593a60e209` across `baf5303` -> `750c2c8` -> `baf5303`.

---

## 5. Smallest Batched Owner Actions Required to Promote Beyond Private Engineering RC

1. **Physical Gamepad Pass (`#28`, A02):** Connect one physical XInput/SDL controller on Windows x64 and run Title -> Field training -> Quick -> Remap -> Physical unplug/reconnect -> Exit using `CivicPulse.exe` from the final commercial-cleared ZIP (`uss-builds/civic-seam-commercial-final/zip1/CivicPulse-Windows-x64.zip`, SHA-256 `87b8666b…`).
2. **Independent Human Qualification (`#24`, `#30`, `#33`, Gate 1 / A14 / A20):** Run `>= 5` genuine independent human participants with the single-build `6c29c92` blinded packets in `uss-builds/civic-seam-commercial-final/review-packet/{gate1-corridor,ten-card-kit}/review/` + live offline `CivicPulse.exe` (`87b8666b…`) (measuring unaided training comprehension, Quick/Standard pacing, and 7-dimension benchmark scores) and record anonymized consent & observations.
3. **Optional Authenticode Signing & External Release Publication (`#31` A17, `#34`):** Root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`) and `audit_package.py --require-commercial-clearance` are already **PASS** (`A16`). After Actions 1–2 pass, supply a local Windows signing cert thumbprint to `scripts/sign_windows.py` (optional) and authorize external release publication / `v1.0.0` tag. *(Development PR `#37` merged into `main` at `563d554` with owner authorization while keeping `integration/ultimate` active and preserving all external release gates above.)*
