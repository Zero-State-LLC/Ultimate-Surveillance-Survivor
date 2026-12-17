# Private Windows x64 Release Candidate Manifest (#34)

**Candidate status:** **Commercial-Cleared Private Windows x64 RC (Unsigned)** — Root `/LICENSE` (`LicenseRef-ZeroState-Commercial`) is committed, `scripts/audit_package.py --require-commercial-clearance` passes with `commercial_release_cleared: true` (0 `NOASSERTION` blockers), all autonomous engineering, determinism, persistence, baseline A15 (`a6e2cfd1` focused 30-min soak), density A15 (3× focused 1440p High + 3× focused 1080p Performance + 30-min density soak passing aggregate `p95=14.84 / p99=17.56 ms` with mid-soak focus loss caveat recorded in [`docs/density-qualification.md`](density-qualification.md)), and rollback gates are **PASS**, and PR `#37` is merged into `main` (`563d554`). External release promotion remains **PENDING** genuine independent human qualification (`#24` Gate 1, `#33` A14/A20, `#30` unaided pacing — refreshed blinded Civic Seam packets ready), physical gamepad hardware verification (`#28` A02), and optional Windows Authenticode signing (`#31` A17).

Evidence claims below are labeled **OBSERVED**, **INFERRED**, **PROPOSED**, or **NOT_COMPUTABLE**.

---

## 1. Single-Build Artifact Identity (OBSERVED)

