# Ultimate Surveillance Survivor engineering handoff

## Project context and definition of done

Zero State LLC is building a solo desktop survival game for players who enjoy route planning and replayable builds under pressure. The primary target is Windows x64. Linux x86_64 hosts development and automated qualification. Use the private engineering channel only; owner-authorized merges to `main` preserve `integration/ultimate` while external release, public distribution, paid services, and legacy uploads remain gated. No fixed shipping date is assumed.

The [glossary](GLOSSARY.md), [architecture](specs/architecture.md), [contracts](contracts/interfaces.md), [art direction](specs/product.md) and [20 acceptance gates](specs/acceptance.md) govern implementation. See [README.md](README.md) (with native RTX 5060 Ti Civic Seam screenshots), [current engineering notes](CODEX-HANDOFF.md), [desktop comparison](docs/survival-comparison.md) and [live issues](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/2). PR `#50` merged `integration/ultimate` into `main` (`75e3738`) on explicit owner authorization while retaining `integration/ultimate` (`0bc60ed`, PR `#51`) and keeping external release gates open.

Done requires a first-time player to start training offline, break contact, dodge, upgrade, complete or lose a run and understand retry. Quick, Standard and UTC Daily must survive pause, focus loss, retry, exit, restart, receipt verification and recovery. Keyboard, mouse and controller must remain usable at both text sizes from dusk through night. Evidence for every gate includes the build identity and relevant commands, actual rendered runs, independent human decisions and native device records. Review deferral permits isolated development only.

## Run and verify

Use Git, authenticated GitHub CLI, Python 3 and the exact Linux Godot 4.7.2 editor ZIP and export TPZ specified in [build-lock](contracts/build-lock.json). Set ENGINE to their directory. RECORD must name a new directory outside the checkout.

```sh
python3 -B scripts/resume.py --check-only
python3 -B scripts/validate_plan.py
python3 -B scripts/check_candidate_001.py
python3 -B -m unittest discover -s tests -v
python3 -B -m unittest discover -s tests/load -v
python3 -B scripts/verify_encounter.py --engine "$ENGINE" --out "$RECORD"
"$RECORD/Linux/CivicPulse.x86_64"
python3 -B tests/load/startup.py "$RECORD/Linux/CivicPulse.x86_64" --runs 10
godot --headless --fixed-fps 60 --main-pack "$RECORD/Linux/CivicPulse.pck" --script "$PWD/tests/load/title_latency.gd" -- --home
```

Select Field training, then Quick. Follow [controls](docs/operations.md). Use a disposable profile for corrupted archive tests. The launch probe isolates HOME and XDG paths. The script runner in the last command expects pinned Godot on PATH. The locked build uses a portable editor. Sandbox restrictions can prevent the local GitHub CLI check and editor listener. Verify remote state separately and check the hosted validation job.

The study stages source through scripts/verify_encounter.py. The kernel owns commands, state and events. The encounter in lab/encounter/main.gd connects input, mode selection, read-only presentation and the asynchronous journal. home.gd owns title confirmation. overlay.gd projects labels in 1920 by 1080 design coordinates. Keep the legacy shell separate while #24 is open.

## Evidence and decisions (Commercial-Cleared Private RC `0bc60ed`, pack `5ff7d473…`, ZIP `f362c96f…`)

See [`docs/release-candidate.md`](docs/release-candidate.md) for the complete A01–A20 & Gate 1/2/3 manifest.

