# Ultimate Surveillance Survivor

[![Validate Ultimate](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/workflows/validate-plan.yml/badge.svg?branch=main)](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/workflows/validate-plan.yml)
![Engine: Godot 4.7.2 Forward+](https://img.shields.io/badge/Godot-4.7.2%20Forward%2B-478cbf?logo=godotengine&logoColor=white)
![Target: Windows x64](https://img.shields.io/badge/Target-Windows%20x64%20(Offline)-0078d4)
![Status: Private Candidate R6 (Unsigned)](https://img.shields.io/badge/Status-Private%20Candidate%20R6%20(Unsigned)-d97706)

**An offline, controller-friendly, top-down 3D survival-action game where a living urban surveillance network shapes your movement, build, and extraction.**

Built by **Zero State LLC** as a standalone real-time 3D evolution of *Surveillance Survivor: Signal & Noise*, *Ultimate Surveillance Survivor* preserves a strict deterministic 60 Hz daily-run kernel while rebuilding presentation, multi-district traversal, tactical disruption, boss encounters, and multi-exit extraction in Godot 4.7.2 Vulkan Forward+.

<p align="center">
  <img src="docs/screenshots/hero-grid-junction-daemon.jpg" alt="Ultimate Surveillance Survivor — Grid Junction night encounter against the Grid Daemon with surveillance camera fields, relay markers, and readable HUD" width="100%" />
  <br />
  <sub><em>Native RTX 5060 Ti Vulkan Forward+ capture of Civic Pulse in Grid Junction at night — Grid Daemon Phase 2 pulse ring, cyan dashed safe center, live Camera &amp; Relay telemetry, and Countermeasure build tray.</em></sub>
</p>

> **Honest Release Status:** `main` carries the **Civic Seam R6** source ([PR #55](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/pull/55), [handoff](docs/agents/civic-r6-handoff.md)). Its determinism, encounter and packaging checks pass, and [hosted CI](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/50953650040) passed on the merge commit `2d8e300`. **R6 is not a release candidate.** The 1080p Performance target (A15) is missed, and R6 has not been built or cleared for the release channel. The last commercial-cleared candidates, `6c29c92` and `0bc60ed`, predate R6, and their results do not carry over. External release also waits on physical gamepad verification (`#28`), independent human qualification (`#24` Gate 1, `#30`, `#33`) and optional Windows Authenticode signing (`#31`). See [`docs/release-candidate.md`](docs/release-candidate.md) for the earlier candidates.

---

## Table of Contents

- [Core Gameplay](#core-gameplay)
- [Screenshots](#screenshots)
- [Architecture](#architecture)
- [Verification & Performance Status](#verification--performance-status)
- [Quick Start & Developer Commands](#quick-start--developer-commands)
- [Controls & Accessibility](#controls--accessibility)
- [Documentation Map](#documentation-map)
- [Governance, Provenance & License](#governance-provenance--license)

---

## Core Gameplay

- **Surveillance as Tactical Terrain:** Navigate a fictionalized seven-district San Francisco (*Civic Seam*) from golden dusk into neon night. Every Camera field projects exact geometric coverage: step inside to build local **Confidence** and global **Exposure**, break contact behind cover, **suppress** nodes quietly (`Hold E`), or destroy them at the cost of a permanent **Tamper Spike** (`+150` Exposure, `+50` minimum floor).
- **Four Loadouts & Countermeasure Workshop:** Master four distinct playstyles — **Civic Pulse**, **Chorus**, **Afterimage**, and unlockable **Arc Loom** — then shape every run at frozen-time checkpoints with branching countermeasures (**Signal Jammer**, **Ricochet Pulse**, **Ghost Step**), specializations, and perks.
- **District Contracts, Bosses & Multi-Exit Extraction:** Complete three core objectives plus optional timed side jobs across connected districts, defeat the **Grid Daemon** and **Algorithmic Moderate**, and choose your extraction route (**Phoenix Steps**, **Service Gate**, or **Transit Exit**) while holding the zone against announced arrivals.
- **Offline Modes & Verified Replays:** Play **Field training**, compact **Quick** runs, full seven-district **Standard** runs, or locked-difficulty **UTC Daily** runs. Every local personal best is cryptographically verified by full-tick deterministic replay and powers a non-colliding violet ghost plus pause-safe **Authority Court** rehearsal. No forced logins, telemetry, ads, or online dependencies.

---

## Screenshots

All screenshots below are unedited, 100% procedural in-engine Civic Seam renders captured natively on Windows 11 x64 (`NVIDIA GeForce RTX 5060 Ti 16 GB`, Vulkan `1.4.357` Forward+) from the earlier commercial-cleared RC build (`6c29c92`, pack `a93e857c…`). R6 has since changed the city, cast and HUD.

| Dusk Surveillance Contact (Residential Wedge) | Transit Cut Crossing & Moving Tram |
| :---: | :---: |
| ![Residential Wedge surveillance contact](docs/screenshots/01-residential-surveillance.jpg)<br /><sub>Active `CAM 72` gold detection field, cover occlusion behind street furniture, and live Exposure / Confidence gauges.</sub> | ![Transit Cut elevated crossing](docs/screenshots/02-transit-crossing.jpg)<br /><sub>Elevated waterfront transit deck with crossing arm, passing streetcar, dashed `CAM 74` boundary, and `RAMP` guide.</sub> |

| Service Seam Twilight & Wet Streets | Countermeasure Workshop (Frozen-Time Choice) |
| :---: | :---: |
| ![Service Seam twilight wet street](docs/screenshots/03-service-seam-twilight.jpg)<br /><sub>Dusk-to-night progression with specular wet-street reflections, hazard lanes, and `Relay 85` disruption objective.</sub> | ![Countermeasure Workshop checkpoint choice](docs/screenshots/04-countermeasure-workshop.jpg)<br /><sub>Safe checkpoint build decision (`Signal Jammer`, `Ricochet Pulse`, `Ghost Step`) with full keyboard, mouse, and controller navigation.</sub> |

| Authority Court — Algorithmic Moderate Boss | Phoenix Steps — Waterfront Extraction Hold |
| :---: | :---: |
| ![Authority Court boss arena](docs/screenshots/05-authority-court-boss.jpg)<br /><sub>Phase 3 `Vulnerable +50%` window, circular disk telegraph, and unobstructed separation between enemy, boss, and `RELAY 88` plates.</sub> | ![Phoenix Steps waterfront extraction](docs/screenshots/06-phoenix-steps-extraction.jpg)<br /><sub>Octagonal waterfront extraction pad under crimson Witch line-telegraph pressure (`Hold 2.3 s longer`; leaving resets the clock).</sub> |

---

## Architecture

One authoritative deterministic simulation kernel (`60 Hz`, fixed-point coordinates, `SplitMix64` / `xoshiro256**` RNG) owns all gameplay state. Device inputs map strictly to canonical tick commands; 3D presentation, HUD projection, spatial audio, and local persistence consume read-only snapshots and ordered events.

```mermaid
flowchart LR
    Input["Keyboard / Mouse / Controller"] --> Cmd["Canonical Tick Commands (60 Hz)"]
    Cmd --> Kernel["Authoritative Deterministic Kernel (uss-rules-001)"]
    Kernel -->|"Read-only state & ordered events"| Pres["3D Forward+ Presentation, HUD & Audio"]
    Kernel -->|"Signed receipts & input tapes"| Arch["Crash-Safe Local Archive & Replay Verifier"]
    Arch -->|"Verified ghost & Court rehearsal"| Pres
```

### Repository Layout

| Path | Purpose |
| --- | --- |
| [`lab/encounter/`](lab/encounter/) | Playable *Civic Pulse* vertical slice (`main.gd`, `home.gd`, `overlay.gd`, `archive.gd`, `journal.gd`, `lessons.gd`, `options.gd`, procedural shaders & scenes) |
| [`lab/relay/`](lab/relay/) | Isolated five-district *Civic Relay* movement & streaming engineering study (held behind Gate 1 `#24`) |
| [`contracts/`](contracts/) | Locked build pins ([`build-lock.json`](contracts/build-lock.json)), gameplay parameters ([`gameplay-v3.json`](contracts/gameplay-v3.json)), canonical wire vectors ([`candidate-001.md`](contracts/candidate-001.md)), and public seams ([`interfaces.md`](contracts/interfaces.md)) |
| [`specs/`](specs/) | Product, mechanics, tuning, architecture, constitution, intent, and 20-gate acceptance specifications ([`acceptance.md`](specs/acceptance.md)) |
| [`scripts/`](scripts/) | Deterministic build, encounter verification (`verify_encounter.py`), reproducible Windows packaging (`private_desktop.py`), provenance audit (`audit_package.py`), and live tracker check (`resume.py`) |
| [`tests/`](tests/) | Automated GDScript & Python suites covering archive crash recovery, art/overlay occlusion, balance routes, bindings, accessibility, lessons, load/soak, movement, and packaging |
| [`docs/`](docs/) | Release candidate manifest, native performance/profile/provenance/visual/balance audits, developer guides, and [`docs/screenshots/`](docs/screenshots/) |
| [`wayfinder/`](wayfinder/) | Decision map ([`MAP.md`](wayfinder/MAP.md)) and completed Wayfinder research tickets (`WF-01`–`WF-07`) |

---

## Verification & Performance Status

### Current source: Civic Seam R6

| Domain | Status | Reference |
| --- | --- | --- |
| **Encounter checks** | **PASS** — `615/615` on a Windows host: `205` checks each on source, Windows PCK and Linux PCK, plus standalone Windows startup. [Hosted CI](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/actions/runs/50953650040) passed on `2d8e300` | [R6 handoff](docs/agents/civic-r6-handoff.md) |
| **Native performance (A15)** | **OPEN** — 1080p Performance missed the `8.33 ms` p95 limit in `4 of 5` warm full-route launches (`5.53–11.04 ms`). 1440p High met its limits in `3 of 3` | [`docs/native-performance.md`](docs/native-performance.md) |
| **Creator SDK** | **PASS (Windows, local)** — `scripts/verify_sdk.py`, 16 of 16 steps. It needs the pinned Windows editor, so hosted CI covers only its builder and audit contract | [`docs/sdk/verification.md`](docs/sdk/verification.md) |
| **Release clearance (A16, A17)** | **NOT TESTED on R6** — the R6 package was built for the private engineering channel, which is never cleared for distribution | [`docs/provenance-audit.md`](docs/provenance-audit.md) |
| **Human, hardware and audio gates** | **PENDING** — independent play and scoring, physical controller, real audio, foreground performance, signing | [R6 handoff](docs/agents/civic-r6-handoff.md) |

### Earlier release candidate `6c29c92`

These results were measured before R6. They are kept as history and do not qualify the current source.

| Domain | Verified Status (Observed on `6c29c92` / pack `a93e857c…`) | Reference |
| --- | --- | --- |
| **Determinism & Functional Matrix** | **PASS** — `417/417` checks across source, Windows PCK & Linux PCK (`verify_encounter.py`, including Civic Seam VAT cast & density ruleset `uss-rules-002`); bit-identical `Windows.pck == Linux.pck` (`a93e857c…`); `0` ObjectDB leaks on standalone exit | [`docs/release-candidate.md`](docs/release-candidate.md) |
| **Balance & Extraction Routes** | **PASS (Automated)** — `144/144` Quiet & Blackout route checks across all 24 builds; `7,200`-attempt grid separated cleanly from `48`-route check *(human pacing `#30` open)* | [`docs/balance-analysis.md`](docs/balance-analysis.md) |
| **Profile Integrity & Crash Recovery** | **PASS** — All 6 native Windows NTFS `TerminateProcess` write boundaries + 2× restarts + exact-PID `CivicPulse.exe` kill verified | [`docs/profile-integrity-audit.md`](docs/profile-integrity-audit.md) |
| **Native Performance (A15)** | **PASS** — Exclusive Windows 11 + RTX 5060 Ti Vulkan `1.4.357` Forward+: **Baseline** 1440p High `p95=7.23 / p99=8.88 ms`, 1080p Perf `p95=6.85 / p99=9.84 ms`, focused 30-min soak `p95=7.83 / max=30.26 ms` (0 hitches `>50 ms`); **Density (1,000 VAT + 250 darts)** 3× 1440p High `p95=8.73–15.16 ms`, 3× 1080p Perf `p95=5.15–8.11 ms`, 30-min soak aggregate `p95=14.84 / p99=17.56 ms` (0 hitches `>100 ms`, `+0.00 MiB` VRAM, 0 orphans) | [`docs/native-performance.md`](docs/native-performance.md), [`docs/density-qualification.md`](docs/density-qualification.md) |
| **Packaging, Provenance & Rollback** | **PASS (Commercial Clearance & Rollback) / PENDING (Optional Signing)** — Root [`LICENSE`](LICENSE) (`LicenseRef-ZeroState-Commercial`) committed; `audit_package.py --require-commercial-clearance` **PASS** (`commercial_release_cleared: true`, `0` blockers); dual byte-identical Windows ZIPs (`109.9 MB`, `87b8666b…`), 102 Godot notices cleared, offline space+Unicode launch & downgrade/return rollback PASS; optional Authenticode signing (`#31`) pending | [`docs/provenance-audit.md`](docs/provenance-audit.md) |
| **Controls, Accessibility & Human Gates** | **PENDING (Hardware & Human)** — Keyboard/mouse/synthetic gamepad, 200% text, high contrast, reduced motion, captions, and Windows UIA audit complete; physical controller (`#28`) and `>= 5` genuine independent human reviews (`#24`, `#33`, `#30`) remain open | [`docs/journey-accessibility-audit.md`](docs/journey-accessibility-audit.md), [`docs/visual-qualification.md`](docs/visual-qualification.md) |

---

## Quick Start & Developer Commands

### Prerequisites

- **Git** and **Python 3.10+**
- **Pinned Godot `4.7.2-stable`** Linux x86_64 editor ZIP + export templates TPZ matching the SHA-512 pins in [`contracts/build-lock.json`](contracts/build-lock.json) (stored in a local cache directory `$ENGINE` outside the repo)
- Optional: authenticated **GitHub CLI (`gh`)** for live operational issue-graph verification (`scripts/resume.py`)

### 1. Run Specification & Python Test Suites

```bash
python3 -B scripts/validate_plan.py
python3 -B scripts/check_candidate_001.py
python3 -B -m unittest discover -s tests -v
python3 -B -m unittest discover -s tests/load -v
python3 -B tests/balance/check.py -v
python3 -B tests/balance/test_routes.py -v
python3 -B tests/movement/verify.py
```

### 2. Build, Verify & Play *Civic Pulse*

Set `$ENGINE` to the folder containing the two pinned Godot 4.7.2 archives and `$RECORD` to a fresh directory **outside** the repository checkout:

```bash
# Export source, Windows PCK, and Linux PCK and run all 417 deterministic checks
python3 -B scripts/verify_encounter.py --engine "$ENGINE" --out "$RECORD"

# Launch the playable title screen (Field training, Quick, Standard, Daily, History, Settings)
"$RECORD/Linux/CivicPulse.x86_64"

# Optional direct entry flags for developer testing
"$RECORD/Linux/CivicPulse.x86_64" -- --tutorial      # Guided Field training
"$RECORD/Linux/CivicPulse.x86_64" -- --operations    # Operations & seed picker
"$RECORD/Linux/CivicPulse.x86_64" -- --operations --seed 20261212
"$RECORD/Linux/CivicPulse.x86_64" -- --workshop      # Countermeasure Workshop study
"$RECORD/Linux/CivicPulse.x86_64" -- --contracts     # District Contracts study
```

### 3. Build & Audit Reproducible Private Windows x64 ZIP

```bash
cp -n "$RECORD/Windows/CivicPulse.pck" "$RECORD/Windows.pck"
cp -n "$RECORD/Linux/CivicPulse.pck" "$RECORD/Linux.pck"

python3 -B scripts/private_desktop.py \
  --record "$RECORD" \
  --godot "$RECORD/engine/Godot_v4.7.2-stable_linux.x86_64" \
  --template "$TEMPLATE_DIR/windows_release_x86_64.exe" \
  --channel release \
  --license-id LicenseRef-ZeroState-Commercial \
  --out "$OUT_ZIP_DIR"

python3 -B scripts/audit_package.py \
  --zip "$OUT_ZIP_DIR/CivicPulse-Windows-x64.zip" \
  --repo . \
  --require-commercial-clearance
```

### 4. Verify Live Issue Graph (Read-Only)

```bash
python3 -B scripts/resume.py --check-only
```

---

## Controls & Accessibility

All gameplay bindings can be remapped in-game (`P` / `R3` -> `K` / `Back`) with automatic conflict swapping and safe default restoration; menu recovery bindings stay fixed. Full guide in [`docs/operations.md`](docs/operations.md).

| Action | Keyboard / Mouse | Controller |
| --- | --- | --- |
| Move | `W A S D` / Arrow keys | Left Stick / D-Pad |
| Dodge | `Space` / Right Mouse Button | `A` |
| Suppress Camera (`Hold 1 s`) / Interact | `E` | `RB` |
| Cycle Target / Fire at Node (`E + Cycle`) | `Tab` / Left Mouse Button | `X` |
| Accept / Decline Side Job | `Y` / `J` | `L3` / `B` |
| Cycle Extraction Route | `V` | `LB` |
| Confirm / Cancel | `Enter` / `Esc` | `A` / `B` |
| Pause / Resume | `Esc` | `Start` |
| Setup / Loadout & Mode Picker | `P` | `R3` |
| Controls Remapping | `K` (from setup) | `Back` (from setup) |
| Retry Same Run / Seed | `R` | `Y` |
| Authority Court Rehearsal | `J` (from Pause / Result) | `L3` (from Pause / Result) |
| Toggle Mute | `M` | `Back` (while paused) |

**Accessibility Features:** 100% and 200% text scaling, High Contrast mode (opaque dark plates + thick outlines), Reduced Motion & Flashes, directional event captions, separate Master / Music / SFX volume sliders + quick Mute (`M`), and optional gamepad rumble (off by default). Every gameplay cue and deterministic simulation digest stays identical across all accessibility settings. *Note: Native Windows UIA / AccessKit screen-reader tree navigation is currently unsupported and explicitly documented in [`docs/journey-accessibility-audit.md`](docs/journey-accessibility-audit.md).*

---

## Documentation Map

| Area | Key Documents |
| --- | --- |
| **Start & Handoff** | [`AGENTS.md`](AGENTS.md), [`GLOSSARY.md`](GLOSSARY.md), [`context.md`](context.md), [`handoff.md`](handoff.md), [`CODEX-HANDOFF.md`](CODEX-HANDOFF.md), [`docs/agents/runbook.md`](docs/agents/runbook.md), [`docs/agents/resume.md`](docs/agents/resume.md) |
| **Specifications & Contracts** | [`specs/constitution.md`](specs/constitution.md), [`specs/intent.md`](specs/intent.md), [`specs/product.md`](specs/product.md), [`specs/mechanics.md`](specs/mechanics.md), [`specs/tuning-and-encounters.md`](specs/tuning-and-encounters.md), [`specs/architecture.md`](specs/architecture.md), [`specs/acceptance.md`](specs/acceptance.md), [`contracts/interfaces.md`](contracts/interfaces.md), [`contracts/build-lock.json`](contracts/build-lock.json), [`contracts/candidate-001.md`](contracts/candidate-001.md) |
| **Release Candidate & Audits** | [`docs/release-candidate.md`](docs/release-candidate.md), [`docs/density-qualification.md`](docs/density-qualification.md), [`docs/native-performance.md`](docs/native-performance.md), [`docs/profile-integrity-audit.md`](docs/profile-integrity-audit.md), [`docs/provenance-audit.md`](docs/provenance-audit.md), [`docs/journey-accessibility-audit.md`](docs/journey-accessibility-audit.md), [`docs/visual-qualification.md`](docs/visual-qualification.md), [`docs/balance-analysis.md`](docs/balance-analysis.md) |
| **Playable Guides & Studies** | [`docs/operations.md`](docs/operations.md), [`docs/residential-trace.md`](docs/residential-trace.md), [`docs/workshop.md`](docs/workshop.md), [`docs/district-contracts.md`](docs/district-contracts.md), [`docs/grid-daemon.md`](docs/grid-daemon.md), [`docs/authority-court.md`](docs/authority-court.md), [`docs/extraction.md`](docs/extraction.md), [`docs/squad-practice.md`](docs/squad-practice.md), [`docs/cue-review.md`](docs/cue-review.md), [`docs/civic-relay.md`](docs/civic-relay.md) |
| **Governance & Planning** | [`wayfinder/MAP.md`](wayfinder/MAP.md), [`plan.json`](plan.json), [`docs/source-audit.md`](docs/source-audit.md), [`docs/asset-policy.md`](docs/asset-policy.md), [`docs/benchmark-protocol.md`](docs/benchmark-protocol.md), [`docs/u23-platforms.md`](docs/u23-platforms.md), [Live Issue Graph (#2)](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2) |

---

## Governance, Provenance & License

- **Engine & Third-Party Notices:** Built on Godot Engine (`4.7.2-stable`, MIT) with all 102 bundled third-party components audited and free of GPL/LGPL/ODbL/unknown licenses (bundled inside every desktop package as `Godot-notices.json`; see [`docs/provenance-audit.md`](docs/provenance-audit.md)).
- **Project License Status:** Zero State LLC's original project scripts and procedural assets are licensed under [`LICENSE`](LICENSE) (`LicenseRef-ZeroState-Commercial`), which cleared `A16` for the earlier candidates `6c29c92` and `0bc60ed`. R6 needs its own release-channel build and clearance run. Optional Windows Authenticode signing (`#31` A17) and external release publication (`#34`) remain pending owner authorization after hardware (`#28`) and human (`#24`, `#30`, `#33`) gates close.
- **Repository Hygiene:** Keep legacy `SS-godot`, `SS-runtime`, and `SS-specs` checkouts, historical comparison packs, raw machine logs, signing credentials, and private ZIP binaries strictly outside GitHub. Do not claim production readiness until all release gates in [`specs/acceptance.md`](specs/acceptance.md) are evidenced.