| Field | Value |
|---|---|
| Repository | `Zero-State-LLC/Ultimate-Surveillance-Survivor` |
| Integration Branch / PR | `integration/ultimate` / [PR #36](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/36) |
| Runtime & Packaging Source SHA | `baf530302491b6313217313dcbbf7743abe19828` (docs-only handoff/README commits follow with zero staged source or pack change; verified green hosted CI on `ccc8e09`: `push` [`49335604274`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49335604274), `pull_request` [`49335622234`](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/49335622234)) |
| Reconciled `main` Ancestor | `cb760bac980edf8b54080286fbbc500866e24254` (merge #35) and seed base `a5039a11fc99bf401afe0d3104e56c22d2a3c47c` |
| Build Lock | [`contracts/build-lock.json`](../contracts/build-lock.json) — Godot `4.7.2.stable.official.ed1daf0bf` |
| World Recipe Digest | `9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` |
| Ruleset / Content / Save / Replay | `uss-rules-001` / `uss-content-001` / `uss-save-001` / `uss-replay-001` |
| `Windows/CivicPulse.pck` == `Linux/CivicPulse.pck` SHA-256 | `a6e2cfd11461020e7cb643994f88bb2569c62d41be0709af26e9a51b8f4eca60` (bit-identical) |
| `CivicPulse.exe` (`windows_release_x86_64.exe`) SHA-256 | `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` (unsigned release template) |
| Reproducible `CivicPulse-Windows-x64.zip` SHA-256 (`zip1 == zip2`) | `b29d7c285ca102e3fdd4f1df2cd097cb53dff7960efb8d60ae5ace637a3b7ea6` (`109,825,123` bytes, 54.9% of 200 MB budget, 7 entries, 0 CRC errors) |
| Private Local Workspace Location (outside Git) | Sibling directory `uss-builds/neon-rc-final/` (`zip1/`, `zip2/`, `record/`, `a15-phase2/`, `cards-1080p/`, `benchmark-1440p-high/`, `review-packet/`, `package-audit.json`, `crash-recovery-report.json`, `linux-startup.json`) |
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
| **A01** | Complete shell & modes | **PASS** | [`docs/journey-accessibility-audit.md`](journey-accessibility-audit.md); `verify_encounter.py` **396/396** (`source`, `Windows.pck`, `Linux.pck`, including `mode-journey`, `finish-{quick,standard,daily}`, `home`, `tutorial`, `quit-guard`, `title-audio`, `focus-modals`, `lesson-comprehension`); standalone `--quit-after 25` exit 0 with **0 ObjectDB leaks**; native Windows offline launch from space+Unicode path `Civic review 夜`. |
| **A02** | Controls & accessibility | **PENDING** (Hardware) | Automated keyboard, mouse, synthetic gamepad, remap collision/persistence, `FOCUS_OUT` modal preservation, gamepad disconnect pause/fallback, 200% text, high contrast, reduced motion, mute, captions, and Windows UIA/AccessKit audit (screen-reader navigation explicitly documented unsupported) all **PASS** ([`docs/journey-accessibility-audit.md`](journey-accessibility-audit.md)). **Blocker:** 0 physical gamepads connected on host (`NOT_COMPUTABLE` hardware reconnect/feel). |
| **A03** | Surveillance truth | **PASS** | `verify_encounter.py` (`contact`, `alerts`, `nodes`, `network`, `blackout`, `intent`, `signals`, `clash`, `tags`, `labels`, `leaders`); 4 occlusion/leader defects fixed in `lab/encounter/overlay.gd` and directly visually verified on RTX 5060 Ti native renders (`stop-7740`, `stop-17740`, `stop-1732`, `stop-3600`, `stop-5400`). |
| **A04** | World validity | **PASS** | `verify_encounter.py` (`registration` 100 seeds, `street`, `plaza`, `transit`, `quay`, `rain`, `evening`, `crossings`, `detour`, `eviction`, `journey`, `benchmark-cards`); `tests/movement/verify.py` (306 runs/target, 1,783,572 ticks); `docs/research/wf04/check.py` (972 rows). |
| **A05** | Combat causality | **PASS** | `verify_encounter.py` (`arsenal`, `roles`, `pulse`, `impact`, `settlement`, `daemon-ties`, `moderate-ties`, `exit-ties`); zero hidden lethal hits, deterministic dodge, death-before-victory precedence. |
| **A06** | Builds & rewards | **PASS** | `verify_encounter.py` (`choices`, `sensing`, `ricochet`, `workshop*`, `six`, `combo`, `archive-awards`); `tests/balance/routes.py` **144/144** (all 24 builds × 0 & 14 Cameras across source + Windows/Linux PCKs) + native Windows 48/48 parity ([`docs/balance-analysis.md`](balance-analysis.md)). |
| **A07** | Network disruption | **PASS** | `verify_encounter.py` (`alerts`, `nodes`, `network`, `blackout`, `intent`, `network-controls`, `exit-blackout`); zero-Camera & all-14-Camera extraction parity across Linux & native Windows. |
| **A08** | Director & fairness | **PASS** | `verify_encounter.py` (`director` 100 seeds / 54,000 ticks, `roles`, `patrol`, `patrol-controls`, `pacing`, `pressure`); 48/48 Daemon relay deadline probes ([`docs/balance-analysis.md`](balance-analysis.md)). |
| **A09** | Objectives & bosses | **PASS** | `verify_encounter.py` (`contract-*`, `daemon-*`, `court*`, `moderate-ties`); all 4 kits defeat Moderate; optional failures never lock required path; death-before-victory verified. |
| **A10** | Extraction | **PASS** | `verify_encounter.py` (`exit-{phoenixSteps,serviceGate,transitExit,blackout,model,view,ties}`, `jobs`, `sidestep`, `return`); `routes.py` 144/144. *(Note: #30 unaided human pacing remains OPEN — bots do not close human pacing.)* |
| **A11** | Archive & privacy | **PASS** | [`docs/profile-integrity-audit.md`](profile-integrity-audit.md); `verify_encounter.py` (`storage`, `storage-edges`, `archive-*`, `journal-edges`); `tests/archive/profile_path.py`; **`tests/archive/windows_crash_recovery.py`** on final `baf5303` (**all 6 native Windows NTFS `TerminateProcess` boundaries** + 2× restarts + Windows/Linux OS matrices + exact-PID `46460` `CivicPulse.exe` kill, report SHA-256 `3febe454...`). |
| **A12** | Determinism | **PASS** | Bit-identical `Windows.pck == Linux.pck` (`a6e2cfd1...`), 396/396 source/Windows/Linux parity, 144/144 route parity, native Windows vs Linux `contact` (`fb75b16e...`) & `Playback.verify` (`4653bc29...`, 12,165 positions) exact match; zero kernel/oracle changes. |
| **A13** | Daily & replayability | **PASS** | `verify_encounter.py` (`calendar`, `mode-kernel`, `selection`, `mode-journey`, `finish-daily`, `archive-awards`, `archive-ghost`, `archive-playback`, `journal-edges`); UTC rollover, locked Daily difficulty, rehearsal isolation, and per-loadout best tapes verified. |
| **A14** | Visual & audio qualification | **PENDING** (Human) | Native RTX 5060 Ti `--cards` (`279` files) and 10-card `benchmark_cards.gd` (`161` media files) captured and visually verified on final pack `a6e2cfd1...`; blinded Gate 1 (`gate1-corridor`) & 10-card (`ten-card-kit`) packets assembled with **0 leaks** ([`docs/visual-qualification.md`](visual-qualification.md)). **Blocker:** Requires `>= 5` genuine independent human reviewers (`>= 85/100`, critical `>= 4.0/5.0`, `0` critical blockers). |
| **A15** | Performance & stability | **PASS** | [`docs/native-performance.md`](native-performance.md); exclusive native Windows RTX 5060 Ti Vulkan `1.4.357` Forward+ on final pack `a6e2cfd1...`: **1440p High** `p95=7.230 / p99=8.875 / max=17.860 ms` (`<= 16.67 / 22.22`); **1080p Perf** `p95=6.854 / p99=9.841 / max=16.949 ms` (`<= 8.33 / 12.50`); **30-min soak** (36 runs / 491,460 frames) `p95=7.831 / p99=10.300 / max=30.259 ms`, 0 frames `>50 ms`, 0 engine errors, all 6 memory growth checks **PASS** (`static 1.203`, `vram 0.024`, `WS 27.673`, `Priv 30.742 MiB/hr`); **100k static stress** `2.580 ms`; **10-run `CivicPulse.exe` startup** `median=2,572.93 ms`. Initial pre-fix soak failure on `cc9f6fa1` preserved honestly. |
| **A16** | Asset provenance & rights | **PASS** | [`docs/provenance-audit.md`](provenance-audit.md); root `/LICENSE` (`LicenseRef-ZeroState-Commercial`) committed; `scripts/audit_package.py --require-commercial-clearance` exits `0` (`commercial_release_cleared: true`, `0` project `NOASSERTION` records, `102` `Godot-notices.json` third-party components cleared, `0` contamination/secrets). |
| **A17** | Packaging, install & rollback | **PENDING** (Optional Signing) | Dual bit-identical commercial Windows x64 ZIPs (`zip1 == zip2` under `--channel release --license-id LicenseRef-ZeroState-Commercial`), clean CRC/budget, native Windows space+Unicode offline launch (`COMMERCIAL_EXE_EXIT=0`), and 3-step downgrade/return rollback rehearsal against `uss-builds/return-focus/` (`sha256 = 15e27946...` bit-identical across V6 -> `return-focus` -> V6) all **PASS**. **Remaining:** Optional Authenticode code signing via `scripts/sign_windows.py` when owner supplies local cert thumbprint before external publishing. |
| **A18** | Architecture & agent readiness | **PASS** | `validate_plan.py` PASS, `check_candidate_001.py` PASS, `scripts/resume.py --check-only` PASS (live GitHub graph verified), `tests/` 61/61 OK (1 Win skip), `tests/load/` 28/28 OK, `tests/balance/` 8/8 OK, `wf05` 6/6 OK, `test_capture` 2/2 OK; all 6 lanes + final integrated diff `cb13300..baf5303` passed fresh independent two-axis code/security/determinism reviews with **0 hard blockers**. |
| **A19** | Mobile / extra platform feasibility | **NOT APPLICABLE** | Not claimed for this Windows x64 desktop candidate (unsupported until native device build/test). |
| **A20** | Real human comprehension | **PENDING** (Human) | Blinded live-play comprehension kit & consent/rubric forms ready in `uss-builds/neon-rc-final/review-packet/ten-card-kit/`. **Blocker:** Requires `>= 5` genuine independent human players (`>= 4/5` explaining detection, loss, extraction, completing training, and starting a run unaided). |

### Expansion & Release Gates

| Gate | Status | Basis |
|---|---|---|
| **Gate 0** (Provenance & oracle) | **PASS** | Wayfinder WF-01–WF-07 closed; pinned engine, templates, oracle, and 102 Godot third-party notices verified. |
| **Gate 1** (Corridor visual/playtest) | **PENDING** (`#24`) | Engineering subset (A03, A04, A12, A15) **PASS**; district promotion stays isolated pending genuine independent human review (`gate1-corridor` packet bound to `baf5303` / `a6e2cfd1...`). |
| **Gate 2** (Integrated desktop mechanics) | **PENDING** (`#28`) | A01, A03–A13, A16, A18 **PASS**; A02 physical controller hardware pass pending. |
| **Gate 3** (Windows x64 desktop release) | **PENDING** (`#24`, `#28`, `#30`, `#31`, `#33`, `#34`) | A15 **PASS**, A16 **PASS**, A17 technical/rollback **PASS**; A02 physical gamepad, A14/A20 independent human review, `#30` human pacing, optional A17 Authenticode signing (`#31`), and separate external release publication authorization pending. |

---

## 4. Rollback Procedure & Tested Result (OBSERVED)

1. Retain the prior verified build intact in its separate directory (`uss-builds/return-focus/`, `750c2c8`, pack `a97f81f8...`).
2. Close `CivicPulse.exe`, back up `%APPDATA%\Godot\app_userdata\Civic Pulse\ultimate-v3`, and test launch against a disposable copy before switching live profiles.
3. **Tested Native Windows Result on `baf5303`:** Seeded a disposable NTFS profile on `baf5303` (`a6e2cfd1...`) with accessibility settings, verified Standard extraction receipt (`4653bc29...`), Arc Loom + City Key + Full Service unlocks, and 12,165-position verified best tape -> canonical profile SHA-256 `5be2a17c35db01c6238eae95838892af6c231df1348f91d7ac2a34593a60e209`. Downgrading to `750c2c8` (`a97f81f8...`) and returning to `baf5303` (`a6e2cfd1...`) preserved the exact same canonical profile SHA-256, unlocks, receipts, and `Playback.verify()` result with 0 errors.

---

## 5. Smallest Batched Owner Actions Required to Promote Beyond Private Engineering RC

1. **Physical Gamepad Pass (`#28`, A02):** Connect one physical XInput/SDL controller on Windows x64 and run Title -> Field training -> Quick -> Remap -> Physical unplug/reconnect -> Exit using `CivicPulse.exe` from the latest commercial-cleared ZIP (`uss-builds/civic-seam-commercial-v6/zip1/CivicPulse-Windows-x64.zip`).
2. **Independent Human Qualification (`#24`, `#30`, `#33`, Gate 1 / A14 / A20):** Run `>= 5` genuine independent human participants with the refreshed Civic Seam blinded packets in `uss-builds/civic-seam-commercial-v6/review-packet/{gate1-corridor,ten-card-kit}/review/` + live offline `CivicPulse.exe` (measuring unaided training comprehension, Quick/Standard pacing, and 7-dimension benchmark scores) and record anonymized consent & observations.
3. **Optional Authenticode Signing & External Release Publication (`#31` A17, `#34`):** Root `/LICENSE` (`LicenseRef-ZeroState-Commercial`) and `audit_package.py --require-commercial-clearance` are already **PASS** (`A16`). After Actions 1–2 pass, supply a local Windows signing cert thumbprint to `scripts/sign_windows.py` (optional) and authorize external release publication / `v1.0.0` tag. *(Development PR `#37` was merged into `main` at `563d554` with owner authorization while keeping `integration/ultimate` active and preserving all external release gates above.)*