* Function and reliability. `verify_encounter.py` passes **417/417** checks (139 tasks × source, Windows PCK, Linux PCK, including Civic Seam cast, hinged-coat/stop-settle Courier, framed Correlator, VAT/MultiMesh horde, opt-in `uss-rules-002` density patterns/evolutions, and `canvas_items` scaling) plus standalone `--quit-after 25` with **0 ObjectDB leaks**. All 6 native Windows NTFS `TerminateProcess` write boundaries, Windows/Linux OS matrices, and exact-PID `CivicPulse.exe` termination pass (`tests/archive/windows_crash_recovery.py`, [`docs/profile-integrity-audit.md`](docs/profile-integrity-audit.md)). No server or online login is required.
* UX & visual qualification. Overcast Civic Seam art direction, 6 enriched VAT enemy silhouettes, framed Cable-Car Correlator tram windows/ram, hinged-coat + stop-settle Courier, and calibrated Civic Seam district moods (`lab/encounter/atmosphere.gd`) are integrated in `CivicPulse` (PRs `#46`, `#47`, `#51`, [`docs/art/STATE.md`](docs/art/STATE.md)), four enemy-plate / leader-line occlusion defects were fixed in `lab/encounter/overlay.gd` (`tests/art/leaders.gd`), and fresh native RTX 5060 Ti `1920×1080` `--cards` (`279` files) + 10-card `benchmark_cards.gd` (`161` media files) captures were verified directly on `0bc60ed` (`5ff7d473…`, [`docs/visual-qualification.md`](docs/visual-qualification.md)). Live Windows UIA/AccessKit inspection confirmed screen-reader navigation is unsupported and documented honestly ([`docs/journey-accessibility-audit.md`](docs/journey-accessibility-audit.md)). Single-build blinded Gate 1 and 10-card/A20 human packets (`0` leaks) are bound directly to `0bc60ed` (`f362c96f…`) in `uss-builds/civic-seam-rc-0bc60ed/review-packet/`; genuine independent human review (`>= 5` participants) and a physical gamepad hardware pass remain OPEN.
* Performance (A15 — **PASS** on reference Windows 11 x64 + RTX 5060 Ti 16 GB, Vulkan `1.4.357` Forward+). Exclusive baseline benchmarks (`a6e2cfd1`) measured **1440p High** `p95=7.230 / p99=8.875 / max=17.860 ms`, **1080p Perf** `p95=6.854 / p99=9.841 / max=16.949 ms`, focused **30-min soak** (491,460 frames) `p95=7.831 / p99=10.300 / max=30.259 ms` (0 hitches `>50 ms`, all 6 memory checks bounded), **100k static stress** `2.580 ms`, and **10-run `CivicPulse.exe` startup** `median=2,572.93 ms` ([`docs/native-performance.md`](docs/native-performance.md)). Exclusive density benchmarks (`6c29c92`, 1,000 grounded Civic Seam VAT units + 250 directional darts, after `vat.gdshader` single-track branch & `horde_mesh.gd` hot-loop optimizations in PR `#48`) passed 3× focused **1440p High** (`p95=8.73–15.16 / p99=9.72–16.17 ms`, post-opt `11.33 / 12.87 ms`), 3× focused **1080p Perf** (`p95=5.15–8.11 / p99=5.84–9.36 ms`), and **30-min density soak** aggregate (`195,081` frames, `p95=14.84 / p99=17.56 ms`, `0` hitches `>100 ms`, `+0.00 MiB` VRAM, `0` orphans; mid-soak focus loss caveat recorded in [`docs/density-qualification.md`](docs/density-qualification.md)).
* Security, commercial provenance & rollback. Root [`LICENSE`](LICENSE) (`LicenseRef-ZeroState-Commercial`) is committed and `scripts/audit_package.py --require-commercial-clearance` passes with `commercial_release_cleared: true` (`0` failures, `0` release blockers, `0` project `NOASSERTION` records, `102` Godot notices cleared). Dual reproducible commercial Windows ZIPs (`f362c96f…`, `109,915,290` B, 7 entries, valid CRCs) passed native Windows space+Unicode offline launch (`RC_0BC60ED_COMMERCIAL_EXE_EXIT=0`) and native Windows 3-step downgrade/return rollback (`0bc60ed` -> `750c2c8` -> `0bc60ed`, identical canonical profile SHA-256 `97b36fe1…`, [`docs/provenance-audit.md`](docs/provenance-audit.md)). `CivicPulse.exe` remains unsigned pending optional owner Authenticode signing (`#31` A17).

## Prioritized remaining backlog (External / Owner Gates Only)

| Order | Owner issue and outcome | Remaining external gate |
| --- | --- | --- |
| P0 | #24 and #33 independent human qualification | Run `>= 5` genuine independent people with `uss-builds/civic-seam-rc-0bc60ed/review-packet/{gate1-corridor,ten-card-kit}/review/` + live `CivicPulse.exe` (`f362c96f…`) (Gate 1, A14 `>= 85/100`, critical `>= 4/5`, 0 blockers; A20 `>= 4/5` unaided comprehension). |
| P1 | #28 physical gamepad verification | Connect a physical controller on Windows x64 and complete menu-to-exit + unplug/reconnect check (A02 hardware). |
| P1 | #30 unaided human pacing playtest | Measure real human Quick/Standard duration and Blackout tactical clarity before any default-ruleset tuning. |
| P1 | #44 focused 30-min density soak (optional) | Re-run an undisturbed focused 30-min density soak before promoting opt-in `uss-rules-002` (`--density`) to default. |
| P2 | #31 and #34 signing & external release promotion | Optional Windows Authenticode signing (`scripts/sign_windows.py`) and external `v1.0.0` release publication authorization once P0/P1 owner gates pass. |

*(Autonomous engineering tickets `#27` A11–A13, `#29` A15, and `#31` A16 commercial clearance all have full native Windows hardware closure on `0bc60ed`.)*

## Private packaging and recovery

The package checker expects flat reference packs. In the fresh locked build directory, stage copies without replacing existing files.

```sh
cp -n "$RECORD/Windows/CivicPulse.pck" "$RECORD/Windows.pck"
cp -n "$RECORD/Linux/CivicPulse.pck" "$RECORD/Linux.pck"
```

Use `python3 -B scripts/private_desktop.py --record "$RECORD" --godot "$EDITOR" --template "$TEMPLATE" --channel release --license-id LicenseRef-ZeroState-Commercial --out "$NEW_DIR"` (or omit `--channel` / `--license-id` for private engineering-only archives) with the locked editor, extracted Windows x64 release template and fresh output. Compare two independent ZIP hashes. Store archives and local diagnostic logs outside Git. For monitoring, retain exit status, sanitized engine error counts, timing distributions and receipt digest comparisons locally. No automatic upload.

For rollback, keep each verified build intact in a separate directory (prior verified `750c2c8` retained in `uss-builds/return-focus/`). Close the game, preserve the current profile, and first launch the prior verified build against a disposable profile copy. Compare history, awards and replay verification with the baseline. If compatibility fails, stop and preserve both copies. Never overwrite a newer profile. Native Windows downgrade and return rollback passed on the latest commercial RC (`0bc60ed/5ff7d473` -> `750c2c8/a97f81f8` -> `0bc60ed/5ff7d473`, identical canonical profile SHA-256 `97b36fe1…`), prior commercial RC (`6c29c92/a93e857c` -> `750c2c8/a97f81f8` -> `6c29c92/a93e857c`, `15e27946…`), and baseline RC (`baf5303/a6e2cfd1` -> `750c2c8/a97f81f8` -> `baf5303/a6e2cfd1`, `5be2a17c…` with Arc Loom unlock and verified 12,165-position playback).
